#ifndef CSTOCKFISH_H
#define CSTOCKFISH_H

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

/// Searches and blocks until a move is found. Only one search may run at a time.
/// It ends at `depth` or after `milliseconds`, whichever comes first; both are at least 1.
/// `result` is only meaningful when the search returns SF_FOUND.
sf_status sf_search(sf_engine*         engine,
                    const char*        fen,
                    const char* const* moves,
                    int                move_count,
                    int                depth,
                    int                milliseconds,
                    sf_token*          token,
                    sf_result*         result);

#ifdef __cplusplus
}
#endif

#endif
