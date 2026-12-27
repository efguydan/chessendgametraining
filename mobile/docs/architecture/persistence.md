# Persistence

The shared code stores two small things: progress and settings. Both live in DataStore preferences files. There is no database, because nothing needs queries. Positions, their composers and corrections, and lessons are read-only JSON that ships with the app.

| What | Where | Shared between devices |
| --- | --- | --- |
| Progress | `Application Support/datastore/progress.preferences_pb` | Yes, through iCloud |
| Settings | `Application Support/datastore/settings.preferences_pb` | No |
| The position opened last in each category, on iOS | `Application Support/last-positions.json` | No |

The iOS app keeps the last positions itself, in `LastPositions`. Each has its FEN, so it is found again when upstream moves it. One that is no longer there is skipped. Explored lines and the game in progress are not saved.

## How changes are saved

Both repositories hold their value in a `SavedState`. A change shows in memory at once and is written in the background, always the latest value. `createIosAppGraph` reads both files before it returns, so the first screen already shows real values, and starts syncing.

- **If a file cannot be read,** the app starts with defaults and tries again every second. Until that works, it saves nothing and does not sync, so a passing problem cannot wipe what is there. Changes made in the meantime are then applied to what was read.
- If a write fails, for example because the device is full, the app carries on and the next change saves again.
- A damaged file counts as empty.
- A setting with a value this version does not know gets its default, and the others keep theirs. Only settings that changed are written, so the unknown value stays until the player makes another choice.
- Progress that this version cannot read counts as none. Before saving over it, the app keeps a copy under the key `unreadableProgress`. Nothing reads that copy yet.
- DataStore allows a file to be open only once, so an app creates one graph. Swift tests give each graph its own `storageDirectory`.

## Progress

`PlayerProgress` maps a position's FEN to the best result. Its generation and lineage decide what a reset applies to, as [ADR 0003](../adrs/0003-progress-sync-by-merging-through-icloud.md) explains. Positions are keyed by FEN so that progress survives upstream reordering its files. A result stays when its position is hidden or gets another FEN, but it no longer counts anywhere. Lessons store nothing of their own: their positions are in the same map, and one that is also in the main catalogue shares its result there.

```json
{"generation": 0, "results": {"8/3k4/8/8/8/8/2K5/2Q5 w - - 0 1": 17, "...": -1}, "lineage": "1f0c9a7be254"}
```

A result is the number of half-moves it took, or `-1` for a failed attempt. Positions without an entry were never attempted. The same text is stored on the device and in iCloud. With every position solved, lessons included, it is about 150 KB, and a test keeps it under 500 KB. Mate puzzles are not recorded. The first builds had no lineage. Theirs reads as an empty one, which works like any other.

A result does not say what the goal was. When [a correction](../../content/README.md#corrections) turns a draw into a win, a draw from before counts as a win, because the FEN is the same. That is so for eight positions whose goal changed after version 0.0.1, which is only on TestFlight. **Before a goal changes again once the app is in the App Store, store the goal with the result.** That is a new format, and versions that are already out must refuse to read it.

The reader is strict on purpose: it refuses text with fields it does not know, because saving again would lose them.

## Sync

`SyncedProgressRepository` syncs when the app starts, when progress changes, when another device's value arrives, and when the player turns syncing on:

1. Read the value in iCloud. If there is none, write this device's results, if it has any. If it cannot be read as progress, stop here and leave it alone.
2. Join it: merge the results, unless one side has a reset that the other missed.
3. Write the result back only if it differs from what iCloud holds.

`CloudStore` is the small interface behind it. On iOS, `UbiquitousCloudStore` implements it with `NSUbiquitousKeyValueStore`, under the key `progress`. `NoCloudStore` takes its place when a graph has its own `storageDirectory`.

Syncing needs the iCloud key-value entitlement. Without it, or without an iCloud account, the app works the same and progress stays on the device.
