import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';

class ColorSelectionAnimationDialog extends StatefulWidget {
  final String initialSide; // 'white', 'black', or 'random'
  final VoidCallback onComplete;

  const ColorSelectionAnimationDialog({
    super.key,
    required this.initialSide,
    required this.onComplete,
  });

  static Future<void> show(
    BuildContext context,
    String initialSide,
    VoidCallback onComplete,
  ) {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => ColorSelectionAnimationDialog(
        initialSide: initialSide,
        onComplete: onComplete,
      ),
    );
  }

  @override
  State<ColorSelectionAnimationDialog> createState() =>
      _ColorSelectionAnimationDialogState();
}

class _ColorSelectionAnimationDialogState
    extends State<ColorSelectionAnimationDialog>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  bool _isResolved = false;
  late String _resolvedColor;

  @override
  void initState() {
    super.initState();

    if (widget.initialSide == 'random') {
      _resolvedColor = Random().nextBool() ? 'white' : 'black';
    } else {
      _resolvedColor = widget.initialSide;
    }

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();

    Timer(const Duration(milliseconds: 1800), () {
      if (!mounted) return;
      setState(() {
        _isResolved = true;
        _controller.stop();
      });
      Timer(const Duration(milliseconds: 800), () {
        if (!mounted) return;
        Navigator.pop(context);
        widget.onComplete();
      });
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surfaceDark,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppColors.gold, width: 2),
      ),
      content: Padding(
        padding: const EdgeInsets.symmetric(vertical: 24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'DETERMINING SIDE',
              style: TextStyle(
                color: AppColors.gold,
                fontWeight: FontWeight.bold,
                fontSize: 16,
                letterSpacing: 2.0,
              ),
            ),
            const SizedBox(height: 32),
            AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                final angle = _isResolved
                    ? 0.0
                    : _controller.value * 2 * pi * 4;
                return Transform(
                  transform: Matrix4.rotationY(angle),
                  alignment: Alignment.center,
                  child: Container(
                    width: 90,
                    height: 90,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.surfaceCard,
                      border: Border.all(color: AppColors.gold, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.gold.withAlpha(80),
                          blurRadius: 20,
                          spreadRadius: 4,
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(
                        _isResolved
                            ? (_resolvedColor == 'white' ? '♔' : '♚')
                            : (_controller.value > 0.5 ? '♔' : '♚'),
                        style: TextStyle(
                          fontSize: 48,
                          color: _isResolved
                              ? (_resolvedColor == 'white'
                                    ? AppColors.ivory
                                    : AppColors.gold)
                              : AppColors.gold,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 28),
            Text(
              _isResolved
                  ? 'You are playing as ${_resolvedColor.toUpperCase()}!'
                  : 'Spinning for color...',
              style: TextStyle(
                color: _isResolved ? AppColors.gold : AppColors.ivoryMuted,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
