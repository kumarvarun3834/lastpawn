import 'package:material_ui/material_ui.dart';

import '../../../../core/engine/models/piece.dart';
import '../../../../core/theme/app_colors.dart';

class PlayerHeaderWidget extends StatelessWidget {
  final PieceColor color;
  final int timeSeconds;
  final bool isActive;
  final List<Piece> capturedPieces;
  final String? playerName;
  final bool isWinner;
  final bool isLoser;
  final bool compact;
  final bool? isUntimed;

  const PlayerHeaderWidget({
    super.key,
    required this.color,
    required this.timeSeconds,
    required this.isActive,
    required this.capturedPieces,
    this.playerName,
    this.isWinner = false,
    this.isLoser = false,
    this.compact = false,
    this.isUntimed,
  });

  String _formatTime(int totalSeconds) {
    final bool untimed = isUntimed ?? (totalSeconds <= 0);
    if (untimed || totalSeconds < 0) return '∞';
    if (totalSeconds == 0) return '00:00';
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final isWhite = color == PieceColor.white;
    final name =
        playerName ?? (isWhite ? 'Player 1 (White)' : 'Player 2 (Black)');
    final avatarIcon = isWhite ? Icons.person : Icons.person_outline;

    final borderColor = isWinner
        ? Colors.greenAccent
        : (isLoser
              ? Colors.redAccent
              : (isActive ? AppColors.gold : AppColors.surfaceCard));

    const borderWidth =
        2.0; // Fixed border width to eliminate board layout shift

    final boxShadow = isWinner
        ? [
            BoxShadow(
              color: Colors.greenAccent.withAlpha(90),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ]
        : (isActive
              ? [
                  BoxShadow(
                    color: AppColors.gold.withAlpha(40),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null);

    return Container(
      margin: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 16,
        vertical: compact ? 2 : 6,
      ),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 16,
        vertical: compact ? 5 : 10,
      ),
      decoration: BoxDecoration(
        color: isActive ? AppColors.surfaceCard : AppColors.surfaceDark,
        borderRadius: BorderRadius.circular(compact ? 10 : 14),
        border: Border.all(color: borderColor, width: borderWidth),
        boxShadow: boxShadow,
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: isWhite
                ? AppColors.ivory
                : AppColors.backgroundDark,
            radius: compact ? 14 : 18,
            child: Icon(
              avatarIcon,
              color: isWhite ? Colors.black : AppColors.gold,
              size: compact ? 17 : 22,
            ),
          ),
          SizedBox(width: compact ? 8 : 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        color: isWinner
                            ? Colors.greenAccent
                            : (isLoser
                                  ? Colors.redAccent
                                  : (isActive
                                        ? AppColors.gold
                                        : AppColors.ivory)),
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    if (isWinner) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.greenAccent,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          '🏆 WINNER',
                          style: TextStyle(
                            color: Colors.black,
                            fontWeight: FontWeight.bold,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                    if (isLoser) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.redAccent.withAlpha(40),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.redAccent),
                        ),
                        child: const Text(
                          'LOSER',
                          style: TextStyle(
                            color: Colors.redAccent,
                            fontWeight: FontWeight.bold,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                GroupedCapturedPiecesWidget(capturedPieces: capturedPieces),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: (isUntimed == false && timeSeconds <= 0)
                  ? AppColors.error.withAlpha(45)
                  : AppColors.backgroundDark,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: (isUntimed == false && timeSeconds <= 10)
                    ? AppColors.error
                    : (isActive
                          ? AppColors.gold
                          : AppColors.gold.withAlpha(110)),
                width: (isUntimed == false && timeSeconds <= 10) ? 1.5 : 1,
              ),
            ),
            child: Text(
              _formatTime(timeSeconds),
              style: TextStyle(
                color: (isUntimed == false && timeSeconds <= 10)
                    ? AppColors.error
                    : AppColors.gold,
                fontSize: 16,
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

class GroupedCapturedPiecesWidget extends StatelessWidget {
  final List<Piece> capturedPieces;

  const GroupedCapturedPiecesWidget({super.key, required this.capturedPieces});

  @override
  Widget build(BuildContext context) {
    if (capturedPieces.isEmpty) {
      return const SizedBox(
        height: 20,
      ); // Fixed blank padding height before pieces are captured
    }

    final Map<PieceType, List<Piece>> grouped = {};
    for (final p in capturedPieces) {
      grouped.putIfAbsent(p.type, () => []).add(p);
    }

    const order = [
      PieceType.pawn,
      PieceType.knight,
      PieceType.bishop,
      PieceType.rook,
      PieceType.queen,
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: order.where((t) => grouped.containsKey(t)).map((t) {
          final pieces = grouped[t]!;
          final count = pieces.length;
          final symbol = pieces.first.symbol;
          final isPieceWhite = pieces.first.color == PieceColor.white;

          return Container(
            margin: const EdgeInsets.only(right: 8),
            height: 20,
            width: 16.0 + ((count - 1) * 7.0),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Grouped pieces stacked side-by-side with slight offset
                for (int i = 0; i < count; i++)
                  Positioned(
                    left: i * 7.0,
                    top: 0,
                    child: Text(
                      symbol,
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.0,
                        color: isPieceWhite ? AppColors.ivory : Colors.black,
                        shadows: const [
                          Shadow(
                            blurRadius: 2.0,
                            color: Colors.black54,
                            offset: Offset(1, 1),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}
