# GISAM · Sakura Rive pilot handoff

## Target
The active companion shown in the pet catalog: Sakura, the purple snake-like pet with a small flower detail. Preserve the supplied character artwork. Do not replace it with a newly invented character or redraw its silhouette without comparing against the official WebP references.

## Source artwork
Use the official reference sheets already staged in:
- `mobile/assets/themes/pets/official/reference/mascotas_animaciones_a.webp`
- `mobile/assets/themes/pets/official/reference/mascotas_animaciones_b.webp`
- `mobile/assets/themes/pets/official/reference/mascotas_expresiones.webp`
- `mobile/assets/themes/pets/official/reference/mascotas_retrato.webp`
- `mobile/assets/themes/pets/official/reference/mascotas_vestuario.webp`
- `mobile/assets/themes/pets/official/reference/mascotas_iconos.webp`

These are reference sheets, not ready-to-play Rive files or guaranteed frame atlases. Inspect the full-resolution artwork and identify Sakura's exact region before cutting, tracing, or rigging. Do not guess frame boundaries or erase guide colors automatically.

## First Rive artboard
- Artboard name: `SakuraCompanion`
- State machine: `SakuraCompanionSM`
- Inputs:
  - Trigger `tap`
  - Boolean `isHappy`
  - Boolean `isCurious`
  - Boolean `isSleeping`
  - Number `energy` in range 0..1, used only for subtle visual variation
- States: `Idle`, `Happy`, `Curious`, `Sleep`
- Return to `Idle` automatically after brief reactions.
- Keep motion calm and low-stimulation. No guilt, urgency, hunger, decay, or punishment animations.

## Character treatment
- Preserve Sakura's original purple body, face, proportions, and flower accent as shown in the supplied references.
- Keep the face readable at the small size used by the pet card and home companion.
- If the original artwork is layered, retain clean separations for body, head/face, flower, and any independently moving details.
- Avoid excessive squash/stretch or fast looping. Use gentle body sway, blink, and small expression changes only where supported by the original design.

## Flutter integration checklist
- Keep the existing pet catalog and active-pet selection as the source of truth.
- Add Sakura's Rive renderer behind a small adapter; retain `GisamPetSprite` as fallback.
- Do not modify economy prices, ownership, authentication, Supabase schema, or API behavior.
- Respect reduced-motion settings with a static or minimal-motion fallback.
- Dispose Rive file/controller resources correctly.
- Verify package compatibility with the project's Flutter/Dart SDK before adding or upgrading dependencies.

## Acceptance
1. Sakura looks recognizably identical to the supplied official art.
2. Tap, happy, curious, and sleep states work.
3. Sakura remains the active pet selected by the existing app logic.
4. Missing Rive asset or runtime error falls back to the current pet renderer.
5. No changes to economy, persistence, auth, or backend.
6. `flutter analyze` and relevant tests pass.

## Current limitation
This handoff does not claim that a `.riv` file has been authored or that Flutter integration is complete. The workstation containing the local Flutter checkout must be online to inspect the exact source artwork, check the SDK/lockfile, implement the renderer, and run validation.
