# Worklog

One short entry per merged pull request, newest first.

## No layout for a half-folded iPhone Duo (January 2027)

- **Decisions:** the owner dropped it. Half folded, the app keeps the layout for the open phone. We know of no rule by Apple that asks for more. From April 2027 it wants screenshots of the iPhone Duo, and those do not need it.
- **Also:** the unfinished branch is deleted. It was never on GitHub.
- **Verified:** nothing to check, because only documents changed.

## A test that always failed on GitHub (January 2027)

- **Landed:** the macOS checks can pass again. Since the short lessons, one test failed on every Mac that GitHub gave us. It expected a notice at once, which comes a moment later in a window without a scene. Now it checks that the notice comes before the screen is gone.
- **Also:** the app was never affected: in its own window the notice comes at once. The failures were overlooked, because most red runs are only those without a Mac.
- **Deviations, follow-ups:** none.
- **Verified:** app tests on iOS 27.2 and 26.5 on the owner's Mac. In a small app of its own, which runs as on GitHub, the new check passes, and it fails when the notice comes only at the end. Not verified: a run on GitHub, which needs one of its Macs. A small change, so without a review of its own.

## Version 0.1.1 (January 2027)

- **Landed:** the version is 0.1.1. Testers read what is new, and the App Store has a text for it too, which every version after the first needs.
- **Deviations, follow-ups:** none.
- **Verified:** the tests of the release tools, and an unsigned release build. The screenshots were made again and compared with the old ones: 12 are identical, and in the other six nothing visible changed, so the old files stay. A small change, so without a review of its own.

## Only your own pieces (January 2027)

- **Landed:** after stepping back to the opponent's turn, the player can no longer move the opponent's pieces. That happened by mistake, and the result then did not count. Only "Move both sides" in the menu allows it. The player can still let the opponent move, step on or solve.
- **Decisions:** the owner asked for it. Hint rests on the opponent's turn too, because it would show a move that nobody can play.
- **Deviations, follow-ups:** none.
- **Review:** nothing serious. Two tests no longer proved what their names say: one is gone, and the other covers both sides' turns now.
- **Verified:** the shared tests, and app tests on iOS 27.2 and 26.5. Not verified: a real device.

## One button to the App Store (December 2026)

- **Landed:** on Home, the button "Get it on the App Store" stands where the icon and the line "Free on the App Store" were. The owner asked for it.
- **Deviations, follow-ups:** none.
- **Verified:** the website's test, and pictures on a desktop and a phone. A small change, so without a review of its own.

## The website leads to the App Store (December 2026)

- **Landed:** Home says that the app is free on the App Store, with a button to it, and has a small link to the beta. The beta page and Support lead there too. A test compares the links with the app's number in `AppInfo.swift`.
- **Decisions:** the beta page stays, for those who want new versions early.
- **Also:** the plans say that 0.1.0 was approved and released.
- **Deviations, follow-ups:** none.
- **Verified:** the website's test, and pictures of the changed pages on a desktop and a phone. A small change, so without a review of its own.

## Version 0.1.0 (December 2026)

- **Landed:** the version is 0.1.0, the first one meant for the App Store. About has a row to rate the app. The store description names "How to approach it", and the iPad's picture of a lesson is new, because the note about AI shows in it.
- **Deviations, follow-ups:** the row to rate the app leads nowhere until the app is in the App Store. Testers are told.
- **Verified:** all 18 screenshots were made again and looked at. The other 17 are the same to the eye, so the old files stay. The tests of the release tools, and app tests on iOS 27.2 and 26.5. A small change, so without a review of its own.

## The App Store starts with 0.1.0 (December 2026)

- **Landed:** `submit` and `store_status` take 0.1.0 as the first version for the App Store, and no longer 1.0.0. Versions below it are for TestFlight only.
- **Decisions:** the owner chose the number, and that the positions from M. Croitor's collection stay in the app for the release. The collection has no licence text, and the question about it has no answer yet.
- **Deviations, follow-ups:** none.
- **Verified:** the tests of the release tools.

## How to approach it (December 2026)

- **Landed:** 32 of the 132 subcategories say how to approach them. 19 have a short lesson with a goal, a plan in three steps, the typical mistake and an example to step through. 13 lead to the classic lessons that fit, with a sentence where they fit only in part. A row above the positions opens it, and so does the last entry of the practice menu, on top of the running game.
- **Decisions:** the other subcategories are nearly all composed studies, each with a trick of its own, so they have no lesson and no row. The page never opens by itself. The owner read and approved every text. No lesson says how many moves a win takes. While a page covers a game, premoves and finishing an easy win wait.
- **Also:** a double tap on "Play position 1" could start Solve, so the tools rest for a moment when a game comes up. The note about AI has other words now: the owner wanted it to begin with the moves being checked by the engine. So Stockfish checked all 379 moves that the lessons rely on, and CI wants its answer for each. It agrees on 374. The other five are draws in "The wrong bishop", which the tablebase proves.
- **Follow-ups:** 13 more texts, if players use these. A remark after a game that says where the win was lost.
- **Review:** in three parts. A second reader corrected nine of the eleven texts before the owner read them. In the core and the content, nothing serious. In the app, swiping back from the middle of a page to a game froze the navigation, and the game was lost: fixed.
- **Verified:** the content's check, 6,000 random games with a covered board, pictures before and after on three devices, and app tests on iOS 27.2 and 26.5. The owner tried it on an iPhone. Not verified: VoiceOver by ear, iOS 17, and an open iPhone Duo.

## Version 0.0.3 (December 2026)

- **Landed:** the version is 0.0.3, and testers read what is new in it and what to try.
- **Deviations, follow-ups:** none.
- **Verified:** the tests of the release tools, and an unsigned release build with Xcode 27. A small change, so without a review of its own.

## A note about AI in the lessons (December 2026)

- **Landed:** each of the 26 classic lessons says below its typical mistake that it was written with AI, that the moves are checked by computer, and that the explanations may be wrong. A link leads to the page for reporting a mistake. CI now runs the check of the lessons, which keeps that sentence true.
- **Decisions:** the owner wanted the note and approved its words. It stands at the end of the text, so that no lesson opens with a warning.
- **Also:** links between paragraphs can be hit up to 12 points from their words, in the whole app. Only the words reacted before. The check also proves the first move of "The breakthrough", which has eight pieces.
- **Follow-ups:** the App Store picture of a lesson on an iPad has to be made again, because the note shows in it.
- **Review:** no mistake in the app. Fixed: links above text that can be selected were still hard to hit, and a test did not notice when a link was too low.
- **Verified:** "The typical mistake" is the same to the pixel in 144 combinations, touches on the links in a simulator, and app tests on iOS 27.2 and 26.5. Not verified: a real device, and VoiceOver by ear.

## A choice of sounds (December 2026)

- **Landed:** players choose one of four sets of sounds in Settings: Felt, Wood, Marimba and Plain, which has the sounds from before. A tap plays a move, a capture and a solved position. All sounds are CC0, and `make.py` in `Artwork/Sounds` makes the new ones again from their sources.
- **Decisions:** Felt is the default, also for people who have the app already. The choice stays on the device, like the switches for sounds and haptics. Requests now go to the player directly and not through the main thread, so a move sounds a little sooner.
- **Follow-ups:** the half-folded iPhone Duo comes after version 0.0.3, by the owner's decision.
- **Review:** no serious mistake. Fixed: the launch argument for the set also worked in a release build, and no test noticed a sound that starts in the middle.
- **Verified:** random requests with muted players, each source and its licence, and Settings before and after on five devices. App tests on iOS 27.2 and 26.5. Not verified: anything by ear, a real iPhone, the silent switch, and other music.

## The copyright line (December 2026)

- **Landed:** the store page names the owner and contributors in its copyright line. Older entries here say less about how reviews are done.
- **Deviations, follow-ups:** none.
- **Verified:** the tests of the release tools. A small change, so without a review of its own.

## The way into the App Store (December 2026)

- **Landed:** `store_status` shows what App Store Connect has for the App Store and what is still missing, and only reads. `submit` sends the build that was tested on TestFlight to Apple's review. It refuses while anything is missing, below version 1.0.0, or away from a tag in `master`. It asks first, and looks again after the answer.
- **Decisions:** `submit` uploads nothing and leaves the page alone. The owner releases by hand. If a check turns out to be wrong after the tag is made, the tag is never moved: the version is submitted by hand.
- **Follow-ups:** the owner's steps in App Store Connect, in [the plan](plans/release.md#what-only-the-owner-can-do). The app's number for the row that rates it.
- **Review:** nothing goes out without the question. Fixed: after a failed upload an older build than the tagged one could have gone out, the page could change while the question was open, and an error on the way hid that the version may have been sent.
- **Verified:** the lanes with a stand-in for Apple, which CI now runs too, and each safeguard taken out once. `store_status` against the real App Store Connect, and `submit` as far as its refusal. Not verified: a real submission, and what Apple answers once the page is filled in.

## Layouts for the iPhone Duo, closed and open (December 2026)

- **Landed:** on an iPhone Duo on its side, a lesson has its text beside a board that is twice as large as before when closed. Home shows everything at once when the phone is open, and the controls beside the board have enough room. Closed and upright, everything is as wide as the board. The main button takes two lines before its words are cut off.
- **Decisions:** the rules are about space and name no device. So windows on an iPad change too: up to 925 points wide, the board gives the controls up to 49 points. Practice keeps its own menu, because Apple's looked different on other iPhones and iPads.
- **What today's iPhones and iPads see:** the same as before, apart from the main button at larger text sizes, where "Random position" and others were cut off. With Display Zoom, that button is also wider.
- **Follow-ups:** the half-folded phone, on a branch of its own. In very narrow windows on an iPad, "Clear 3 premoves" is still cut off.
- **Review:** the design held, and 411 of 412 pictures of full screens were the same as before. Fixed: very large text on a closed Duo, cut-off words in the main button, a main button that all but vanished in tiny windows, a board that gave up too much in windows, and tests that missed four of the rules.
- **Verified:** pictures before and after on iPhone SE, 18 Pro, 18 Pro Max and iPad 11 at four text sizes, and app tests on iOS 27.2 and 26.5. The open phone was only seen as a window of that size. Not verified: a real device, iOS 17, and VoiceOver by ear.

## The result hides what it covers (December 2026)

- **Landed:** on a phone held upright, the row of moves, the status and the buttons hide while the sheet with the result lies over a part of them. On the large iPhone, half of the row looked out above the sheet, which the screenshots had shown. They come back while the sheet is pulled down, and when it goes. The third screenshot of both iPhones is new. `make_pictures` waits longer before each one, because on a busy Mac the bar at the bottom could still be there.
- **Decisions:** the rule compares the sheet's upper edge with what is behind it, and names no device. The five larger positions where a later hint can go wrong stay in the app.
- **Follow-ups:** none.
- **Review:** no mistake in the code. With the largest text the status looked out below the sheet, so the rule holds for the status and the buttons too.
- **Verified:** every way the sheet goes, on four sizes of iPhone and on iOS 18.6, 26.5 and 27.2, with large text, and the redraws while it is pulled. App tests on iOS 27.2 and 26.5. No test holds the wiring between sheet and row: look at it by hand after a change there. Not verified: VoiceOver by ear, and a real iPhone.

## Better hints (December 2026)

- **Landed:** Hint and Solve search until the score fits the goal, for up to 8 seconds, and no longer depend on the opponent's strength. In 583 larger positions, no first hint gives the goal away any more. Before, 17 to 111 did, depending on the strength. Mate puzzles look for a mate in time, also when the tablebase only knows that the position is won. Twelve positions have a stored first move, and the engine forgets a position when another one starts. The two positions that were hidden because of a bad hint are back, so the app has 3,458.
- **Decisions:** the opponent keeps its limits. When a search has ended without a score that fits, the next ones get only 2 seconds, so solving a lost position does not take minutes.
- **Follow-ups:** in five larger positions a later hint can still give the goal away, even with a connection. [The list](../content/README.md#how-good-the-hints-are) has them. Time some hints on an old iPhone.
- **Review:** the numbers held in a sample of its own, of 176 hints. Two mistakes were fixed: with a connection, 1 in 11 of the puzzles with six or seven pieces still got a hint that mates too late, and an opponent that was being mated sometimes played another move than before.
- **Verified:** the first hints of all 583 larger positions with the final engine, 660 mate puzzles with the tablebase's answers, and 3,800 of the opponent's searches against the old code. Shared tests on the JVM and the iOS simulator, engine tests, app tests on iOS 27.2 and 26.5, and the content checks. Not verified: how long a hint takes on a real iPhone.

## Screenshots for the App Store (December 2026)

- **Landed:** `make_pictures` makes all 18 screenshots from the running app with one command: six each for the medium and the large iPhone and for the iPad, dark. They are in the repository, and `store_pictures` can upload them. Debug builds got launch arguments that play moves, ask for a hint and queue premoves, and such a run keeps nothing in the player's progress.
- **Decisions:** the positions come from our lessons and mate puzzles, so nothing in a screenshot is made up. The files are not the same to the last bit after each run, because the system's glass is not, so only pictures that have really changed are committed.
- **Follow-ups:** on the large iPhone the result covers only half of the row of moves, in the app as well as in its third picture. The iPhone Duo needs a set of its own from April 2027, once its layout is built.
- **Review:** nothing reaches a released app. Fixed: this lane did not look for foreign variables as the others do, and a crash at the wrong moment would have put the Home Screen into a picture.
- **Verified:** three full runs, each picture against the approved design, and the hint and the mate with the live tablebase. The files were read with fastlane's own loader. App tests on iOS 27.2 and 26.5. Not verified: the upload itself.

## Sending a build to testers from outside (December 2026)

- **Landed:** the lane `testers` sends the uploaded build of our version to Apple's review, with what to test and a note for the reviewer, and gives it to the group with the public link. Apple reviews every new version, so this follows each `beta`.
- **Decisions:** the contact for the review is not in the repository. It stays as it was typed into App Store Connect.
- **Follow-ups:** none.
- **Verified:** with 0.0.2, which waits for Apple's review since 28 December 2026. A small change, so without a review of its own.

## A page for testing the beta (December 2026)

- **Landed:** `/iosbeta` on the website leads through joining the beta in TestFlight in three steps, and says how to send feedback. A button on Home leads there. Printed buttons are dark on white now.
- **Decisions:** one column like Support, and no email address on the site: feedback goes through TestFlight. The site's test fails while the page has no real invitation.
- **Follow-ups:** the page is online before Apple has approved a build for testers from outside, by the owner's decision. Until then the invitation says that it takes no new testers. What happens to the page once the app is in the App Store.
- **Review:** the page was right. Fixed: screen readers did not get the numbers of the steps, App Store is a service mark and not a trademark, and the test took a link that was only in a comment.
- **Verified:** in Chrome with Cloudflare's local server, all pages at 18 widths from 320 to 1920 px, dark and light, with the keyboard, large text, reduced motion and without JavaScript, and in Safari in an iPhone simulator. Not verified: a real screen reader, and the steps in TestFlight.

## Built with Xcode 27 (December 2026)

- **Landed:** releases are built with Xcode 27.3 and the iOS 27 SDK, which Apple requires from April 2027. Kotlin 2.5.0, SKIE 0.10.17 and Metro 1.6.1 came with it. The lanes find Xcode 27 by themselves. The version is 0.0.2.
- **What looks different:** nothing on iPhones and iPads of today. On iOS 27.0 what scrolls under the bar now fades out softly as well. On a closed iPhone Duo the app fills the display, and iOS puts the buttons of the bar at the side. A long press on the privacy policy and the licences selects a word instead of the whole paragraph.
- **Decisions:** CI stays on Xcode 26.6, because test jobs often hang on GitHub's first image with 27. [CI](architecture/ci.md) says when to move. `dry_run` before each upload compiles against the new SDK until then.
- **Follow-ups:** the iPhone Duo needs a layout of its own for a lesson on its side, and for the names on Home when it is open. The fold itself was not seen. Screenshots of it are required from April 2027.
- **Review:** nothing wrong in the app. CI was to move to the faulty image, and the lanes could have picked a beta or an older 27. Both are fixed, and practice on the Duo keeps away from the edge.
- **Verified:** every screen before and after on iOS 27.2, 26.5 and 18.6, dark and light: the same to the pixel, so the glass is as readable as measured before. App tests built with both versions of Xcode, shared tests, and an unsigned release build. Not verified: a real iPhone, and uploading a build made with Xcode 27.

## Larger positions and en passant (December 2026)

- **Landed:** the positions with more than seven pieces are corrected too, by a deep Stockfish search. 71 more are hidden, 6 more ask for the win that is there, and 2 have the en passant square that they need. The app has 3,456 positions. Where a position starts with en passant, the board marks the pawn's last move, and the line below it says "Black has just played b7-b5". This also reaches 15 mate puzzles.
- **Decisions:** what Stockfish says is a judgement and not a proof, and the file and its check say so. A search like this was tried on 204 known wins first and never took one for a draw. 15 positions stay as they are, because the search could not settle them. Two that can be won are hidden, because the app's own hint can give the win away.
- **Follow-ups:** check the hints of all larger positions with the app's own engine, and let Hint and Solve search deeper where they need it.
- **Review:** the list was right, and all 12 positions of a sample would be hidden or changed again. Fixed: the hint that gives a win away, five more unsettled positions that the documents did not name, and a check that took a shallow search for a deep one.
- **Verified:** shared tests on the JVM and the iOS simulator, app tests on iOS 27.2 and 26.5, the content checks with the engine's lines played through, and hints in every changed position with the real engine. Not verified: VoiceOver by ear, and a real iPhone.

## Privacy of beta testers (December 2026)

- **Landed:** the privacy policy, in the app and on the website, says what TestFlight shares with the developer, how long it is kept, that it is passed on to nobody, and how to have it deleted. The opening no longer says that nothing is ever collected. Version 0.0.2 has to have this before testers from outside join.
- **Decisions:** the contact is the address that TestFlight shows, so none is in the repository. [The release plan](plans/release.md) says how the promises are kept.
- **Follow-ups:** the page for joining the beta waits for TestFlight's invitation link.
- **Review:** the first version did not say how long data is kept, who else gets it, or how to have it deleted, which Apple asks for. It also left out the identifier of the device, and the name and address of testers invited by email.
- **Verified:** every statement against Apple's pages. The test that compares app and website, app tests on iOS 27.2, and the page in the app. Not verified: TestFlight itself.

## Shorter release tags (December 2026)

- **Landed:** the tag of an upload is only its version, such as `0.0.1`. Every upload is a release with a version of its own, so the next one is 0.0.2. `beta` refuses a version that has a tag.
- **Deviations, follow-ups:** none.
- **Verified:** the tests of the release checks. A small change, so without a review of its own.

## Corrected positions (December 2026)

- **Landed:** 44 positions of the catalogue are hidden, because best play does not reach their goal, and 3 that asked for a draw now ask for the win that is there. The app has 3,527 positions. Every list, count and random pick sees only these. Upstream's file stays as it is: the corrections are a file of our own, and a script in CI proves it with stored answers of the tablebase.
- **Decisions:** all 2,904 positions with up to seven pieces were compared with the tablebase. The three with a new goal lose their composer, whose studies were draws, so 2,081 positions have one now.
- **Follow-ups:** the 667 positions with more than seven pieces are too large for the tablebase and are being checked with Stockfish. Before a goal changes again after a release, a result has to be stored with its goal: a draw saved earlier would count as a win.
- **Review:** one mistake in the list, fixed: a lost position was to be saved by a missing en passant square, but the pawn's double step before it is impossible there. It is hidden now. The three composers were still named, and CI did not notice a wrong entry.
- **Verified:** every entry with the live tablebase. Shared tests on the JVM and the iOS simulator, app tests on iOS 27.2 and 26.5, and both content checks. Not verified: a result that comes from another device for a hidden position.

## Release setup (December 2026)

- **Landed:** fastlane lanes that check, build, sign and upload the app to TestFlight, and that fill its page in the App Store. The texts for that page, the answers about its content and a licence text. A CI job on Linux for the checks. [Release](architecture/release.md) describes it, and [ADR 0005](adrs/0005-releases-with-fastlane-from-the-owners-mac.md) has the reasons.
- **Decisions in flight:** contact details, the copyright line, the trader status and US English. See the open questions in [the plan](plans/release.md).
- **Deviations:** none.
- **Follow-ups:** the owner's setup in App Store Connect, then the first upload. The script for the screenshots, once the lessons have their drawings and premoves can be shown with a launch argument. The lane that submits to App Review.
- **Review:** no way was found to upload to another team. Fixed: a variable could override our build settings, and only some lanes looked for such variables. When the tag failed after an upload, nothing said that the upload had happened. A change during the build could be uploaded under a tag that does not have it. Git did not ignore the files with the contact for App Review.
- **Verified:** unsigned release builds as 0.0.1 and as 1.0.0. The lanes without a network and with stand-ins for Apple: another team's key, another team, no app record, a version that is already out, a wrong build number and a wrong signature all stop them. The tag with a folder in the place of GitHub: when it exists, when nothing can be pushed, and when the upload or the push fails. The CI filter on made-up changes. Not verified: signing, uploading, what App Store Connect says to the texts, and the workflow on GitHub.

## Drawings in lessons (December 2026)

- **Landed:** while the player steps through the main line of a lesson, the board shows what the text talks about: dashed areas, brackets on single squares and thin arrows, in one colour for each theme. 137 steps in 23 lessons have them. In "The square of the pawn" an arrow leads the king into the square whenever it can step in. VoiceOver reads the drawings as part of the board. They never appear in practice.
- **Decisions:** the drawings are data in `lessons.json`, step by step, and [the plan](plans/lessons.md) says what each kind stands for. Three lessons need none.
- **Follow-ups:** the App Store screenshot of a lesson, from the finished app.
- **Review:** every drawing was true at its step. Fixed: no test noticed when the drawings were missing from the board. The content check accepted some arrows that led to a wrong square, and now wants the end of every arrow named in the words of its step. One step of the Vancura lesson got the arrow that an earlier, matching step has.
- **Verified:** the content check, shared tests on the JVM and the iOS simulator, and app tests on iOS 27.2, before the last fixes also on 26.5 and 18.6. Every step against pictures of the app, forwards, backwards and in fast steps, on the SE and the 17 Pro. Not verified: VoiceOver by ear, a real iPhone, and turning a real iPad.

## Fade between light and dark on the website (December 2026)

- **Landed:** a press on the switch fades the whole page in a quarter of a second, with the screenshots and the browser's bars. With reduced motion it changes at once, as before. The sections have 30 % more space between them. The answer about draws on Support no longer mentions a draw offer, which the app does not have.
- **Decisions:** the values of the theme fade on the page itself. A view transition was tried first, and in Safari on iPhone it left out the page behind the bars.
- **Deviations:** none.
- **Follow-ups:** after a press to dark, a screenshot has a thin, slightly brighter line at its rounded corners. It is hard to see, so it stays.
- **Review:** one bug, fixed: a screenshot that failed to load during a press stayed broken until a reload. Going back to a page that was left in the middle of a fade no longer fades it.
- **Verified:** in Chrome with Cloudflare's local server, in WebKit, and in Safari in iPhone simulators: both directions, quick presses, slow and failing pictures, going back, reduced motion and the keyboard. At rest every page looks as before, apart from the space. Not verified: Firefox, Safari on a Mac, and a real iPhone.

## Composers (December 2026)

- **Landed:** a line under the goal says who composed a position and when, such as "E. Pogosyants, 1976", for 2,084 of the 3,571 positions. The Credits have a page about where the endgame positions come from, and the About page links to the original app.
- **Decisions:** the names come from M. Croitor's collection, and a script makes the file. A missing name is better than a wrong one, so theory, textbook examples, doubtful names and studies with another goal stay empty. [The content README](../content/README.md#composers) has the rules. On an upright phone the line never wraps, so that the board does not move from one position to the next. The year goes first when it does not fit, then the initials.
- **Follow-ups:** the collection has no licence text, and its author has been [asked](https://github.com/mcroitor/endgame.md/issues/23). Some positions of the catalogue cannot be solved, or have the wrong goal. The tablebase found them, and they still need a list of corrections.
- **Review:** 752 names compared with a second public source. Fixed: theory was credited to whoever published it, nine names or years were wrong, and the credits claimed more about the origin of the positions than is known. The file with the collection's database could have been committed by accident, and Git now ignores it.
- **Verified:** shared tests on the JVM and the iOS simulator, and app tests on iOS 27.2, 26.5 and 18.6. Screenshots on the SE and the 17 Pro, dark and light, with larger text, on the 17 Pro on its side, and on an iPad held upright. On the SE, 14 positions have a cut name, and 43 once they are solved. Not verified: an iPad on its side, and a real iPhone.

## Lessons (December 2026)

- **Landed:** 26 lessons on classic endgames with 103 positions, from the square of the pawn to the mate with bishop and knight. Each has a main line to step through, an explanation, the typical mistake, and positions to practise with a hint in words. Progress is kept and synced with the other results. On a phone held upright the result is now the system's sheet, and the board no longer moves. The version is 0.0.1.
- **Decisions:** [the plan](plans/lessons.md) has them. Content and checker are in `mobile/content`: a script compares every goal, every main line, every hint and most sentences with the tablebase.
- **Deviations:** the easy-win question is now read out by VoiceOver, and "A new best" no longer appears for the first win in a position.
- **Follow-ups:** turning the phone while reading a lesson goes back to the top of the page. The sounds, haptics and VoiceOver on a real iPhone.
- **Review (in three parts):** the shared code had no findings. In the texts, six passages were wrong or misleading, and reading every hint against the tablebase found 20 more hints that could lead to a wrong move. All are rewritten, and the checker now covers hints. In the app, fixed: in nearly square iPad windows the board hid the move strip, a double tap on Hint or "Next lesson" skipped a step, a win with help in a finished lesson did not say so, and Restart tapped just as a game ended could swallow the result.
- **Verified:** shared tests on the JVM and the iOS simulator, and app tests on iOS 27.2. An earlier version also passed them on 26.5 and 18.6. Every lesson position and main line against the live tablebase. The whole path through a lesson with real touches in the simulator, on phones from the SE to the 17 Pro and on iPads. Not verified: VoiceOver by ear, iOS 17, and real iPad windows.

## Website (December 2026)

- **Landed:** the public website (`mobile/website`): what the app does, the privacy policy, support and a 404 page, in plain HTML and CSS for Cloudflare Workers. A test for it, and a CI job that runs the test. [ADR 0004](adrs/0004-website-on-cloudflare-workers.md) has the reasons for the hosting, and [Website](architecture/website.md) the settings for Cloudflare.
- **Decisions in flight:** the app's name still has to be free in App Store Connect. Upstream has [agreed](https://github.com/supertorpe/chessendgametraining/issues/102) to the app, and asked for a link to their project, which is in the footer of every page. If the name changes, change it in all four pages and in `link-preview.png`.
- **Deviations:** the core tests on Linux now depend on what changed as well. They used to run every time. Without that, a change to the website alone would start them.
- **Follow-ups:** connect the repository in the Cloudflare dashboard, then check the real address. Replace "Coming soon to the App Store" when the app is out. An email address for support, once there is one.
- **Review:** no broken page, no security hole and no false sentence about the app. Fixed: the privacy page did not say that a browser may report a failed page load to Cloudflare. Every deployed version, with its privacy policy, would have stayed readable at an address of its own. With dark chosen, pages printed pale grey on white. Links in the footer lay on top of each other. Larger default text in the browser had no effect. Support named only one of the three things that need a connection. The test missed three things: dark colours that differ, a missing rule in the Content-Security-Policy, and a policy block that comes from a constant.
- **Verified:** every page against its mockup at ten widths from 320 to 1920 px, dark and light: no pixel differs, apart from the new sentence on the privacy page, and with the same question open on Support. In Chrome, with Cloudflare's own local server: no request to another host, no errors, no sideways scrolling, the keyboard, the switch, a remembered choice, reduced motion, 200 % zoom, default text up to twice the usual size, printing, without JavaScript, and the names and headings that a screen reader gets. In WebKit, a shorter look at every page and the switch. Every check of the test, by breaking a copy of the site in 41 ways. The CI filters on made-up changes. Not verified: anything on Cloudflare itself, a real phone, a real screen reader, and the workflow on GitHub.

## Glass on iOS 27 (December 2026)

- **Landed:** on iOS 27 the move strip and the tool buttons take only a quarter of their tint, because the system's glass is lighter there. Secondary text was at 3.5 to 4.3 to 1 in dark mode and is now at 4.7 or more. In light mode the glass has its thin edge back, which white tint had covered. From iOS 27.2 what scrolls under the navigation bar fades out softly on every screen, where iOS 27 draws a hard line by itself. iOS 26 looks exactly as before.
- **Decisions:** less tint and not a brighter ink, because that brings the look of iOS 26 back and helps light mode too. The result sheet stays as it was, at 7.6 to 1 or more. The fade is asked for once, on the navigation stack, so new screens have it too.
- **Follow-ups:** measure again once the app is built with the iOS 27 SDK, which may change the glass. With very large text on an iPhone in landscape, the result hangs out of its sheet, above and below. That was so before, on iOS 26 too, and is fixed with the lessons.
- **Review:** one must-fix finding, fixed: on iOS 27.0 the request for a soft edge left the bar without a background, so content ran sharp behind the title. The hard line now stays there.
- **Verified:** contrast measured on screenshots of iOS 27.2 and 26.5, on iPhone and iPad, in every theme, dark and light, with premoves, tried moves and the result, also with very large text over the board. The strip, buttons and result on iOS 27.0. The fade on every screen, at rest and scrolled, dark and light, on iPhones with iOS 27.2 and 26.5, and Home and a category on iPads in portrait. 107 app tests on iOS 27.2, 26.5 and 18.6. Not verified: a real iPhone.

## Tips removed (December 2026)

- **Landed:** the tips, their StoreKit products and their part of the privacy policy are gone, before anything was released or created in App Store Connect. The app sells nothing.
- **Follow-ups:** none. If tips come back, start from this change in the history.
- **Review:** nothing that had to be fixed. The privacy policy now also mentions the combined usage statistics that Apple shares when a player opts in.
- **Verified:** app tests on iOS 27.2, 26.5 and 18.6, and an unsigned release build.

## Premoves (December 2026)

- **Landed:** the player can queue moves while the opponent thinks, by tapping, dragging or VoiceOver. The queue, its rules and its timing are in the shared store. A switch in Settings, on by default.
- **Decisions:** the question about an easy win comes when it would by hand, and the other premoves wait behind it. No premove is played while the app is in the background, and the reply shows for its whole time when the player comes back. A failed search clears them.
- **Deviations:** the system navigation bar, and ordinary dots on dark squares, because the green and purple ones hardly showed there.
- **Also changed:** Solve and the step arrows work while the opponent thinks, and interrupt them. A solver that has only made the opponent's reply no longer counts as help.
- **Follow-ups:** feel the haptics and use VoiceOver on a real iPhone.
- **Review:** the shared core had no findings in 55,000 random games with 136,000 premoves. Two must-fix findings in the app, both fixed: a new premove could be out of view in the strip, and a premove was never played when the easy-win question came while a finger rested on Clear. Also fixed: that button was cut off in narrow windows, the contrast of the dots, a dragged piece that blinked when the reply arrived, a refused premove that hid "The win has slipped away", the time to see a reply after coming back, and a wrong sentence in the docs. On iOS 27 the strip stopped a point or two before its end, which is fixed as well.
- **Verified:** 159 core tests on the JVM and 164 on the iOS simulator, and 112 app tests, on iPhones with iOS 27.2, 26.5 and 18.6 and an iPad with 26.5. An unsigned release build. In the simulator, with real touches: queueing, dragging and choosing a promotion while the reply arrives, holding and clearing, castling, and leaving the app. Also large text, Reduce Motion, landscape and what VoiceOver reads. Not verified by us: haptics and VoiceOver on a real iPhone.

## CI that copes with too few Macs (December 2026)

- **Landed:** one macOS job instead of three, and a workflow that starts a run again when GitHub had no Mac for it. [CI](architecture/ci.md) has the reason, and what to undo when the shortage is over.
- **Decisions in flight:** none.
- **Deviations:** the checks on macOS run one after the other, so a run that gets a Mac takes longer than before.
- **Follow-ups:** watch the first automatic rerun after the merge. GitHub runs that workflow from `develop` only, so it could not be tried before.
- **Review:** the design is sound, and a stranger cannot misuse the workflow that starts runs again. Fixed: it asks for every permission it uses, and it fails on an API error instead of reporting a wrong reason. Each check has a time limit, so one that hangs does not cost the others. Starting an old run again no longer cancels a newer one.
- **First run on GitHub:** the engine and core checks passed. Nine app tests failed, because all tests ran at once on a slow machine and waited only five seconds for a reply. They now run one after the other and wait up to a minute.
- **Verified:** the rerun logic on ten real attempts of two runs, and on made-up ones: a real failure, a cancelled job, a newer commit, a closed pull request and the last attempt. The rerun itself was left out. The commands of the macOS job on a Mac, with Xcode 26.6 instead of 26.4.

## iOS app (December 2026)

- **Landed:** the SwiftUI app (`mobile/iosApp`) with Home, categories, practice, settings, tips and credits, on iPhone and iPad from iOS 17. Four themes, Liquid Glass on iOS 26, and a CI job that builds and tests it.
- **Decisions in flight:** the origin of the endgame positions, and upstream's permission for the App Store. See the open questions in [the plan](plans/ios-app.md).
- **Deviations:** Hint, Solve and the step arrows are disabled while the opponent thinks. Premoves will let some of them interrupt.
- **Follow-ups:** premoves, the App Store ID for "Rate the app", and the checks on a real iPhone that the plan lists.
- **Review:** four must-fix findings, all fixed: a touch that slid off a square still played a move, the tablebase request sent the player's languages, the Apache Harmony notice was missing, and so were these documents. Eleven smaller findings were fixed too, among them a tip that Apple could not confirm, "Save Image", the screen that never locked, and several windows on iPad. Along the way, the warning before a reset with sync off was corrected: the results in iCloud come back.
- **Verified:** app tests on iOS 26.5 and 18.6, core tests on the JVM and the iOS simulator, and an unsigned release build. A short game with real touches in the simulator. The headers that iOS sends, with a local server. On a real iPhone: dragging, swiping back, and that Settings sees iCloud. Not verified: sync between two devices, tips through the App Store, and VoiceOver on a device.

## Shared core, engine and CI (December 2026)

- **Landed:** the shared Kotlin core (`mobile/sharedLogic`), Stockfish 19 as an in-app engine (`mobile/engine`), agent guidance, the iOS app plan, ADRs 0001 to 0003, architecture docs, and CI.
- **Decisions in flight:** the source and licence of the 3,571 endgame positions, and upstream's permission for the App Store. See the open questions in [the plan](plans/ios-app.md).
- **Deviations:** our own chess rules instead of the ChessKit package, whose en passant handling does not reset its state.
- **Follow-ups:** the iOS app itself, and the CI job that builds and tests it.
- **Review:** three must-fix findings, all fixed: a failed read at launch could wipe progress and settings, Stop did not end an automatic solve, and emptying the README had removed credits, now in `CREDITS.md`. Sync after a reset was also reworked (ADR 0003), and eight smaller findings were fixed. The chess rules matched python-chess on 85,779 positions.
- **Verified:** core tests on the JVM and the iOS simulator, including published move counts and every bundled position. Engine tests on macOS and the iOS 18.6 simulator. Not verified: real iCloud sync, and anything on a physical iPhone.
