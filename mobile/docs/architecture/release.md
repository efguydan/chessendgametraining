# Release

How the iOS app gets to TestFlight and to the App Store, with fastlane in `mobile/iosApp/fastlane`. [ADR 0005](../adrs/0005-releases-with-fastlane-from-the-owners-mac.md) has the reasons, and the [plan](../plans/release.md) what is still to do.

## Commands

```bash
cd mobile/iosApp
SDKROOT="$(xcrun --sdk macosx --show-sdk-path)" bundle install   # once
bundle exec fastlane check           # what is still missing. Does not talk to Apple
bundle exec fastlane dry_run         # an unsigned release build. Does not talk to Apple
bundle exec fastlane make_pictures   # make the screenshots, in simulators. Does not talk to Apple
bundle exec fastlane account         # do the key, the team and the app belong together? Only reads
bundle exec fastlane beta            # build, sign, upload to TestFlight, tag
bundle exec fastlane testers         # send our version to Apple's review, then to testers from outside
bundle exec fastlane store_texts     # send the texts. Submits nothing
bundle exec fastlane store_pictures  # send the screenshots. Submits nothing
bundle exec fastlane store_status    # what the App Store has, and what is missing. Only reads
bundle exec fastlane submit          # send the tested build to Apple's review for the App Store
```

`SDKROOT` is needed where the command line tools are newer than Xcode. The gems then do not compile without it. Ruby's version is in `.ruby-version`, and the one that comes with macOS is too old.

Releases are built with Xcode 27, because from April 2027 Apple takes no builds from an older one. The lanes take the selected one if it is 27, and otherwise the newest 27 in `/Applications`. They never take a beta. If it is elsewhere, name it: `DEVELOPER_DIR=…/Xcode.app/Contents/Developer bundle exec fastlane dry_run`.

Run `dry_run` before every upload, and after every change of Xcode, Kotlin or fastlane. Until [CI has Xcode 27](ci.md#xcode), nothing else builds the app with the iOS 27 SDK. After a change of fastlane, run `account` too.

**Do not share the output of `beta`, or the files in `~/Library/Logs/gym`.** They have the team id and the ids of the key in them.

## The right team, every time

- The team and the key are in `~/.config/chess-endgames/release.conf`, outside the repository. Without that file no lane signs or uploads. `check` says what goes in.
- With a key, Xcode does not use the accounts that are signed in on the Mac.
- Before building, `beta` asks Apple whether this key's account has our app id, and whether the id belongs to the team in the settings. Another team's key fails here.
- Xcode signs twice. The archive gets a development certificate from the Mac's keychain, and the export then gets the one for the App Store, which Apple keeps unless the keychain has one. Xcode takes only certificates of the team it is given, so it should use the work team's for neither.
- The lane does not rely on that. After building, it reads the signature of what would be uploaded: the team, a certificate for the App Store, the app id, and iCloud. Only then does it upload.
- No lane runs when a variable is set that would change what fastlane or Xcode does, such as one of another project. `XCODE_XCCONFIG_FILE` is among them, because it wins over the team we pass. The lanes that talk to Apple also stop when a private id is found in a file of the repository. Xcode writes the team into the project when somebody chooses it there.

## Versions

- `MARKETING_VERSION` in `Config.xcconfig` is the version players see. It is raised by hand, in a pull request, before every upload. `beta` refuses a version that has its tag already.
- The build number is the newest upload in App Store Connect plus one, across all versions: 0.0.1 (1) is followed by 0.0.2 (2). In the repository it stays 1, for development builds.
- Uploads that fail in Apple's checks count too, so no number comes twice.
- Once a version is in the App Store, every upload needs a higher one. `beta` refuses anything else.

## The tag

Every upload is a release of its own, with a version of its own, and the version is its public tag, such as `0.0.1`. This is the source that the GPL asks for.

- **Before the build,** the commit has to be on GitHub, in `develop` or `master`. The tag must not exist yet, and `git push --dry-run` has to work for it.
- **Right before the upload,** the lane checks again that nothing in the checkout has changed since the start.
- **After the upload,** the lane makes the tag on GitHub. `git fetch --tags` brings it to the Mac.

When something fails at the end, the lane says what to do:

- **The build is uploaded, but the tag is missing.** Do not run `beta` again. That would upload another build and leave this one without a tag. Run the command that the lane shows: `git push origin <commit>:refs/tags/0.0.1`.
- **The upload failed.** Apple may have the build all the same. Wait a few minutes, and look under TestFlight in App Store Connect. If the build is there, tag it with that command. If it is not, run `beta` again.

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
| `metadata/review_information/notes.txt` | What App Review should know. The contact goes beside it, in `first_name.txt`, `last_name.txt`, `phone_number.txt` and `email_address.txt`, which git ignores |
| `age_rating.json` | The answers about the content |
| `licence_agreement.txt` | Our own licence text. fastlane cannot send it |
| `screenshots/en-GB/` | [The screenshots](#the-screenshots) |

Both store lanes first give the page the version from `Config.xcconfig`, which makes or renames it there. Then they show a preview, and ask before they send the rest. The preview leaves out the categories and the age rating. A version is never released by itself after its review. Every version after the first also needs `metadata/en-GB/release_notes.txt`.

## Submitting

`store_status` shows what App Store Connect has for the version, and what is still missing. It changes nothing, and its output has nothing private in it: of the contact for App Review it only says whether it is set.

- **Missing** is what stops `submit`: a text, a screenshot, the category, an answer about the content, the copyright, content rights, the price, the countries, our licence with a contact in it, the contact for App Review, a release by hand, or a build that testers have. It has to be the newest upload of the version, because the tag is that one's.
- **"It stops nothing"** is what is there but not as in the repository. So a text can be corrected after the tag, for example when Apple objects to it.
- **What Apple's API does not tell,** the lane lists each time with a link: [App Privacy](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy), [trader or not](https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements), and the [questions about digital goods](https://developer.apple.com/help/app-store-connect/manage-app-information/complete-the-digital-goods-and-services-questionnaire). Once the countries are chosen, Apple reports a missing trader status for each of them, and the lane shows that.

**Run it before the version is raised to 1.0.0,** once the price, the countries, the licence, the contact and the content rights are set. Those rows are the same for every version. After the tag, the lanes are what they were at its commit, so a check that is wrong cannot be corrected for that version any more.

`submit` sends the version from `Config.xcconfig` to Apple's review, with the build that is on TestFlight. It uploads nothing and leaves the page as it is.

1. Merge `develop` into `master` with a merge commit. After a squash, `master` would not have the tag.
2. `git fetch --tags --force && git checkout 1.0.0`
3. `bundle exec fastlane submit`. It names everything that is in the way at once: a version below 1.0.0, a commit other than the tag's, changes that are not committed, a tag that is not in `master` on GitHub, or something that `store_status` lists as missing. fastlane then checks that the page's addresses answer, and looks for words that Apple refuses. After that comes the question. After a yes, the lane looks at everything once more, and stops when something is not as it was shown.
4. When Apple approves, release the version by hand: its page in App Store Connect > [Release This Version](https://developer.apple.com/help/app-store-connect/manage-your-apps-availability/select-an-app-store-version-release-option).

**If a check is wrong and stops you, never move the tag. Submit by hand instead,** on the version's page in App Store Connect: choose the newest build of the version, see that it is released manually, then Add for Review, and [Submit for Review](https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-an-app). A tag that was moved no longer says what is in the build.

If Apple has the version already, or has approved it, the lane says so and does nothing. If Apple refuses the submission itself, the lane shows the reason. A draft can then be left over, and it has to be deleted before the next try: App Review > Draft Submissions. When Apple does not show the version in its review within a minute, the lane says so, and that it may have been sent all the same: look under App Review first. If Apple rejects the app, answer or cancel that submission under App Review first.

How it is made, in `fastlane/checks`:

- `store_reader.rb` asks Apple, and `store_page.rb` compares the answers with our files and says what they mean.
- Before anybody has set a price, Apple answers with a [price schedule](https://developer.apple.com/documentation/appstoreconnectapi/get-v1-apps-_id_-apppriceschedule) for the USA all the same. Only its [prices](https://developer.apple.com/documentation/appstoreconnectapi/get-v1-apppriceschedules-_id_-manualprices) tell, and they are then a resource that does not exist.
- Before anybody has chosen countries, Apple says that the [availability](https://developer.apple.com/documentation/appstoreconnectapi/get-v1-apps-_id_-appavailabilityv2) does not exist. This is no mistake in the request.
- A country that Apple keeps closed, with a reason such as `CANNOT_SELL_CASINO`, is only a remark. `CANNOT_SELL` alone is no reason: every country [says it](https://developer.apple.com/forums/thread/840074) until the first release.
- An upload that Apple refuses early never becomes a build. So the lane reads the [uploads](https://developer.apple.com/documentation/appstoreconnectapi/get-v1-apps-_id_-builduploads) too.
- A new version is set to be released by itself after the review. `store_texts` sets it to by hand, and `submit` refuses it otherwise.
- `submit` runs fastlane's check of the page, `precheck`, by itself. Inside `upload_to_app_store`, fastlane 2.243.0 submits whatever the check finds.
- fastlane's word is not enough: the lane asks Apple again whether the version is in the review, also after an error.

## The screenshots

They come in three sets of six, as PNG or JPEG without an alpha channel, upright or sideways:

| Set | Size upright, in pixels | Simulator |
| --- | --- | --- |
| `iphone-large` | 1320 x 2868 | iPhone 18 Pro Max |
| `iphone-medium` | 1206 x 2622 | iPhone 18 Pro |
| `ipad` | 2064 x 2752 | iPad Pro 13-inch (M5) |

- Names are like `iphone-large-02-lessons.png`. fastlane tells the devices apart by the size of a picture, and shows them in the order of their names.
- **From April 2027 a fourth set is required,** for the iPhone Duo. [Apple asks for it](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications) from every app built with the iOS 27.1 SDK or later, and ours is. The outer display has 1398 x 2034 pixels upright, and the inner one 2007 x 2853. fastlane takes these sizes, but `StorePictures`, `StorePage` and `make_pictures` do not know them yet. The comment at `DEVICES` in `picture_list.rb` says what is missing.
- [Apple's page](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications) names the medium iPhone as the required one, but its table lets the large one stand in. With both we are right either way, and one layout fits both. Smaller devices get a scaled copy.

`bundle exec fastlane make_pictures` makes all of them, in 7 to 10 minutes, and replaces the old ones once it has every new one. Every run builds the app from nothing, so only the first one on a Mac takes longer, for the downloads. Everything on the way is in `build/pictures`, where git does not see it. Its parts are in `fastlane/pictures`:

| File | What it does |
| --- | --- |
| `picture_list.rb` | What the pictures show: headlines, positions, moves, devices and the layout's measures. Change a picture here |
| `picture_maker.rb` | Builds a debug app, makes one simulator after the other, starts the app for each screen and takes it |
| `layout.swift` | Draws the headline, and the screen below it, with Core Graphics and the app's font. No alpha channel |

- **Nothing is left to chance.** The app gets its position and every move of both sides as launch arguments, and starts with no progress. It writes a file when the screen is ready, and the script then waits until nothing has moved on it for eight seconds. A second run shows the same, unless the app, Xcode or the simulator's system has changed. Not always to the last bit: the system's glass can come out a few shades lighter or darker, which nobody sees. So commit only pictures that have really changed.
- **The status bar** shows 9:41 and a full battery, whatever the Mac is set to. The iPad also shows a date, Tuesday 9 January.
- **The simulators** have the newest iOS 27 on the Mac. They are called "Endgames pictures" and are deleted afterwards. A run that was killed can leave one behind, and the next run deletes it. For the same reason, never start two runs at once: they delete each other's simulators and write into the same folder.
- **The pictures are in git,** so that a pull request shows them. Look at every one before committing. They are public.

## Tests

`ruby fastlane/tests/checks_test.rb`, from `mobile/iosApp`, covers the settings, the variables, the search for Xcode, the tag, the signature, the store texts, the screenshots and what the lanes say about the store page, and that nothing private is in git. It also compares the list of the screenshots with the lessons, the mate puzzles and the app's launch arguments. Ids and pictures are made up, and a folder stands in for GitHub. It needs no gems and no Mac, and [CI](ci.md) runs it on Linux. Nothing checks whether the texts are true, so read them again when the app changes.

`ruby fastlane/tests/submit_test.rb` runs `store_status` and `submit` as they are, with fastlane's own code, in a small repository that it makes. `apple_stand_in.rb` answers in the place of Apple, and nothing goes over the network. It takes about 40 seconds and needs the gems, but no Mac, so CI runs it too. It proves what we send, and not that Apple accepts it.
