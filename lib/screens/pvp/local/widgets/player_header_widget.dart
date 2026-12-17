import 'package:material_ui/material_ui.dart';

import '../../../../core/engine/models/piece.dart';
import '../../../../core/theme/app_colors.dart';

class PlayerHeaderWidget extends StatelessWidget {
  final PieceColor color;
  final int timeSeconds;
  final bool isActive;
  final List<Piece> capturedPieces;

  const PlayerHeaderWidget({
    super.key,
    required this.color,
    required this.timeSeconds,
    required this.isActive,
    required this.capturedPieces,
  });

  String _formatTime(int totalSeconds) {
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final isWhite = color == PieceColor.white;
    final name = isWhite ? 'Player 1 (White)' : 'Player 2 (Black)';
    final avatarIcon = isWhite ? Icons.person : Icons.person_outline;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: isActive ? AppColors.surfaceCard : AppColors.surfaceDark,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isActive ? AppColors.gold : Colors.white10,
          width: isActive ? 2 : 1,
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: isWhite ? AppColors.ivory : AppColors.surfaceDark,
            child: Icon(
              avatarIcon,
              color: isWhite ? Colors.black : AppColors.gold,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    color: isActive ? AppColors.gold : AppColors.ivory,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  capturedPieces.map((p) => p.symbol).join(' '),
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.ivoryMuted,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: isActive ? AppColors.gold : Colors.black38,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              _formatTime(timeSeconds),
              style: TextStyle(
                color: isActive ? Colors.black : AppColors.ivory,
                fontSize: 18,
                fontWeight: FontWeight.bold,
                fontFamily: 'monospace',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
