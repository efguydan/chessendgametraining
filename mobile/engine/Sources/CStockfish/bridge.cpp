#include "CStockfish.h"

#include <algorithm>
#include <atomic>
#include <cstdio>
#include <filesystem>
#include <memory>
#include <mutex>
#include <stdexcept>
#include <string>
#include <string_view>
#include <vector>

#include "attacks.h"
#include "engine.h"
#include "evaluate.h"
#include "misc.h"
#include "position.h"
#include "score.h"
#include "search.h"

using namespace Stockfish;

struct sf_token {
    std::atomic<bool> cancelled{false};
};

struct sf_engine {
    explicit sf_engine(const std::filesystem::path& path) :
        engine(path) {}

    void set_active(sf_token* token) {
        std::lock_guard lock(mutex);
        active = token;
    }

    Engine engine;

    // Where the game began that the engine still remembers.
    std::string start;

    // Held while stopping, so that a late cancellation cannot stop the search after its own.
    std::mutex mutex;
    sf_token*  active = nullptr;
};

// One scale for every score, on which a shorter mate is better than a longer one.
static int comparable(const sf_result& result) {
    if (!result.is_mate)
        return result.score;
    return result.score > 0 ? SF_MATE_SCORE - result.score : -SF_MATE_SCORE - result.score;
}

sf_engine* sf_create(const char* directory) {
    const std::filesystem::path root(directory);

    static std::once_flag initialized;
    std::call_once(initialized, [] {
        Attacks::init();
        Position::init();
    });

    // The engine looks for the network next to its executable, so name one in the right folder.
    auto handle = std::make_unique<sf_engine>(root / "stockfish");

    // Stockfish reports an unusable network here and then ends the process. Throwing prevents that.
    handle->engine.set_on_verify_network([](std::string_view message) {
        if (message.substr(0, 5) == "ERROR")
            throw std::runtime_error("unusable network");
    });
    try
    {
        handle->engine.verify_network();
    } catch (const std::runtime_error&)
    {
        return nullptr;
    }

    handle->engine.set_on_update_no_moves([](const Engine::InfoShort&) {});
    handle->engine.set_on_iter([](const Engine::InfoIter&) {});
    handle->engine.set_on_start([] {});
    return handle.release();
}

void sf_destroy(sf_engine* handle) { delete handle; }

sf_token* sf_token_create(void) { return new sf_token; }

void sf_token_destroy(sf_token* token) { delete token; }

void sf_cancel(sf_engine* handle, sf_token* token) {
    token->cancelled = true;
    std::lock_guard lock(handle->mutex);
    if (handle->active == token)
        handle->engine.stop();
}

sf_status sf_search(sf_engine*         handle,
                    const char*        fen,
                    const char* const* moves,
                    int                move_count,
                    int                depth,
                    int                enough,
                    int                milliseconds,
                    sf_token*          token,
                    sf_result*         result) {
    Engine& engine = handle->engine;
    *result        = sf_result{};
    depth          = std::max(depth, 1);

    // What the engine remembers of another position can lead it to a worse move.
    if (handle->start != fen)
    {
        engine.search_clear();
        handle->start = fen;
    }

    if (engine.set_position(fen, std::vector<std::string>(moves, moves + move_count)).has_value())
        return SF_INVALID_POSITION;

    engine.set_on_update_full([&](const Engine::InfoFull& info) {
        // Starting a search clears the stop flag, so a cancellation that arrived just before it
        // is picked up here instead.
        if (token->cancelled)
            engine.stop();
        if (info.multiPV != 1 || !info.bound.empty())
            return;
        result->has_score = true;
        result->is_mate   = info.score.is<Score::Mate>();
        if (result->is_mate)
        {
            const int plies = info.score.get<Score::Mate>().plies;
            result->score   = (plies > 0 ? plies + 1 : plies) / 2;
        }
        else if (info.score.is<Score::Tablebase>())
            result->score = info.score.get<Score::Tablebase>().win ? 20000 : -20000;
        else
            result->score = info.score.get<Score::InternalUnits>().value;
        // Not when any score will do: `limits.depth` ends that search. Stopping it here would count as breaking it off,
        // and then Stockfish distrusts a mated score and goes back to the move before. No mated score is ever `enough`.
        if (enough != SF_ANY_SCORE && info.depth >= depth && comparable(*result) >= enough)
            engine.stop();
    });
    engine.set_on_bestmove([&](std::string_view move, std::string_view) {
        std::snprintf(result->move, sizeof(result->move), "%.*s", int(move.size()), move.data());
    });

    handle->set_active(token);
    if (!token->cancelled)
    {
        Search::LimitsType limits;
        limits.startTime = now();
        // Otherwise the update above ends the search, which goes on until the score is good enough.
        if (enough == SF_ANY_SCORE)
            limits.depth = depth;
        limits.movetime  = std::max(milliseconds, 1);
        engine.go(limits);
        engine.wait_for_search_finished();
    }
    handle->set_active(nullptr);

    if (token->cancelled)
        return SF_CANCELLED;
    // Stockfish names the move "(none)" when there is nothing to play.
    return result->move[0] == '(' ? SF_NO_LEGAL_MOVES : SF_FOUND;
}
