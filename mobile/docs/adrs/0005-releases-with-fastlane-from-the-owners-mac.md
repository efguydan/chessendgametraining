# ADR 0005: Releases with fastlane, from the owner's Mac

## Status

Accepted (2026-12-27)

## Context

One person releases one app. The repository is public. The Mac also has a work account and a work certificate, which must never sign this app. GitHub is short of Macs, so a job there can wait for hours. The GPL asks for the source of every version we give out.

## Decision

- **fastlane, but little of it.** It builds, uploads to TestFlight, sends the store texts and screenshots, and submits the tested build. The texts and screenshots are files in this repository, and our own checks run before anything is sent.
- **On the owner's Mac, by a command.** No tag and no merge starts a release.
- **With the Xcode that the lanes name, now 27.** They find it by themselves, because the Mac may have an older one selected for other projects. CI follows once GitHub's machines are ready for it. [CI](../architecture/ci.md#xcode) says when.
- **Signing with a team key for App Store Connect,** with the Admin role, because people [report](https://developer.apple.com/forums/thread/698117) that signing fails with a lesser one. Xcode makes the certificates and the profiles. [Apple keeps the certificate](https://developer.apple.com/help/account/certificates/cloud-managed-certificates) for the App Store. The one for development, which signs the archive before that, is in the Mac's keychain. The team id and the key are outside the repository.
- **TestFlight takes builds from `develop` or `master`, the App Store only from `master`.**
- **The version is in the repository, the build number is not.** App Store Connect has the newest one, and the next build gets one more.
- **A public tag for every upload.** The lane makes it, right after the upload.

[Release](../architecture/release.md) describes how it works.

## Consequences

- Only this Mac can release. Nothing about signing is in GitHub, so nobody can take it from there.
- An Admin key reaches every app of the team. If it is lost, revoke it in App Store Connect.
- The Mac needs Ruby and about 100 gems. Bundler pins them, and they stay in a folder that git ignores.
- If the Mac or GitHub fails between the upload and the tag, the owner makes the tag by hand. The lane says how.
- A checkout does not say which build number it was released with. The tag does.

## Alternatives considered

- **Xcode's Organizer.** A few clicks, and enough for one app. But then nothing checks the team, the texts are typed by hand, and the tag gets forgotten.
- **`xcodebuild` and a script.** It can build, sign and upload. The store page and the build number need App Store Connect's API, which fastlane already speaks.
- **GitHub Actions.** The wait for a Mac, and an Admin key in the settings of a public repository.
- **Xcode Cloud.** [25 hours a month](https://developer.apple.com/news?id=ik9z4ll6) are included, and it signs without a key of ours. It would have to install a JDK for every build, and our checks could not look at the signed app before the upload. Look at it first if the Mac becomes a problem.
- **`match`.** It shares certificates in a team. There is no team.
