# Release

## Goal

Get the [iOS app](ios-app.md) to TestFlight, and later to the App Store, with one command and no steps to remember. It must be impossible to sign it with another team's account, and nothing private may reach this public repository.

## Current state

- The lanes for TestFlight and for the store page are ready. [Release](../architecture/release.md) describes them. Their checks and the unsigned release build are tried.
- The app has its record in App Store Connect since 27 December 2026, so the name is ours. `account` confirms that the key, the team and the app belong together.
- Version 0.0.1 was uploaded on 27 December 2026, still built with Xcode 26. Signing, the upload and the tag worked. The store page is not tried. From 0.0.2 on we build with Xcode 27.
- The website is online. The screenshots are designed, but not made from the finished app.

## Stages

1. **Prototype.** Done.
2. **Owner's setup,** the first part of the list below. Done, apart from the group for TestFlight, which needs a build.
3. **Internal TestFlight,** from version 0.0.1 on, one version for each upload: `beta`, then the app on a real iPhone. No review by Apple. Look at iCloud between two devices, and at a crash report with readable names.
4. **Store page:** website online, the screenshots, and the second part of the list.
5. **App Store candidate:** when the app has everything version 1 should have, a pull request raises `MARKETING_VERSION` to 1.0.0. `beta` uploads it, and it is tested on TestFlight like any other build. Then `store_texts` and `store_pictures` give the page its version.
6. **App Store:** a new lane submits that same build. It refuses one whose tag is not in `master`. If something has to be fixed first, the next one is 1.0.1. The owner releases it by hand once Apple approves.

### Testers from outside

They are possible after stage 3, and join with a public link that is on [the website](../architecture/website.md#the-ios-beta). The owner does this in App Store Connect, by [Apple's guide](https://developer.apple.com/help/app-store-connect/test-a-beta-version/invite-external-testers/):

1. **TestFlight** > Test Information: a description, an email address for feedback, and a contact for the review. Testers can see the feedback address in TestFlight. It is typed in there, and stays out of this repository.
2. **TestFlight** > **+** next to External Testing: a group. `bundle exec fastlane testers` adds the uploaded version to it and submits it. The group has to be named "External Testing". Apple reviews the build first. Every upload of ours is a new version, so expect a review for each one.
3. In the group, **Create Public Link**, open to anyone. It goes into `mobile/website/public/iosbeta.html`, in place of the placeholder. The website's test fails until then, so merge that page only afterwards.

The privacy policy has a part about TestFlight, in the app from the version after 0.0.1 on. So give testers from outside a later one, and keep what the policy promises:

- What they send is passed on to nobody. Never put a crash report, a screenshot or a comment into an issue, a pull request or a service of somebody else.
- Whoever writes to the feedback address can have their data deleted. In App Store Connect, open the feedback and choose Delete, or Delete Tester & Feedback.
- No copy is kept for longer than Apple keeps the original: one year for feedback, and for a crash report until the bug is fixed.

## What only the owner can do

Before the first upload, in App Store Connect:

1. **Business** > Agreements: accept what is open. A free app needs no bank or tax details.
2. **Users and Access** > Integrations > App Store Connect API > Team Keys > **+**. Access: Admin. Download the key. That works only once. A team key is for every app of the team, so an existing one with this role does as well.
3. Put the key in `~/.appstoreconnect/private_keys`, and write the settings file. `bundle exec fastlane check` says what goes in.
4. **Apps** > **+** > New App: iOS, "Chess Endgames Training", English (U.K.), `me.efedaniel.chessendgames`, SKU `chess-endgames`, Full Access. This shows whether the name is free.
5. In the app, **TestFlight** > **+** next to Internal Testing. Turn on automatic distribution, then invite yourself. Install TestFlight on the iPhone.

Before the App Store:

6. **Business** > Agreements > Compliance > Digital Services Act > Complete Compliance Requirements: trader or not.
7. **App Privacy** > Get Started. Our answer is "No, we do not collect data from this app", then Publish.
8. **App Information** > License Agreement > Edit: the text of `licence_agreement.txt` with name and contact, for all countries.
9. **App Information** > Age Ratings: look at the result after `store_texts`. We expect 4+.
10. **Pricing and Availability:** free, in every country except China mainland and Vietnam.
11. The contact for App Review: name, telephone number and email address, in the files that [Release](../architecture/release.md#the-store-page) names, or typed into App Store Connect.

## Screenshots

Six for each device, all in dark: practise, lessons, play it out to the end, hint, mate puzzles, premoves. The first three matter most, because search results show them. [Release](../architecture/release.md#the-store-page) has the sizes and the names.

- **What they show,** by [guideline 2.3.3](https://developer.apple.com/help/app-review/guideline-reference/2-3-3-screenshots): more than half of each set has to show the app in use on that device. Text around it is fine if it does not crowd out the app. The pictures have to match the version that is submitted.
- **What they must not have,** by guidelines 2.3.7 to 2.3.10: prices, names of other apps, other platforms, awards or claims nobody can check, or anything we have no right to use. Apple may read "free" as a price, so leave it out. If a device is drawn around the picture, use [Apple's own frames](https://developer.apple.com/app-store/marketing/guidelines/), unchanged.

**Taking them: a small script of our own, not fastlane's `snapshot`.** `snapshot` needs a target with UI tests, and `xcodebuild test` can hang on the owner's Mac (see [CI](../architecture/ci.md#when-xcodebuild-test-hangs)). Its strength is many languages, and we have one. The app already opens any screen with the launch arguments in `LaunchOptions.swift`. For each of the three simulators, one after the other, the script:

1. installs a debug build, because release builds ignore the arguments,
2. sets the status bar with `simctl status_bar <device> override`: 9:41, full signal, full battery,
3. starts the app with `-storage temporary -sound off` and the screen to show,
4. takes the picture with `simctl io <device> screenshot --mask=ignored`,
5. puts it into its layout, and saves it in the exact size without an alpha channel.

For the iPhone Duo, step 4 needs to know which display to take. Device Hub, which comes with Xcode 27, opens and closes that simulator. Xcode 27.3 also has `XCUIHinge` for UI tests, but a simulator with iOS 27.2 does not support it.

The arguments open a screen, but play no moves. `-fen` gives a position from the middle of a game. The script waits for two things: the drawings in the lessons, and an argument that shows premoves.

## Decisions

Made by the owner on 27 December 2026. [ADR 0005](../adrs/0005-releases-with-fastlane-from-the-owners-mac.md) has those about the tools.

- **Version:** every upload has a version of its own, which is also its tag. TestFlight starts with 0.0.1, and the App Store with 1.0.0. The build we submit is one that was tested, so 1.0.0 goes through TestFlight too.
- **Category:** Games (Board, Strategy), then Education, like most chess apps. Apple asks for a licence for games in China mainland and in Vietnam, so the app is not offered there.
- **Subtitle:** "Play them out to the end".
- **Licence:** our own text, because Apple's standard one contradicts the GPL.
- **Screenshots:** six, dark, in three sizes, taken by our own script.

## Problems to expect

- **The GPL.** Apple's [minimum terms](https://www.apple.com/legal/internet-services/itunes/dev/minterms/) for a licence of our own limit the copy from the App Store to Apple devices. The GPL allows no such limit, and no wording resolves that fully. They also want the licence to be called non-transferable. Our text leaves that out on purpose, because it would contradict the GPL further. The [app's plan](ios-app.md#open-questions) says who has agreed and who was not asked.
- **The name.** Apple's guideline 4.1 forbids another developer's product name without approval. The note for the reviewer explains it.
- **iCloud.** The key-value store has no setting for a test environment, unlike CloudKit. Expect builds from Xcode, TestFlight and the App Store to share one player's results.
- **Deadlines in April 2027.** Apple then takes only builds made with the iOS 27 SDK or later, which is why we moved to Xcode 27 in December 2026. Apps built with the iOS 27.1 SDK or later then also need [screenshots for the iPhone Duo](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications). Only the 27.0 SDK would avoid them, so plan a fourth set. It needs a layout for each display that we show.

## Open questions

- **Contact details.** Apple's minimum terms ask for the developer's name, address, telephone number and email address in the licence. The support page should also lead to a real contact, and so far has only GitHub.
- **Copyright line:** "2026 Chess Endgames Training contributors" for now, or the owner's name.
- **Trader status in the EU.** A trader's address, telephone number and email address are shown there. Apple says that a hobbyist without commercial plans may not be one, but only the owner can answer.
- **A second set of texts in US English,** or UK English everywhere.
- Whether a position sent to Lichess counts as collected data. Apple's [definition](https://developer.apple.com/app-store/app-privacy-details/) leaves out what is only used to answer the request. We do not know how long Lichess keeps its logs.
