#ifndef CSTOCKFISH_H
#define CSTOCKFISH_H

#include <limits.h>
#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct sf_engine sf_engine;
typedef struct sf_token  sf_token;

typedef enum {
    SF_FOUND,
    /// The FEN is not a playable position, or one of the moves is not legal.
    SF_INVALID_POSITION,
    /// The side to move is checkmated or stalemated.
    SF_NO_LEGAL_MOVES,
    SF_CANCELLED
} sf_status;

typedef struct {
    char move[6];
    bool has_score;
    bool is_mate;
    /// Moves to mate or centipawns, from the side to move's point of view.
    int score;
} sf_result;

/// Creates an engine using the network file in `directory`. Returns NULL if it is missing or damaged.
/// Never create two at the same time: Stockfish sets up shared tables without locking. The app needs only one.
sf_engine* sf_create(const char* directory);
void       sf_destroy(sf_engine* engine);

/// Lets one search be cancelled from another thread, even before it has started.
sf_token* sf_token_create(void);
void      sf_token_destroy(sf_token* token);
void      sf_cancel(sf_engine* engine, sf_token* token);

/// For `enough` in `sf_search`: a mate in 3 is SF_MATE_SCORE - 3, and SF_ANY_SCORE is always reached.
#define SF_MATE_SCORE 100000
#define SF_ANY_SCORE INT_MIN

/// Searches and blocks until a move is found. Only one search may run at a time.
/// It ends as soon as it is `depth` deep and the score is at least `enough`, and after `milliseconds` in any case.
/// Both limits are at least 1. A `fen` other than the last one starts a new game, for which the engine forgets the old.
/// `result` is only meaningful when the search returns SF_FOUND.
sf_status sf_search(sf_engine*         engine,
                    const char*        fen,
                    const char* const* moves,
                    int                move_count,
                    int                depth,
                    int                enough,
                    int                milliseconds,
                    sf_token*          token,
                    sf_result*         result);

#ifdef __cplusplus
}
#endif

#endif
