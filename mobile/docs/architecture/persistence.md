# Persistence

The shared code stores two small things: progress and settings. Both live in DataStore preferences files. There is no database, because nothing needs queries. Positions are read-only JSON that ships with the app.

| What | Where | Shared between devices |
| --- | --- | --- |
| Progress | `Application Support/datastore/progress.preferences_pb` | Yes, through iCloud |
| Settings | `Application Support/datastore/settings.preferences_pb` | No |
| The position opened last in each category, on iOS | `Application Support/last-positions.json` | No |

The iOS app keeps the last positions itself, in `LastPositions`. Each has its FEN, so it is found again when upstream moves it. Explored lines and the game in progress are not saved.

## How changes are saved

Both repositories hold the current value in memory as a `StateFlow`. A change shows there at once and is written in the background, always the latest value. Both files are read when the app creates the graph, before the first screen, so that screen already shows real values.

- A damaged file counts as empty. A setting with a value this version does not know gets its default, and the others keep theirs.
- If a write fails, for example because the device is full, the app carries on and the next change saves again.
- DataStore allows a file to be open only once, so an app creates one graph. Swift tests give each graph its own `storageDirectory`.

## Progress

`PlayerProgress` maps a position's FEN to the best result, together with a generation number that goes up with every reset. Positions are keyed by FEN so that progress survives upstream reordering its files.

```json
{"generation": 0, "results": {"8/3k4/8/8/8/8/2K5/2Q5 w - - 0 1": 17, "...": -1}}
```

A result is the number of half-moves it took, or `-1` for a failed attempt. Positions without an entry were never attempted. The same text is stored on the device and in iCloud. With every position solved it is about 150 KB, and a test keeps it under 500 KB. Mate puzzles are not recorded.

The reader is strict on purpose: it refuses text with fields it does not know, because saving again would lose them.

## Sync

`SyncedProgressRepository` syncs when the app starts, when progress changes, when another device's value arrives, and when the player turns syncing on:

1. Read the value in iCloud. If it cannot be read as progress, stop here and leave it alone.
2. Merge it into the progress on this device.
3. Write the result back only if it differs from what iCloud holds.

[ADR 0003](../adrs/0003-progress-sync-by-merging-through-icloud.md) explains why. `CloudStore` is the small interface behind it. On iOS, `UbiquitousCloudStore` implements it with `NSUbiquitousKeyValueStore`, under the key `progress`. `NoCloudStore` takes its place when a graph has its own `storageDirectory`.

Syncing needs the iCloud key-value entitlement. Without it, or without an iCloud account, the app works the same and progress stays on the device.
