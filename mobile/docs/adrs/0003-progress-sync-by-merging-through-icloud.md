# ADR 0003: Progress syncs by merging, through iCloud

## Status

Accepted (2026-12-26)

## Context

Players expect their progress on both their iPhone and iPad. Devices can be offline for days and then change the same data, and we do not want accounts or a server for a free app.

## Decision

- Progress is one small value: the best result for each position, and a **generation** number that goes up with every reset.
- Devices share it through iCloud's key-value store, under a single key.
- A device never replaces progress with what it receives. It **merges**: the best result wins for each position, and a higher generation wins outright. Merging gives the same answer in any order and any number of times, so all devices end up equal without comparing clocks.
- A device writes to iCloud only when the merged value differs from what iCloud holds. A write wakes the other devices, so writing back what they already know could go on forever.
- A value that this version cannot read is left alone, because it may come from a newer version of the app. The device keeps its own progress and tries again at the next change.
- The player can turn syncing off. Progress stays on the device, and what is already in iCloud stays there.

[Persistence](../architecture/persistence.md) describes the format and how the parts fit together.

## Consequences

- No accounts, no server, no conflicts for the player to resolve.
- Results can only improve or be reset. Undoing a single result would need a change to the format.
- A reset reaches every device, including one that was offline when it happened.
- Turning syncing back on, or signing in to another iCloud account, merges what is on the device with what is in that account.
- A new format must be one that older versions refuse to read, for example because it has an extra field.
- If the value in iCloud is ever damaged, syncing stops until something readable replaces it. Progress on each device is unaffected.
- Progress does not reach an Android app. `CloudStore` is the place to add another way of sharing.
- Syncing needs the iCloud key-value entitlement, and can only be fully tested on real devices.

## Alternatives considered

- **Last write wins.** Simple, but a device that was offline would erase what the others did.
- **One key per position.** The key-value store allows 1,024 keys, and there are 3,571 positions.
- **CloudKit.** Built for larger and structured data. Our data fits in a fraction of the 1 MB the key-value store allows.
- **Our own server.** It would reach Android, but needs accounts, hosting and a privacy policy to match.
