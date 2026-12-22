# Sakura Rive renderer status

Branch: `ana/official-pet-assets`

## Implemented in source
- Added `rive: ^0.14.11` to `mobile/pubspec.yaml`.
- Registered `assets/themes/pets/official/rive/` as an asset directory.
- Added `mobile/lib/core/gisam_sakura_rive.dart`, an isolated Rive renderer using the current 0.14 API's `FileLoader` and `RiveWidgetBuilder`.
- Updated `PetsPage` so only the catalog pet with ID `snake` (Sakura) uses this renderer.
- Kept `GisamPetSprite` as fallback for loading failures and reduced-motion mode.
- Other pets, pet selection, adoption, prices, and economy remain on their existing paths.

## Required authoring contract for the .riv file
Expected asset path:
`mobile/assets/themes/pets/official/rive/sakura_companion.riv`

Expected artboard: `SakuraCompanion`

Expected state machine: `SakuraCompanionSM`

The .riv file has not yet been authored. The source WebP sheets are references, not a Rive document. The current widget will fall back to the existing Sakura vector renderer until the valid .riv file is added.

## Still required before calling this complete
1. Inspect the original WebP sheets and isolate Sakura's exact approved design.
2. Author the Rive artboard and state machine with Alex/design tooling.
3. Wire the state machine inputs for tap, happy, curious, and sleep after confirming their exact names in the .riv file.
4. Run `flutter pub get` to regenerate `pubspec.lock`.
5. Run `flutter analyze` and relevant Flutter tests on the actual project toolchain.
6. Test Sakura on device/emulator, including reduced-motion and asset-load failure.

## Compatibility
The checked-in lockfile reports Dart `>=3.13.0` and Flutter `>=3.47.0`. Pub.dev lists Rive 0.14.11 with a minimum Dart SDK of 3.6, so the package constraint is compatible with the lockfile's SDK floor. This is not a substitute for running dependency resolution and builds locally.
