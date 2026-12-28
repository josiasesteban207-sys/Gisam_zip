# GISAM · Sakura integration map (repository inspection)

Inspected on 2026-12-22 from branch `ana/official-pet-assets`.

## Verified current implementation
- Pet catalog: `mobile/lib/core/services/gisam_economy.dart`.
- Sakura is catalog entry `id: 'snake'`, name `Sakura`, personality `Tranquila, curiosa y llena de armonía`, price 60.
- Sakura currently has no raster frame assets in the catalog (`sprite: ''` and empty frame lists).
- `GisamPetOption.isVectorPet` includes `snake`, so Sakura currently renders through the custom vector painter.
- Renderer: `mobile/lib/core/gisam_pet_sprite.dart`, widget `GisamPetSprite`.
- The painter dispatches `petId == 'snake'` to `_paintSnake(canvas, phase)`.
- Pet screen: `mobile/lib/features/pets/pets_page.dart`; the active companion card creates `GisamPetSprite` with the current economy state and sends taps to `showPetAction(GisamPetAction.play)`.
- Current Dart SDK constraint in `mobile/pubspec.yaml`: `>=3.5.0 <4.0.0`. This file does not declare a Flutter SDK constraint.

## Safest integration point
Keep the catalog and economy unchanged. Add a small renderer-selection layer around the active pet presentation in `PetsPage` (and later the home companion surface if required):
1. If the active pet is Sakura and the Rive asset is available, show the Rive renderer.
2. Otherwise show the existing `GisamPetSprite`.
3. Keep the existing `onTap`, action revision, accessibility label, and active-pet selection behavior.
4. Map only supported UI actions to Rive inputs. Do not map hunger/affection or currency to punitive animation states.
5. Preserve the current reduced-motion behavior. If the Rive runtime cannot honor it directly, show a static artboard or existing vector renderer.

## API compatibility gate
The project declares Dart >=3.5 but its exact Flutter SDK and lockfile are not included in this inspection. Do not add a Rive dependency or author imports until the actual Flutter version and resolved dependency graph are checked on the workstation. Avoid upgrading Flutter/Gradle to force compatibility.

## Next implementation steps once workstation is online
- Inspect and identify Sakura in the original WebP sheets at full resolution.
- Create a clean Sakura artboard and `.riv` file from the approved source design.
- Confirm the chosen Rive runtime API against the actual Flutter SDK.
- Add a dedicated adapter widget and asset declaration, retaining `GisamPetSprite` fallback.
- Run `flutter pub get`, `flutter analyze`, and relevant tests; record exact output.
- Test the active-pet screen and reduced-motion behavior on emulator.

## Scope protection
No changes to catalog prices, ownership, active-pet persistence, authentication, Supabase, APIs, or other pets. No changes to `main`.
