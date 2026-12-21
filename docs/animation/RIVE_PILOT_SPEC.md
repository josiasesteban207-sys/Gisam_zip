# GISAM · Rive pilot

## Goal
Prototype one interactive companion in Rive and integrate it into the existing Flutter pet screen without replacing the current renderer or changing economy, authentication, database, or API behavior.

## First pilot
One existing GISAM pet, selected from the current pet catalog. Keep its current identity, proportions, and visual style. Do not redesign the whole pet collection in this pilot.

## Rive state machine
Create a state machine named `PetCompanion` with:
- Trigger: `tap` — brief touch reaction.
- Boolean: `isHappy` — positive expression.
- Boolean: `isCurious` — curious expression.
- Boolean: `isSleeping` — calm/rest state.
- Number: `energy` (0..1) — subtle visual variation only; never a punitive mechanic.

Suggested states: `Idle`, `Happy`, `Curious`, `Sleep`. Transitions should be short, soft, and return to Idle automatically where appropriate. No urgency loops, streak pressure, or negative reactions for inactivity.

## Visual direction
Use GISAM palette: forest #315C46, deep forest #244635, sage #8BA88E, cream #FFF8F2, surface #FFFCF8, soft pink #E9A9B7, accent #D9799D. Motion should feel calm, friendly, and low-stimulation. Respect reduced-motion settings.

## Flutter integration
- Keep the current `GisamPetSprite` implementation as a fallback.
- Add Rive as an isolated renderer/adapter; do not rewrite the pet catalog or economy.
- Load the .riv asset from Flutter assets and dispose controllers/listeners correctly.
- Handle missing/invalid Rive files gracefully by falling back to the existing sprite/vector renderer.
- Keep animation state local to the pet UI. Do not persist emotional/behavioral state to Supabase.
- Avoid adding a new dependency until the package/version is checked against the project's Flutter/Dart SDK.

## Acceptance criteria
1. The selected pet renders in its existing screen.
2. Tap, happy, curious, and sleep states can be triggered.
3. Existing pet selection, economy, and navigation continue working.
4. Reduced-motion mode uses a static or minimal-motion presentation.
5. No changes to authentication, database schema, API, or economy.
6. Flutter analyze and relevant tests pass.

## Handoff
- Design/visual: Ana.
- Rive artboard and state machine: Alex.
- Flutter adapter, fallback, lifecycle, and tests: Félix.
- Coordinator: project owner.

## Not in scope
Do not convert all pets at once. Do not replace Lottie globally. Do not make the pet's mood a reward, punishment, or obligation. Do not merge this branch into main without explicit approval.
