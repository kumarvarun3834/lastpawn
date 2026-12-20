import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/engine/models/piece.dart';
import '../../../../core/theme/app_colors.dart';

class PawnPromotionDialog extends StatelessWidget {
  final PieceColor color;

  const PawnPromotionDialog({super.key, required this.color});

  static Future<PieceType?> show(BuildContext context, PieceColor color) {
    return showDialog<PieceType>(
      context: context,
      barrierDismissible: false,
      builder: (context) => PawnPromotionDialog(color: color),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pieces = [
      (
        PieceType.queen,
        'Queen',
        Piece(type: PieceType.queen, color: color).assetPath,
      ),
      (
        PieceType.rook,
        'Rook',
        Piece(type: PieceType.rook, color: color).assetPath,
      ),
      (
        PieceType.bishop,
        'Bishop',
        Piece(type: PieceType.bishop, color: color).assetPath,
      ),
      (
        PieceType.knight,
        'Knight',
        Piece(type: PieceType.knight, color: color).assetPath,
      ),
    ];

    return AlertDialog(
      backgroundColor: AppColors.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.gold, width: 1.5),
      ),
      title: const Text(
        'Pawn Promotion',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: AppColors.gold,
          fontWeight: FontWeight.bold,
          fontSize: 18,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Select a piece to promote your pawn to:',
            style: TextStyle(color: AppColors.ivoryMuted, fontSize: 13),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: pieces.map((item) {
              final type = item.$1;
              final name = item.$2;
              final assetPath = item.$3;

              return InkWell(
                onTap: () {
                  debugPrint(
                    '[DEV CLICK] Pawn promotion option clicked: $name ($type)',
                  );
                  Navigator.pop(context, type);
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 60,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.backgroundDark,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.gold.withAlpha(80)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SvgPicture.asset(
                        assetPath,
                        width: 36,
                        height: 36,
                        fit: BoxFit.contain,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        name,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: AppColors.gold,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
