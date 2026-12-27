# ADR 0003: Progress syncs by merging, through iCloud

## Status

Accepted (2026-12-26)

## Context

Players expect their progress on both their iPhone and iPad. Devices can be offline for days and then change the same data, and we do not want accounts or a server for a free app.

## Decision

- Progress is one small value: the best result for each position, a **generation** number that goes up with a reset, and a **lineage**, a random name for the shared progress it belongs to.
- Devices share it through iCloud's key-value store, under a single key.
- A device normally **merges** what it receives: the best result wins for each position. Merging gives the same answer in any order and any number of times, so all devices end up equal without comparing clocks.
- **A reset replaces.** Within one lineage, the higher generation wins outright and the other results are discarded.
- **A device that has never synced is not affected by earlier resets.** Every device starts a lineage of its own. When it finds another one in iCloud, it takes over that lineage and its generation, and keeps its own results. So a new iPhone does not lose what was solved before the first download, and its own resets do not clear what is in iCloud.
- **A reset with syncing off clears only that device.** The generation stays the same, so turning syncing on later brings back what is in iCloud. This is the less destructive reading of what the player asked for.
- A device writes to iCloud only when the merged value differs from what iCloud holds. A write wakes the other devices, so writing back what they already know could go on forever.
- A value that this version cannot read is left alone, because it may come from a newer version of the app. The device keeps its own progress and tries again at the next change.
- The player can turn syncing off. Progress stays on the device, and what is already in iCloud stays there.

[Persistence](../architecture/persistence.md) describes the format and how the parts fit together.

## Consequences

- No accounts, no server, no conflicts for the player to resolve.
- Results can only improve or be reset. Undoing a single result would need a change to the format.
- A reset reaches every device that has synced before, including one that was offline when it happened. **What that device solved in the meantime is discarded too**, because nothing tells results from before the reset from those after it.
- Turning syncing back on merges, unless another device was reset in the meantime. Signing in to another iCloud account merges, because that account has its own lineage.
- A new format must be one that older versions refuse to read, for example because it has an extra field.
- If the value in iCloud is ever damaged, syncing stops until something readable replaces it. Progress on each device is unaffected.
- Progress does not reach an Android app. `CloudStore` is the place to add another way of sharing.
- Syncing needs the iCloud key-value entitlement, and can only be fully tested on real devices.

## Alternatives considered

- **Last write wins.** Simple, but a device that was offline would erase what the others did.
- **Only a generation number.** Our first version. A new device starts at zero, so any earlier reset in iCloud would wipe what it had solved.
- **A list in iCloud of the devices that have synced.** It also tells new devices apart, but costs a write for every new device and gets confused when a player switches accounts.
- **One key per position.** The key-value store allows 1,024 keys, and there are 3,571 positions.
- **CloudKit.** Built for larger and structured data. Our data fits in a fraction of the 1 MB the key-value store allows.
- **Our own server.** It would reach Android, but needs accounts, hosting and a privacy policy to match.
