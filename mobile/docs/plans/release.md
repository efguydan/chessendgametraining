# Release

## Goal

Get the [iOS app](ios-app.md) to TestFlight, and later to the App Store, with one command and no steps to remember. It must be impossible to sign it with another team's account, and nothing private may reach this public repository.

## Current state

- A prototype is in `mobile/iosApp/fastlane`. Its checks, the unsigned release build and the store texts are tried. The screenshots have a folder and a check, and are not made yet. Nothing has been sent to Apple, so signing, uploading and everything after that are not.
- Already in the app: `ITSAppUsesNonExemptEncryption` is false, because the app only uses the system's HTTPS, so Apple does not ask about encryption at every upload. There is a privacy manifest, and the entitlement for iCloud.
- The app has no record in App Store Connect yet, and the website is not online.

## Approach

**fastlane, but little of it.** Xcode's Organizer can do an upload with a few clicks, and for one app that would be enough. fastlane earns its place with the checks around the upload, the build number, and the store texts as files that can be reviewed.

| Part | Used | Why |
| --- | --- | --- |
| `gym` (build), `pilot` (TestFlight) | Yes | Between the two, we look into the signed app before it leaves the Mac |
| `deliver` (store texts and screenshots), `precheck` (words Apple objects to) | Yes | Both are in the repository, and their limits are checked before anything is sent |
| Newest build number | Yes | Nobody has to count |
| `match`, `cert`, `sigh` (certificates) | No | They share certificates in a team. Xcode and Apple manage ours |
| `produce` (app record) | No | It does not work with a key |
| `snapshot` (taking screenshots) | No | See [Screenshots](#screenshots) |

**On the owner's Mac, by a command.** Not in GitHub Actions: a job can wait hours for a Mac, and the key that signs cannot be limited to one app, so it should not be in the settings of a public repository. A tag or a merge starts nothing. If the Mac becomes a problem, look at Xcode Cloud first: [25 hours a month](https://developer.apple.com/news?id=ik9z4ll6) are included, and Apple signs without a key of ours. It would need a JDK installed for every build.

**Signing with an App Store Connect key,** not with an Apple Account. Xcode makes the certificate and the profile, and [Apple keeps the certificate](https://developer.apple.com/help/account/certificates/cloud-managed-certificates). It has to be a team key with the Admin role: people [report](https://developer.apple.com/forums/thread/698117) that signing fails with a lesser one.

### The right team, every time

- The team and the key are in `~/.config/chess-endgames/release.conf`, outside the repository. Without that file no lane signs or uploads.
- With a key, Xcode does not use the accounts that are signed in on the Mac.
- Before building, the lane asks Apple whether this key's account has our app id, and whether the id belongs to the team in the settings. Another team's key fails here.
- After building, it reads the signature: the team, a certificate for the App Store, the app id, and iCloud. Only then does it upload.
- It refuses to run when variables from another project are set that fastlane would follow, and when a private id is found in a file of the repository. Xcode writes the team into the project when somebody chooses it there.

### Versions

- `MARKETING_VERSION` in `Config.xcconfig` is the version players see. It is raised by hand, in a pull request.
- The build number is the newest one in App Store Connect plus one. It is not in the repository, where it stays 1 for development builds.
- After a failed upload, run the command again. Failed uploads count too, so no number comes twice.
- After an upload, the lane tags the commit, such as `ios-1.0.0-3`, and pushes the tag. The GPL asks for the source of every version we give out, and this is it. The commit has to be on GitHub before the build starts.

### Using it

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

### Screenshots

[Apple's list](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications) has many sizes. We make three:

| Set | Size upright, in pixels | Simulator |
| --- | --- | --- |
| `iphone-large` | 1320 x 2868 | iPhone 17 Pro Max |
| `iphone-medium` | 1206 x 2622 | iPhone 17 Pro |
| `ipad` | 2064 x 2752 | iPad Pro 13-inch (M5) |

Apple's page names the medium iPhone as the required one, but its table lets the large one stand in. With both we are right either way, and one layout fits both, because the shape is the same. Smaller devices get a scaled copy. The iPad pictures are required because the app runs on iPad.

- **Files:** 1 to 10 for each set, PNG or JPEG, without an alpha channel, upright or sideways. They go in `mobile/iosApp/fastlane/screenshots/en-GB`, with names such as `iphone-large-01-lesson.png`. fastlane tells the devices apart by the size of a picture, and shows them in the order of their names. `check` and `store_pictures` report what is missing or wrong.
- **What they show,** by [guideline 2.3.3](https://developer.apple.com/help/app-review/guideline-reference/2-3-3-screenshots): more than half of each set has to show the app in use on that device. Text around it is fine if it does not crowd out the app. The pictures have to match the version that is submitted.
- **What they must not have,** by guidelines 2.3.7 to 2.3.10: prices, names of other apps, other platforms, awards or claims nobody can check, or anything we have no right to use. Apple may read "free" as a price, so leave it out. If a device is drawn around the picture, use [Apple's own frames](https://developer.apple.com/app-store/marketing/guidelines/), unchanged.
- **The first three** matter most, because search results show them.

**Taking them: a small script of our own, not `snapshot`.** `snapshot` needs a target with UI tests, and `xcodebuild test` can hang on the owner's Mac (see [CI](../architecture/ci.md#when-xcodebuild-test-hangs)). Its strength is many languages, and we have one. The app already opens any screen with the launch arguments in `LaunchOptions.swift`. For each of the three simulators, one after the other, the script:

1. installs a debug build, because release builds ignore the arguments,
2. sets the status bar with `simctl status_bar <device> override`: 9:41, full signal, full battery,
3. starts the app with `-storage temporary -sound off` and the screen to show,
4. takes the picture with `simctl io <device> screenshot --mask=ignored`,
5. puts it into its layout, and saves it in the exact size without an alpha channel.

The arguments open a screen, but play no moves. `-fen` gives a position from the middle of a game. A queue of premoves or the result of a game would need a new argument.

## Stages

1. **Prototype.** Done, apart from the decisions below.
2. **Owner's setup,** the first part of the list below. `check` and `account` then pass.
3. **Internal TestFlight:** `beta`, then the app on a real iPhone. No review by Apple. Look at iCloud between two devices, and at a crash report with readable names.
4. **Store page:** website online, the script and the screenshots, `store_texts` and `store_pictures`, and the second part of the list.
5. **App Store:** a lane that submits a build that was tested on TestFlight. It refuses a build whose tag is not in `master`. The owner releases it by hand once Apple approves.

External testers are possible after stage 3. They need a review, a description, an email address for feedback and a contact.

## What only the owner can do

Before the first upload, in [App Store Connect](https://appstoreconnect.apple.com):

1. **Business** > Agreements: accept what is open. A free app needs no bank or tax details.
2. **Users and Access** > Integrations > App Store Connect API > Team Keys > **+**. Access: Admin. Download the key. That works only once. A team key is for every app of the team, so an existing one with this role does as well.
3. Put the key in `~/.appstoreconnect/private_keys`, and write the settings file. `bundle exec fastlane check` says what goes in.
4. **Apps** > **+** > New App: iOS, "Chess Endgames Training", English (U.K.), `me.efedaniel.chessendgames`, SKU `chess-endgames`, Full Access. This shows whether the name is free.
5. In the app, **TestFlight** > **+** next to Internal Testing. Turn on automatic distribution, then invite yourself. Install TestFlight on the iPhone.

Before the App Store:

6. **Business** > Agreements > Compliance > Digital Services Act > Complete Compliance Requirements. Apple asks everybody whether they are a trader. A trader's address, telephone number and email address are shown in the EU. Apple says that a hobbyist without commercial plans may not be one, but only the owner can answer.
7. **App Privacy** > Get Started. Our answer is "No, we do not collect data from this app", then Publish.
8. **App Information** > License Agreement > Edit: the text of `licence_agreement.txt` with name and contact, for all countries.
9. **App Information** > Age Ratings: look at the result after `store_texts`. We expect 4+.
10. **Pricing and Availability:** free, and the countries. See the decisions.
11. The contact for App Review: name, telephone number and email address.

## Decisions to be made

| Question | Recommendation |
| --- | --- |
| fastlane, or Xcode by hand? | fastlane as above |
| Which branches may go to TestFlight? | `develop` and `master`. The App Store gets only what is in `master` |
| May the lane push the tag? | Yes. Otherwise it is the step that gets forgotten |
| The first version number | 1.0.0 from the first upload, because the build we test is the build we submit |
| Category | Games (Board, Strategy), then Education, like most chess apps. Apple asks for a licence for games in China mainland and in Vietnam, so leave those two out |
| Licence | Our own text. Apple's standard one contradicts the GPL |
| Subtitle | "Play them out to the end" |
| How to take the screenshots | Our own script, in three sizes |
| Copyright line | "2026 Chess Endgames Training contributors", or the owner's name |

## Problems to expect

- **The GPL.** Apple's [minimum terms](https://www.apple.com/legal/internet-services/itunes/dev/minterms/) for a licence of our own limit the copy from the App Store to Apple devices. The GPL allows no such limit, and no wording resolves that fully. Upstream's author [agrees](https://github.com/supertorpe/chessendgametraining/issues/102) to the app. Stockfish's authors were not asked. Lichess ships Stockfish with a licence text of its own.
- **Contact details.** The same terms ask for the developer's name, address, telephone number and email address in the licence. The support page should also lead to a real contact, and so far has only GitHub.
- **The name.** Apple's guideline 4.1 forbids another developer's product name without approval. The note for the reviewer explains it.
- **Gradle inside the archive** works. The lane removes the whole build folder of the core first, because Swift modules from another Xcode version are not always built again. With only a part of it removed, debug information was missing. A release build takes about two minutes.
- **Crash reports.** Kotlin is linked into the app, so there is one file with symbols for everything. Keep the archives in Xcode's Organizer.
- **An unsigned archive cannot be signed later:** it has lost the entitlement, and the app would ship without iCloud sync.
- **iCloud.** The key-value store has no setting for a test environment, unlike CloudKit. Expect builds from Xcode, TestFlight and the App Store to share one player's results.
- **Xcode.** Stay on 26 for now. Kotlin is not tested with 27 yet, and from April 2027 apps built with the iOS 27.1 SDK need [screenshots for one more iPhone](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications).
- **Bitcode** is no longer used. **Size** is no problem: about 10 MB, or 4 MB compressed, before Apple's encryption.

## Testing

- `ruby fastlane/tests/checks_test.rb`, from `mobile/iosApp`: the settings, the signature, the texts and the screenshots, with made-up ids and pictures.
- `dry_run` for the build itself, and after every change of Xcode, Kotlin or fastlane.
- `account` is the first thing to run after a fastlane update.

## Open questions

- Whether the name is free.
- Whether a position sent to Lichess counts as collected data. Apple's [definition](https://developer.apple.com/app-store/app-privacy-details/) leaves out what is only used to answer the request. We do not know how long Lichess keeps its logs.
- CI starts the macOS job when only a store text or a screenshot changes. Leave `mobile/iosApp/fastlane` out of its list, and run the test above on Linux instead.
