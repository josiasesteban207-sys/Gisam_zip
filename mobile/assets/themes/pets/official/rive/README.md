# Sakura Rive asset handoff

This folder is reserved for the authored Rive companion asset.

## Required deliverable

- File: `sakura_companion.riv`
- Artboard: `SakuraCompanion`
- State machine: `SakuraCompanionSM`
- Canvas: transparent background, centered composition, consistent safe margins.
- Preserve Sakura's approved character silhouette, colors, and flower detail from the supplied official reference sheets. Do not redraw other pets into this file.

## State machine contract

Create these inputs with the exact spelling and types:

| Input | Type | Expected behavior |
|---|---|---|
| `tap` | Trigger | A short, gentle acknowledgment animation; return to idle. |
| `isHappy` | Boolean | Calm happy/pleased idle variation. |
| `isCurious` | Boolean | Gentle head/body curiosity movement. |
| `isSleeping` | Boolean | Slow resting loop; no urgency or distress. |
| `energy` | Number, 0..1 | Optional subtle variation only. Never use it to imply illness, guilt, or punishment. |

## Motion and wellbeing constraints

- Idle must be calm and readable at small mobile sizes.
- Transitions should be smooth and brief.
- No hunger decay, countdown, guilt, alarm, distress, or punishment states.
- Inactivity must never cause a negative reaction.
- Respect reduced-motion settings in the Flutter host. The host currently uses the existing vector renderer when animations are disabled.
- Keep the character fully inside the artboard at every animation frame.

## Before merging the binary asset

1. Confirm the artboard and state machine names exactly match this contract.
2. Confirm all five inputs exist with the stated types.
3. Preview idle, tap, happy, curious, and sleep states.
4. Check transparent edges and clipping at small and large aspect ratios.
5. Commit the binary file at this exact path:
   `mobile/assets/themes/pets/official/rive/sakura_companion.riv`
6. Run `flutter pub get`, `flutter analyze`, and the pet widget tests on the project toolchain.
7. Verify fallback behavior with the asset temporarily unavailable and with reduced motion enabled.

The Flutter renderer is wired to this path, but it intentionally falls back to the current vector pet until a valid authored `.riv` file is present. Do not create a placeholder file with a `.riv` extension.
