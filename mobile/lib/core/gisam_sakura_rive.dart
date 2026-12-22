import 'package:flutter/material.dart';
import 'package:rive/rive.dart' as rive;

import 'gisam_pet_sprite.dart';
import 'services/gisam_economy.dart';

/// Rive renderer for Sakura. The existing vector/raster renderer remains the
/// guaranteed fallback until the authored .riv asset is present and valid.
class GisamSakuraRive extends StatefulWidget {
  const GisamSakuraRive({
    super.key,
    required this.pet,
    required this.size,
    required this.action,
    required this.actionRevision,
    this.onTap,
  });

  final GisamPetOption pet;
  final double size;
  final GisamPetAction action;
  final int actionRevision;
  final VoidCallback? onTap;

  static const assetPath =
      'assets/themes/pets/official/rive/sakura_companion.riv';

  @override
  State<GisamSakuraRive> createState() => _GisamSakuraRiveState();
}

class _GisamSakuraRiveState extends State<GisamSakuraRive> {
  late final rive.FileLoader _fileLoader = rive.FileLoader.fromAsset(
    GisamSakuraRive.assetPath,
    riveFactory: rive.Factory.flutter,
  );

  @override
  void dispose() {
    _fileLoader.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Keep the same tap semantics and accessible label as the current renderer.
    return GestureDetector(
      onTap: widget.onTap,
      child: Semantics(
        image: true,
        label: '${widget.pet.name}, ${widget.pet.personality}',
        child: SizedBox.square(
          dimension: widget.size,
          child: rive.RiveWidgetBuilder(
            fileLoader: _fileLoader,
            artboardSelector:
                rive.ArtboardSelector.byName('SakuraCompanion'),
            stateMachineSelector:
                rive.StateMachineSelector.byName('SakuraCompanionSM'),
            builder: (context, state) => switch (state) {
              rive.RiveLoading() => _fallback(),
              rive.RiveFailed() => _fallback(),
              rive.RiveLoaded() => widget.action == GisamPetAction.sleep &&
                      MediaQuery.of(context).disableAnimations
                  ? _fallback()
                  : rive.RiveWidget(
                      controller: state.controller,
                      fit: rive.Fit.contain,
                    ),
            },
          ),
        ),
      ),
    );
  }

  Widget _fallback() => GisamPetSprite(
        pet: widget.pet,
        size: widget.size,
        action: widget.action,
        actionRevision: widget.actionRevision,
      );
}
