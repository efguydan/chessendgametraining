# Lessons

## Goal

Teach the classic endgames, not only test them. A lesson explains one idea, shows it on the board, and lets the player practise it. Lessons are part of version 1 of the [iOS app](ios-app.md).

There are 26 lessons with 103 positions, in four groups: pawn endings, rook endings, queen endings, and bishops and knights.

## Current state

- The text and the positions are finished. The goals and moves, and many statements in the text, are checked by computer.
- The shared code is done (stage 1), and so are the screens (stage 2).
- What is left is VoiceOver and a walkthrough on a real iPhone (stage 3).

## Approach

- **Home** has a card with how many lessons are finished. It opens the list of lessons, by group.
- **A lesson** has a board that steps through a main line with short notes, then the explanation, the typical mistake and its positions. Marks on the board show what a step is about.
- **Practice** is the existing practice screen. In a lesson it also shows a sentence that points to the idea, and the result leads to the next position or the next lesson.
- The content is one JSON file, `mobile/content/lessons.json`. The app passes its text to the shared code, like upstream's position files.

## Stages

1. Content file with its checker, and the shared code: catalogue, progress, what comes next.
2. SwiftUI: Home card, list, lesson, practice inside a lesson, results.
3. VoiceOver and a walkthrough on a real iPhone.

The marks on the board came after stage 2: in the content file, its checker, the shared code and the app. So did the note about AI, in the app and in CI.

## Testing

- Content: `check.py` compares goals, main lines, hints and many statements in the text with the tablebase, offline. It also compares the marks with the position: what an area or a square shows, whether a piece can go where an arrow leads, and the squares, lines and pieces in their words. CI runs it, so run it after a change. The rest of the text is read by hand, and so are the rest of those words and the choice of the arrows. See [its README](../../content/README.md).
- Shared logic: the bundled file loads, main lines are legal, progress counts, every branch of what comes next, and files with mistakes are refused.
- App: view models and wording, as for the other screens. The note about AI is in every lesson and in both arrangements, and the label of its link is high enough to touch. Where touches on the link really count is checked by hand. For the marks also their geometry from both sides of the board, their contrast in every theme, and a picture of the board with all three.

## Tradeoffs

- The text is only in English, like the app.
- The main lines are written in the file and not worked out by the app, so they can show the instructive defence instead of the longest one.
- The content check only covers what somebody has turned into a check. Most sentences explain, advise or tell history, and are only read by hand.

## Decisions

- **Each lesson says that its text was written with AI** and may be wrong: "Written with AI. The moves are checked by computer, but the explanations may be wrong." The note stands after the typical mistake, where the text ends, and "Report a mistake" below it opens the same page as "Report a problem" in About. The list of lessons and practice do not have it.
- **"By computer" and not "with a tablebase",** because the tablebase does not cover the two positions with eight pieces, where a search proves the win. CI runs the content check, so the sentence stays true.
- **Progress stays keyed by FEN,** next to the results of the main catalogue. iCloud sync, reset and the stored format do not change. A position that is in both places shares its result.
- **A lesson is finished when every position is solved.** There is nothing else to finish, and no lesson is locked.
- **What comes next** after a success is the next unsolved position of the lesson, then earlier ones. When none is left, it is the next unfinished lesson, around to the first ones, or none when all are finished.
- **Solved with help does not count,** as everywhere in the app. If that position is the only one left, the player can try it again.
- **Replaying a finished lesson** goes through its positions in order.
- **The hint sentence is no help.** It points to the idea without naming the move, so reading it leaves the result clean. The button that shows a move is help, as before.
- **The sentence comes first in every attempt,** but only until the first move. After that, Hint shows a move at once, because the sentence is about the starting position. Going back to the start changes nothing about that, only Restart does.
- **A draw is played to its end,** as in the main catalogue, and some of the 45 draws can take 50 moves or more.
- **Practice stays in the lesson.** Next and Previous in its menu go through the lesson's positions, and there is no random position.
- **"Next lesson" replaces the lesson,** so going back leads to the list. When all lessons are finished, the last result says so and leads to the list.
- **Marks explain a step, they do not decorate it.** There are three: a dashed outline around an area, brackets in the corners of a square, and a thin arrow that may bend. A step has at most two kinds, and three lessons have none, because nothing there needs one.
- **Marks belong to the board at the top of a lesson.** Practice never shows any, because there the player has to find the idea alone. Neither do the small boards in the list and the result, which have no room for them.
- **Every mark is true.** An outline is what the rook really holds, and in "The square of the pawn" the arrow shows exactly when the king can step in. The checker works areas and squares out again from the position. For an arrow it checks that a piece can go there and that the text names where it ends. That it is the one worth showing was decided by hand.
- **Marks have one colour in each theme,** the same in dark and light. It is none of the colours for the last move, a check, a hint or a premove.
- **Lessons are identified by a string id,** so they can be renamed and moved. Positions are identified by their lesson and their place in it.
- **The file is our own,** so the reader refuses anything it does not expect. For upstream's files it ignores unknown fields.
