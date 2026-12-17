import 'package:material_ui/material_ui.dart';

import '../../../../core/engine/models/chess_move.dart';
import '../../../../core/theme/app_colors.dart';

class MoveHistoryStrip extends StatelessWidget {
  final List<ChessMove> moveHistory;

  const MoveHistoryStrip({super.key, required this.moveHistory});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      color: AppColors.surfaceDark,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: (moveHistory.length + 1) ~/ 2,
        itemBuilder: (context, index) {
          final moveNum = index + 1;
          final whiteMove = moveHistory[index * 2].san;
          final blackMove = (index * 2 + 1 < moveHistory.length)
              ? moveHistory[index * 2 + 1].san
              : '';

          return Container(
            margin: const EdgeInsets.only(right: 12),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.surfaceCard,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '$moveNum. $whiteMove ${blackMove.isNotEmpty ? blackMove : ''}',
              style: const TextStyle(
                color: AppColors.gold,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          );
        },
      ),
    );
  }
}
