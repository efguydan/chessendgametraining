# Release

## Goal

Get the [iOS app](ios-app.md) to TestFlight, and later to the App Store, with one command and no steps to remember. It must be impossible to sign it with another team's account, and nothing private may reach this public repository.

## Current state

- The lanes for TestFlight, for the store page and for the submission are ready. [Release](../architecture/release.md) describes them. Their checks and the unsigned release build are tried.
- `store_status` says what App Store Connect has, and what is missing. On 28 December 2026 that was the price, the countries, the licence, the contact for App Review and the content rights. `submit` is tried with a stand-in for Apple only.
- The app has its record in App Store Connect since 27 December 2026, so the name is ours. `account` confirms that the key, the team and the app belong together.
- Version 0.0.1 was uploaded on 27 December 2026, still built with Xcode 26. Signing, the upload and the tag worked. From 0.0.2 on we build with Xcode 27. `store_texts` and `store_pictures` ran on 28 December 2026 for the first time, as a trial.
- Apple approved 0.0.2 for testers from outside on 28 December 2026, and 0.0.3 a day later. They can join with the public link.
- The website is online, with a page for testers.
- The screenshots are made from the app by `make_pictures`, and are in the repository. [Release](../architecture/release.md#the-screenshots) says how. Make them again from the version that goes to the App Store.

## Stages

1. **Prototype.** Done.
2. **Owner's setup,** the first part of the list below. Done. The groups for testers inside and outside have builds since 28 December 2026.
3. **Internal TestFlight,** from version 0.0.1 on, one version for each upload: `beta`, then the app on a real iPhone. No review by Apple. Look at iCloud between two devices, and at a crash report with readable names.
4. **Store page:** website online, the screenshots, and the second part of the list. Set the price, the countries, the licence, the contact and the content rights now, and run `store_status`. When one of its checks is wrong, it has to show before the next stage: from the tag of 0.1.0 on, the lanes cannot be corrected for that version.
5. **App Store candidate:** when the app has everything its first public version should have, a pull request raises `MARKETING_VERSION` to 0.1.0, and sets `AppInfo.appStoreID` for the row in About that leads to rating the app. `beta` uploads it, and it is tested on TestFlight like any other build. Then `store_texts` and `store_pictures` give the page its version.
6. **App Store:** `store_status` until nothing is missing, then `develop` into `master`, then [`submit`](../architecture/release.md#submitting) sends that same build. If a check is wrong, never move the tag, but [submit by hand](../architecture/release.md#submitting). If something has to be fixed first, the next one is 0.1.1. The owner releases it by hand once Apple approves.

### Testers from outside

They can join since 28 December 2026, with a public link that is on [the website](../architecture/website.md#the-ios-beta). For a new version only the lane `testers` is needed. The owner set up the rest once in App Store Connect, by [Apple's guide](https://developer.apple.com/help/app-store-connect/test-a-beta-version/invite-external-testers/):

1. **TestFlight** > Test Information: a description, an email address for feedback, and a contact for the review. Testers can see the feedback address in TestFlight. It is typed in there, and stays out of this repository.
2. **TestFlight** > **+** next to External Testing: a group. `bundle exec fastlane testers` adds the uploaded version to it and submits it. The group has to be named "External Testing". Apple reviews the build first. Every upload of ours is a new version, so expect a review for each one.
3. In the group, **Create Public Link**, open to anyone. It is in `mobile/website/public/iosbeta.html`. If it ever changes, change it there.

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

Before the App Store. `store_status` shows which of these are done, except 6, 7 and 13, which Apple's API does not tell:

6. **Business** > Agreements > Compliance > Digital Services Act > Complete Compliance Requirements: trader or not.
7. **App Privacy** > Get Started. Our answer is "No, we do not collect data from this app", then Publish.
8. **App Information** > License Agreement > Edit: the text of `licence_agreement.txt` with name and contact, for all countries.
9. **App Information** > Age Ratings: look at the result after `store_texts`. We expect 4+.
10. **Pricing and Availability:** Add Pricing, 0.00. Then Set Up Availability > Specific Countries or Regions: all except China mainland and Vietnam.
11. The contact for App Review: name, telephone number and email address, in the files that [Release](../architecture/release.md#the-store-page) names, or typed into App Store Connect.
12. **App Information** > Content Rights: [Apple requires an answer](https://developer.apple.com/help/app-store-connect/reference/app-information/required-localizable-and-editable-properties). The app has content of others in it, such as Stockfish, the pieces and the positions, so the first answer is yes. The second one is whether we have the rights to all of it. Many positions come from a collection [without a licence text](ios-app.md#open-questions), so the owner has to judge that.
13. **App Information** > Digital Goods and Services in Your Apps: [some questions](https://developer.apple.com/help/app-store-connect/manage-app-information/complete-the-digital-goods-and-services-questionnaire), if they are there. If not, there is nothing to do. The answer for the EU cannot be changed for 12 months.

## Screenshots

Six for each device, all in dark: practise, lessons, play it out to the end, hint, mate puzzles, premoves. The first three matter most, because search results show them. [Release](../architecture/release.md#the-screenshots) has the sizes and the names.

- **What they show,** by [guideline 2.3.3](https://developer.apple.com/help/app-review/guideline-reference/2-3-3-screenshots): more than half of each set has to show the app in use on that device. Text around it is fine if it does not crowd out the app. The pictures have to match the version that is submitted.
- **What they must not have,** by guidelines 2.3.7 to 2.3.10: prices, names of other apps, other platforms, awards or claims nobody can check, or anything we have no right to use. Apple may read "free" as a price, so leave it out. If a device is drawn around the picture, use [Apple's own frames](https://developer.apple.com/app-store/marketing/guidelines/), unchanged.

**They are taken by a small script of our own, not by fastlane's `snapshot`.** `snapshot` needs a target with UI tests, and `xcodebuild test` can hang on the owner's Mac (see [CI](../architecture/ci.md#when-xcodebuild-test-hangs)). Its strength is many languages, and we have one. The app opens any screen, and plays any moves, with the launch arguments in `LaunchOptions.swift`. The layout is drawn with Swift, because it comes with Xcode and reads the app's own font.

**The iPhone Duo is still missing.** The script needs three things for it: a layout for each display that we show, a way to open and close the simulator, and to know which display `simctl io` takes. Device Hub, which comes with Xcode 27, opens and closes that simulator. Xcode 27.3 also has `XCUIHinge` for UI tests, but a simulator with iOS 27.2 does not support it.

## Decisions

Made by the owner on 27 December 2026, unless another date is given. [ADR 0005](../adrs/0005-releases-with-fastlane-from-the-owners-mac.md) has those about the tools.

- **Version:** every upload has a version of its own, which is also its tag. TestFlight starts with 0.0.1, and the App Store with 0.1.0, decided on 28 December 2026. Versions below that are for TestFlight only. The build we submit is one that was tested, so 0.1.0 goes through TestFlight too.
- **Category:** Games (Board, Strategy), then Education, like most chess apps. Apple asks for a licence for games in China mainland and in Vietnam, so the app is not offered there.
- **Subtitle:** "Play them out to the end".
- **Licence:** our own text, because Apple's standard one contradicts the GPL.
- **Screenshots:** six, dark, in three sizes, taken by our own script.
- **Copyright line,** decided on 28 December 2026: "2026 Efe Ejemudaro and contributors".

## Problems to expect

- **The GPL.** Apple's [minimum terms](https://www.apple.com/legal/internet-services/itunes/dev/minterms/) for a licence of our own limit the copy from the App Store to Apple devices. The GPL allows no such limit, and no wording resolves that fully. They also want the licence to be called non-transferable. Our text leaves that out on purpose, because it would contradict the GPL further. The [app's plan](ios-app.md#open-questions) says who has agreed and who was not asked.
- **The name.** Apple's guideline 4.1 forbids another developer's product name without approval. The note for the reviewer explains it.
- **iCloud.** The key-value store has no setting for a test environment, unlike CloudKit. Expect builds from Xcode, TestFlight and the App Store to share one player's results.
- **Deadlines in April 2027.** Apple then takes only builds made with the iOS 27 SDK or later, which is why we moved to Xcode 27 in December 2026. Apps built with the iOS 27.1 SDK or later then also need [screenshots for the iPhone Duo](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications). Only the 27.0 SDK would avoid them, so plan a fourth set. It needs a layout for each display that we show.

## Open questions

- **Countries that Apple adds later.** The dialog for the countries has a box for them. With it, the app would also be offered where a game may need a licence.
- **Digital goods,** if Apple asks: whether lessons and puzzles that cost nothing count as such. There is nothing to pay in the app either way.
- **Contact details.** Apple's minimum terms ask for the developer's name, address, telephone number and email address in the licence. The support page should also lead to a real contact, and so far has only GitHub.
- **Trader status in the EU.** A trader's address, telephone number and email address are shown there. Apple says that a hobbyist without commercial plans may not be one, but only the owner can answer.
- **A second set of texts in US English,** or UK English everywhere.
- Whether a position sent to Lichess counts as collected data. Apple's [definition](https://developer.apple.com/app-store/app-privacy-details/) leaves out what is only used to answer the request. We do not know how long Lichess keeps its logs.
