# Release

How the iOS app gets to TestFlight and to its page in the App Store, with fastlane in `mobile/iosApp/fastlane`. [ADR 0005](../adrs/0005-releases-with-fastlane-from-the-owners-mac.md) has the reasons, and the [plan](../plans/release.md) what is still to do.

## Commands

```bash
cd mobile/iosApp
SDKROOT="$(xcrun --sdk macosx --show-sdk-path)" bundle install   # once
bundle exec fastlane check           # what is still missing. Talks to nobody
bundle exec fastlane dry_run         # an unsigned release build. Talks to nobody
bundle exec fastlane account         # do the key, the team and the app belong together? Only reads
bundle exec fastlane beta            # build, sign, upload to TestFlight, tag
bundle exec fastlane store_texts     # send the texts. Submits nothing
bundle exec fastlane store_pictures  # send the screenshots. Submits nothing
```

`SDKROOT` is needed where the command line tools are newer than Xcode. The gems then do not compile without it. Ruby's version is in `.ruby-version`, and the one that comes with macOS is too old.

After every change of Xcode, Kotlin or fastlane, run `dry_run`. After a change of fastlane, run `account` too.

## The right team, every time

- The team and the key are in `~/.config/chess-endgames/release.conf`, outside the repository. Without that file no lane signs or uploads. `check` says what goes in.
- With a key, Xcode does not use the accounts that are signed in on the Mac.
- Before building, `beta` asks Apple whether this key's account has our app id, and whether the id belongs to the team in the settings. Another team's key fails here.
- After building, it reads the signature: the team, a certificate for the App Store, the app id, and iCloud. Only then does it upload.
- It refuses to run when variables from another project are set that fastlane would follow, and when a private id is found in a file of the repository. Xcode writes the team into the project when somebody chooses it there.

## Versions

- `MARKETING_VERSION` in `Config.xcconfig` is the version players see. It is raised by hand, in a pull request.
- The build number is the newest upload in App Store Connect plus one, across all versions: 0.0.1 (7) is followed by 1.0.0 (8). In the repository it stays 1, for development builds.
- After a failed upload, run the command again. Failed uploads count too, so no number comes twice.
- Once a version is in the App Store, every upload needs a higher one. `beta` refuses anything else.
- The commit has to be on GitHub, in `develop` or `master`, before a build starts. After the upload the lane tags it, such as `ios-0.0.1-3`, and pushes the tag. This is the source that the GPL asks for.

## The build

- Every release starts without the build folders of the app and of the core. Swift modules from another Xcode version are not always built again, and with only a part of the core's folder removed, debug information was missing. It takes two to five minutes.
- Kotlin is linked into the app, so there is one file with symbols for everything. Keep the archives in Xcode's Organizer, because crash reports need them.
- An unsigned archive cannot be signed later. It has lost the entitlement, and the app would ship without iCloud sync.
- `ITSAppUsesNonExemptEncryption` is false, because the app only uses the system's HTTPS. Apple then does not ask about encryption at every upload.

## The store page

| File in `fastlane/` | What it is |
| --- | --- |
| `metadata/en-GB/*.txt` | Name, subtitle, description, keywords and addresses, in UK English |
| `metadata/*.txt` | Categories and copyright |
| `metadata/review_information/notes.txt` | What App Review should know |
| `age_rating.json` | The answers about the content |
| `licence_agreement.txt` | Our own licence text. fastlane cannot send it |
| `screenshots/en-GB/` | The screenshots |

Both store lanes give the page the version from `Config.xcconfig`. Every version after the first also needs `metadata/en-GB/release_notes.txt`.

The screenshots come in three sets of six, as PNG or JPEG without an alpha channel, upright or sideways:

| Set | Size upright, in pixels | Simulator |
| --- | --- | --- |
| `iphone-large` | 1320 x 2868 | iPhone 17 Pro Max |
| `iphone-medium` | 1206 x 2622 | iPhone 17 Pro |
| `ipad` | 2064 x 2752 | iPad Pro 13-inch (M5) |

- Names are like `iphone-large-02-lessons.png`. fastlane tells the devices apart by the size of a picture, and shows them in the order of their names.
- [Apple's page](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications) names the medium iPhone as the required one, but its table lets the large one stand in. With both we are right either way, and one layout fits both. Smaller devices get a scaled copy.

## Tests

`ruby fastlane/tests/checks_test.rb`, from `mobile/iosApp`, covers the settings, the signature, the store texts and the screenshots, with made-up ids and pictures. It needs no gems and no Mac, and [CI](ci.md) runs it on Linux. Nothing checks whether the texts are true, so read them again when the app changes.
