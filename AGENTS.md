# AGENTS.md

Guidance for agents working on **Chess Endgames Training**, a Kotlin Multiplatform app built in a fork of `supertorpe/chessendgametraining`.

This file covers project-wide engineering rules only. Product scope, roadmap details, feature behavior, and dataset decisions belong in `mobile/docs/plans/`.

## Project shape

The app uses shared Kotlin business logic, SwiftUI on iOS, Jetpack Compose on Android once an Android app is started, MVVM as the preferred architecture, platform ViewModels/adapters for UI-facing state, Metro for DI, SQLDelight for structured persistence, and DataStore for lightweight settings.

Expected top-level structure:

```txt
mobile/
  sharedLogic/
  engine/       Stockfish and its C interface
  iosApp/
  androidApp/   not started
  website/
  docs/
    adrs/
    architecture/
    plans/
code/           upstream's web app
```

Everything we build lives in `mobile/`. The web app's build deletes the `docs/` folder at the repository root, so never put documentation there.

Fork and licence rules:
- The repository is public and GPL-3.0. Never commit secrets, private links, or personal details.
- Leave upstream's `code/`, `docker/`, `tools/` and `twa/` alone unless asked, so upstream changes still merge.
- Check the licence of every font, sound, piece set and library before adding it. It must allow redistribution in a free GPL-3.0 app. Record it in the app's credits.
- Do not use upstream's exact app name ("Chess Endgame Training") or its icon, and never present the app as theirs.

Keep module structure simple. Do not introduce heavy feature-module architecture unless a plan explicitly justifies it.

## Plans, ADRs, and Architecture docs

Before meaningful work, check `mobile/docs/plans/`. If a relevant plan exists, follow it. If not, create a named high-level plan first. If direction changes, update the plan before implementation.

Plan files live in `mobile/docs/plans/`, for example:

```txt
mobile/docs/plans/project-setup.md
mobile/docs/plans/shared-architecture.md
mobile/docs/plans/android-ui.md
mobile/docs/plans/persistence.md
mobile/docs/plans/ios-ui.md
```

Plans should stay high-level: goal, current state, approach, stages, testing strategy, tradeoffs, open questions, and decisions made. Do not turn plans into detailed implementation scripts unless necessary.

Use ADRs in `mobile/docs/adrs/` for significant architectural decisions involving module structure, DI, persistence, navigation, shared/platform ownership, design system boundaries, testing strategy, cross-platform abstractions, or build tooling. ADRs should include Status, Context, Decision, Consequences, and Alternatives considered. Keep ADRs up to date; if a decision changes, update the ADR or create a new one that supersedes it.

Maintain current architecture documentation in `mobile/docs/architecture/`.

Architecture docs describe how the system works today. They are not plans and they are not ADRs.

Use:
- `mobile/docs/plans/` for intended work and implementation direction.
- `mobile/docs/adrs/` for significant architectural decisions and why they were made.
- `mobile/docs/architecture/` for the current architecture, boundaries, data flow, and ownership.
- `mobile/docs/architecture/project-assumptions.md` for the assumptions register: what the codebase currently takes for granted about product scope and inner workings. When work introduces or invalidates a scope/behavior assumption, update the register in the same change. Assumptions only — decisions and their rationale stay in ADRs.
- `mobile/docs/worklog.md` for the shipped-work history: one short entry per merged PR (what landed, in-flight decisions, deviations, follow-ups, what was verified). Read it to catch up on project history.

Create or update architecture docs when work changes module structure, shared vs platform ownership, MVVM/state flow, dependency injection, persistence, navigation, design system boundaries, cross-platform abstractions, or public APIs between layers.

Keep architecture docs concise and current. Do not document every implementation detail.

Prefer scope-based files, for example:

```txt
mobile/docs/architecture/overview.md
mobile/docs/architecture/shared-logic.md
mobile/docs/architecture/android.md
mobile/docs/architecture/ios.md
mobile/docs/architecture/persistence.md
mobile/docs/architecture/dependency-injection.md
mobile/docs/architecture/project-assumptions.md
```

Only create files that are useful. If a change affects an existing architecture doc, update it as part of the same work.

## KMP architecture

Use a simple KMP layout:

```txt
mobile/sharedLogic/
  src/commonMain/
  src/commonTest/
  src/androidMain/
  src/iosMain/

mobile/androidApp/
mobile/iosApp/
```

Shared code may contain domain models, use cases, repository interfaces, platform-safe repository implementations, stores/state holders, persistence logic, validation, business rules, and `expect/actual` abstractions.

Platform apps contain UI, platform ViewModels/adapters, navigation, platform presentation details, and platform dependency setup. Do not create new top-level architecture folders or modules without a plan.

Preferred shared layout inside `mobile/sharedLogic/src/commonMain/kotlin/...`:

```txt
domain/model/
domain/usecase/
data/repository/
data/local/
presentation/state/
presentation/store/
di/
persistence/
```

## MVVM and state

MVVM is the preferred overall architecture. ViewModels are the presentation boundary.

Preferred flow:

```txt
UI -> Platform ViewModel/Adapter -> Shared Store or Use Case -> Repository -> Persistence
```

Rules:
- Android UI talks to Android ViewModels, not repositories or persistence APIs.
- iOS UI talks to SwiftUI-facing ViewModels/adapters, not repositories or persistence APIs.
- Shared stores/state holders are allowed, but they do not replace platform ViewModels.
- Shared KMP code may provide stores, use cases, repositories, and domain logic.
- `UiState / UiAction / UiEvent` is the screen interaction pattern inside MVVM, not a replacement for MVVM.

Use `UiState` for renderable state, `UiAction` for user actions, and `UiEvent` for one-off events such as navigation, messages, and errors. Prefer structured actions over random public methods when they communicate intent better.

## Coroutines, streams, and errors

Use `Flow` / `StateFlow` for observable streams and state. Use `suspend` functions for one-shot operations. Do not expose mutable flows from ViewModels, stores, or repositories. Prefer immutable public state such as `StateFlow<UiState>`.

Do not hardcode dispatchers in business logic. Inject dispatchers through a shared abstraction when needed. Avoid platform-specific coroutine assumptions in `commonMain`.

Do not throw raw exceptions across presentation boundaries. Use explicit domain errors or `Result` for recoverable failures. ViewModels/stores map failures into `UiState` and/or `UiEvent`. UI renders user-friendly messages, not technical exception strings. Keep logging/monitoring separate from user-facing error messages.

## Dependency injection

Use **Metro** for dependency injection.

Rules:
- Keep domain and business logic mostly free of DI framework noise.
- Keep DI graph setup isolated from domain models and use cases where possible.
- Prefer constructor injection for implementation classes.
- Prefer provider/binding modules for platform-specific dependencies.
- Do not annotate domain entities.
- Do not make classes public only for DI.
- Do not expose implementation details just to satisfy DI.
- Platform-specific bindings live in the relevant platform source set.
- Android-only dependencies must not leak into `commonMain`.

Preferred graph entry points:

```txt
Android: createAndroidAppGraph(...)
iOS:     createIosAppGraph(...)
```

Large DI changes require a plan in `mobile/docs/plans/`.

## Persistence

Use SQLDelight for structured persisted data and DataStore for settings/lightweight key-value persistence.

Rules:
- Keep repository interfaces clean and platform-safe.
- Keep persistence dependencies behind repositories/use cases.
- Keep SQLDelight schema changes deliberate and documented.
- Do not expose database classes directly to UI.
- Do not put persistence decisions in UI code.
- Add or update tests for persistence-related business logic.

Positions are bundled JSON, read from upstream's `code/src/static/`. Do not copy or fork those files.

## KMP source sets

Keep source sets clean:
- `commonMain`: platform-safe shared Kotlin.
- `commonTest`: shared logic tests.
- `androidMain`: Android-specific implementations.
- `iosMain`: iOS-specific implementations.

Do not add Android-only dependencies to `commonMain`. Do not leak iOS-specific assumptions into common code. Use `expect/actual` only for truly platform-specific behavior. Avoid `Any?` platform escape hatches; prefer typed platform abstractions.

## Android

There is no Android app yet. When a plan starts one, its UI is built with Jetpack Compose and must use the app's design system.

Rules:
- Screens consume design system components and tokens.
- Feature/screen code should not use raw Material components, `MaterialTheme`, raw colors, typography, buttons, cards, or common UI primitives directly.
- Raw Material components are allowed inside design system components or their low-level implementation code.
- Basic Compose layout primitives may arrange design system components.
- If a needed component or token does not exist in the design system, add or extend it there first.
- Prefer stateless composables and state hoisting.
- Keep navigation and UI state separate.
- Keep public composables clean.
- Do not expose preview/sample data through public default arguments.
- Keep preview fixtures internal or private.

Accessibility: click targets should be at least 48dp where practical, selectable UI should use semantic roles, and icon/text pairs should avoid duplicate screen-reader labels.

## Android navigation

When Android navigation is introduced, keep navigation separate from screen content. Prefer type-safe routes. Do not use raw string routes unless a plan explicitly allows it.

Screens receive state and callbacks. Screens do not own app-level navigation logic directly. ViewModels may emit navigation events through `UiEvent`, but actual navigation should be performed by the navigation layer.

## iOS

iOS UI is built with SwiftUI.

Rules:
- SwiftUI uses platform ViewModels/adapters over shared stores/use cases.
- Shared KMP APIs are the source of truth for business logic.
- Keep SwiftUI presentation logic in iOS.
- Do not duplicate domain/business rules in Swift unless unavoidable.
- iOS design system direction is not finalized. Do not invent one without a plan.

## UX and animation

Animations and user experience are very important.

All state changes should animate softly — nothing jumps. Value-keyed animations using motion tokens are the default; add a token before adding a new curve. Decorative motion must respect Reduce Motion; informative motion (progress fills) stays on. Keep tokens, patterns, and identity rules in `mobile/docs/architecture/animations.md`.

For new or ambiguous state changes, ask what animation or transition experience is expected before implementing. If an existing animation pattern applies, follow it.

Animation decisions may be needed for loading/content transitions, card transitions, correct/incorrect feedback, empty states, navigation transitions, progress updates, error recovery, list insertions/removals, and mode changes.

Animations should clarify state, improve feedback, or make the experience feel smoother. Do not add distracting animations for novelty.

## Testing

Always add or update tests for changed logic. Shared business logic tests belong in `mobile/sharedLogic/src/commonTest/`.

Expectations:
- Add tests for use cases, state/store behavior, repository behavior when practical, bug fixes, and error-handling changes.
- After changing logic, run the most relevant tests when practical.
- Prefer targeted tests first, then broader verification for cross-cutting changes.
- If tests are not run, state why.
- If tests cannot be added, explain why in the plan or implementation notes.

## Commands

There is no Makefile yet. Prefer Gradle commands directly:

```bash
cd mobile
./gradlew build
./gradlew :sharedLogic:allTests
```

Before adding a Makefile, create or update a plan explaining the intended commands.

## Code quality and visibility

Prioritize DRY, separation of concerns, clear boundaries, readable names, small focused changes, testable logic, platform-safe common code, and minimal public API surface.

Avoid duplicating business rules across platforms, putting domain logic in UI, exposing repositories directly to UI, adding abstractions before needed, mixing unrelated refactors into feature work, large unplanned rewrites, and hidden behavior changes.

Keep visibility narrow by default. Classes, functions, and constructors should be `internal` unless they are deliberate public API. Do not widen visibility just for tests or DI.

## Agent workflow and git safety

When making changes:
1. Check `mobile/docs/plans/`.
2. Create or update a named plan when needed.
3. Keep changes scoped.
4. Split large work into testable stages.
5. Add or update tests for changed logic.
6. Prefer targeted test/build verification after implementation.
7. Explain important tradeoffs.
8. State what was and was not verified.
9. Update `mobile/docs/architecture/` when the current architecture, boundaries, data flow, ownership, or public contracts change.
10. Update ADRs in `mobile/docs/adrs/` after significant architectural decisions.
11. Update `mobile/docs/architecture/project-assumptions.md` when a change introduces or invalidates an assumption about product scope or inner workings.
12. When preparing a PR, append an entry to `mobile/docs/worklog.md` on the same branch so it merges with the work it describes.
13. Do not auto-commit.
14. Do not auto-push.

For big refactors, pause between stages and make each stage reviewable.

Never commit or push automatically. Do not rewrite history unless explicitly asked. Do not run destructive commands unless explicitly requested and clearly justified.
