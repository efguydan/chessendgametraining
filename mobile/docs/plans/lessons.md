# Lessons

## Goal

Teach the classic endgames, not only test them. A lesson explains one idea, shows it on the board, and lets the player practise it. Lessons are part of version 1 of the [iOS app](ios-app.md).

There are 26 lessons with 103 positions, in four groups: pawn endings, rook endings, queen endings, and bishops and knights.

## Current state

- The text and the positions are finished and checked against the Lichess tablebase.
- The screens are designed and approved.
- The shared code is done (stage 1). The screens come next (stage 2).

## Approach

- **Home** has a card with how many lessons are finished. It opens the list of lessons, by group.
- **A lesson** has a board that steps through a main line with short notes, then the explanation, the typical mistake and its positions.
- **Practice** is the existing practice screen. In a lesson it also shows a sentence that points to the idea, and the result leads to the next position or the next lesson.
- The content is one JSON file, `mobile/content/lessons.json`. The app passes its text to the shared code, like upstream's position files.

## Stages

1. Content file with its checker, and the shared code: catalogue, progress, what comes next.
2. SwiftUI: Home card, list, lesson, practice inside a lesson, results.
3. VoiceOver, iPad and a walkthrough on a real iPhone.

## Testing

- Content: `check.py` compares every goal, every main line and the claims in the text with the tablebase, offline. It is run by hand after a change. See [its README](../../content/README.md).
- Shared logic: the bundled file loads, main lines are legal, progress counts, every branch of what comes next, and files with mistakes are refused.
- App: view models and wording, as for the other screens.

## Tradeoffs

- The text is only in English, like the app.
- The main lines are written in the file and not worked out by the app, so they can show the instructive defence instead of the longest one.
- CI does not run the content check. It needs Python, and the content changes rarely.

## Decisions

- **Progress stays keyed by FEN,** next to the results of the main catalogue. iCloud sync, reset and the stored format do not change. A position that is in both places shares its result.
- **A lesson is finished when every position is solved.** There is nothing else to finish, and no lesson is locked.
- **What comes next** after a success is the next unsolved position of the lesson, then earlier ones. When none is left, it is the next unfinished lesson, around to the first ones, or none when all are finished.
- **Solved with help does not count,** as everywhere in the app. If that position is the only one left, the player can try it again.
- **Replaying a finished lesson** goes through its positions in order.
- **The hint sentence is no help.** It points to the idea without naming the move, so reading it leaves the result clean. The button that shows a move is help, as before.
- **Lessons are identified by a string id,** so they can be renamed and moved. Positions are identified by their lesson and their place in it.
- **The file is our own,** so the reader refuses anything it does not expect. For upstream's files it ignores unknown fields.
