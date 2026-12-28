# Animations

State changes animate softly, and nothing jumps. Motion shows what changed. It never makes the player wait.

## Tokens

Every curve and duration is in `Motion` (`mobile/iosApp/iosApp/DesignSystem/Tokens/Motion.swift`). Add one there before using a new curve.

| Token | For |
| --- | --- |
| `move` | A piece going to its square, also when the board turns around, and the outline of a lesson going to the next area |
| `capture` | A taken piece disappearing as the other one arrives |
| `change` | Text, colours and marks that follow the state. The default |
| `press` | The answer to a finger: pressed buttons, a lifted piece |
| `progress` | Bars and rings filling up, and a full ring becoming a check |
| `expand` | A row opening to show its positions or its lessons |
| `sheet` | The result rising in its panel. On a phone the system moves its own sheet |
| `theme` | One theme fading into another |

`resultDelay` lets the player see the last move before the result comes up. `messageTime` is how long a confirmation stays. `buttonRest` is how long a button that has just got another meaning ignores taps.

`move` is shorter than the 450 ms that the shared store leaves between moves, so each move lands before the next one starts. A premove answers 560 ms after the reply, so the reply lands and stays for as long again.

## Patterns

- **Animate a value, not an action.** Views use `.animation(token, value:)` on the part of the state they draw. The same change then looks the same whether the player, the opponent or iCloud caused it.
- **`withAnimation` is for touches.** The board uses it when a piece is let go, and a row when it opens to show what is in it.
- **Text fades in place** with `.contentTransition(.opacity)`. The space for it does not change, so the board stays where it is. A lesson's note has room for the longest one.
- **Symbols replace each other** when a button changes meaning, such as Solve and Stop.
- **Things that come and go** have a transition, on a container that is always there.
- **The marks of a lesson** fade with `change`, the same in both directions. Two things move with `move` instead, together with the piece: an outline glides to the area of the next step, and an arrow that stays only moves its tip to make room for a piece. A new outline fades in where it belongs, and an old one fades out where it was.
- **A new theme** fades the whole window with Core Animation, because SwiftUI's animations stop at the edges of a navigation stack.
- **The result leaves the board alone.** On a phone the system's sheet rises below it. Only a small screen, a long text or large text makes the sheet cover the lowest ranks of the board. The row of moves, the status and the tools fade out with `change` when the sheet comes over them, and back in when it leaves them.
- **Navigation** uses the system's own transitions. The next lesson takes the place of the shown one on the same level, where the system has none, so it fades in with `change`.

## Which piece is which

A piece slides only if SwiftUI knows that it is the same one. A `Board` has no such identity, so `PieceSprites` keeps it, in practice and for the main line of a lesson. Each `PieceSprite` has an `id` that stays from move to move. For a new position of the same game, in either direction and any number of moves away, it matches pieces in this order:

1. A piece on the same square is the same piece.
2. Otherwise it went to the nearest square where one like it appeared.
3. A pawn that became another piece near the last rank, or the reverse, is a promotion. It keeps its identity and changes its picture.
4. What is left was taken, or came back.

Opening another position gives every piece a new identity, so the old ones fade out and the new ones fade in. The piece that moved last is drawn above the others.

A dragged piece follows the finger without animation, larger and above it. When it is let go it takes the `move` curve from there, to its new square or back.

A piece with a premove stays where it is, because it has not moved yet. Its planned squares and faded copies fade in and out with `change`, and a dragged copy follows the finger. If the reply comes during the drag, the piece itself replaces the copy at the finger at once. When the premove is played, the piece slides like any other and the copy on its new square fades.

In the move strip, a move's `id` comes from the shared move tree, so a move keeps its place when the line changes behind it. When something is added at its end, a scroll anchor keeps the end in view, because an animated scroll goes to where the end was before. Since iOS 27 the anchor misses the small last steps of an animation, so the strip also scrolls to its end at every step while it grows. Stepping through the line scrolls with `change`.

## Reduce Motion

Decorative motion stops, and motion that informs stays:

- Pieces fade out of one square and into the next instead of sliding.
- The result fades in without rising in its panel. The sheet on a phone moves as every sheet of the system does.
- Rows open at once.
- Bars and rings still fill up, because that shows progress.
- Fades stay too, with one exception: the marks of a lesson neither glide nor fade, but change at once.
