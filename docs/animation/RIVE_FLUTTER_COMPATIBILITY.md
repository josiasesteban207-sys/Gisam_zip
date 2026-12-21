# GISAM · Rive Flutter compatibility note

Checked against the official Rive Flutter package documentation on 2026-12-21.

## Current package baseline
- Current stable package shown by pub.dev: `rive 0.14.11`.
- The current runtime depends on `rive_native`.
- The older Flutter runtime is legacy; its last published version is `rive 0.13.20`.
- Do not copy older tutorials that use `StateMachineController` / `SMIInput` without checking which runtime the project resolves.

## Integration rule for Félix
Before editing `pubspec.yaml`, inspect the project's Flutter and Dart SDK constraints and lockfile. Then confirm that the current `rive` release supports those constraints. Add the dependency only after compatibility is confirmed.

For new Rive 0.14+ files, follow the current API pattern documented by Rive: load a `File`, create a `RiveWidgetController` with explicit artboard and state-machine selectors, bind ViewModel data where appropriate, and render with `RiveWidget`. Dispose owned runtime resources correctly. If the project must stay on a legacy runtime for SDK compatibility, isolate that decision and use documentation for that exact version.

## Official references
- Package and version: https://pub.dev/packages/rive
- API docs: https://pub.dev/documentation/rive/latest/index.html
- Official Flutter runtime repository: https://github.com/rive-app/rive-flutter
- State machines: https://github.com/rive-app/help-center/blob/master/runtimes/state-machines.md

## Important
This note is a compatibility guard, not permission to blindly upgrade Flutter or other dependencies. Do not change the app's Flutter SDK, Gradle, Android, or iOS configuration just to force Rive in. If compatibility fails, report the exact constraint and propose the smallest safe alternative.
