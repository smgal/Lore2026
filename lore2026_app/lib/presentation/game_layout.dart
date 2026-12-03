import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../hd_config.dart';
import 'panels/bottom_control_panel.dart';

class HDGameLayout extends StatelessWidget {
  const HDGameLayout({super.key, required this.game});

  final Widget game;

  @override
  Widget build(BuildContext context) {
    final sideControls =
        HDBottomControlPanel.isSupported &&
        MediaQuery.orientationOf(context) == Orientation.landscape;

    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) => SizedBox.expand(
          child: Flex(
            direction: sideControls ? Axis.horizontal : Axis.vertical,
            children: [
              Flexible(
                fit: sideControls ? FlexFit.tight : FlexFit.loose,
                child: FittedBox(
                  fit: BoxFit.contain,
                  alignment: sideControls
                      ? Alignment.center
                      : Alignment.topCenter,
                  child: SizedBox(
                    width: HDConfig.gameScreenWidth,
                    height: HDConfig.gameScreenHeight,
                    child: game,
                  ),
                ),
              ),
              SizedBox(
                width: sideControls
                    ? math.min(constraints.maxWidth * 0.28, 192.0)
                    : null,
                height: sideControls ? double.infinity : null,
                child: HDBottomControlPanel(stacked: sideControls),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
