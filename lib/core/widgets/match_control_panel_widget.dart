import 'package:material_ui/material_ui.dart';

import '../engine/models/chess_move.dart';
import '../theme/app_colors.dart';

class MatchControlPanelWidget extends StatelessWidget {
  final String opponentName;
  final int opponentElo;
  final String statusQuote;
  final List<ChessMove> moveHistory;
  final int activeMoveIndex; // -1 for live turn
  final bool isGameOver;
  final String? resultTitle;

  final Function(int index) onSelectMove;
  final VoidCallback onStepBack;
  final VoidCallback onStepForward;
  final VoidCallback onJumpToLive;
  final VoidCallback onEndMatch;

  const MatchControlPanelWidget({
    super.key,
    required this.opponentName,
    required this.opponentElo,
    required this.statusQuote,
    required this.moveHistory,
    required this.activeMoveIndex,
    this.isGameOver = false,
    this.resultTitle,
    required this.onSelectMove,
    required this.onStepBack,
    required this.onStepForward,
    required this.onJumpToLive,
    required this.onEndMatch,
  });

  @override
  Widget build(BuildContext context) {
    final bool isLive =
        activeMoveIndex == -1 || activeMoveIndex == moveHistory.length - 1;

    return Container(
      color: AppColors.backgroundDark,
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Top Section: Opponent Avatar & Speech Bubble Quote
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surfaceDark,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.gold.withAlpha(60)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: AppColors.surfaceCard,
                  child: const Icon(
                    Icons.smart_toy,
                    color: AppColors.gold,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            opponentName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.gold.withAlpha(30),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: AppColors.gold),
                            ),
                            child: Text(
                              '$opponentElo ELO',
                              style: const TextStyle(
                                color: AppColors.gold,
                                fontWeight: FontWeight.bold,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      // Speech Bubble
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceCard,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppColors.gold.withAlpha(40),
                          ),
                        ),
                        child: Text(
                          '"$statusQuote"',
                          style: const TextStyle(
                            color: AppColors.ivory,
                            fontSize: 11,
                            fontStyle: FontStyle.italic,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 2. Status / Action Header
          if (isGameOver)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
              decoration: BoxDecoration(
                color: AppColors.gold,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.emoji_events,
                    color: AppColors.backgroundDark,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    resultTitle ?? 'MATCH COMPLETED',
                    style: const TextStyle(
                      color: AppColors.backgroundDark,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      letterSpacing: 1.0,
                    ),
                  ),
                ],
              ),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              decoration: BoxDecoration(
                color: AppColors.surfaceCard,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.surfaceDark),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'MOVE HISTORY & REVIEW',
                    style: TextStyle(
                      color: AppColors.gold,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                      letterSpacing: 1.0,
                    ),
                  ),
                  Text(
                    '${moveHistory.length} Moves Played',
                    style: const TextStyle(
                      color: AppColors.ivoryMuted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 10),

          // 3. Middle Area: Vertical Scrollable 2-Column Move Table
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.surfaceDark,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.surfaceCard),
              ),
              child: moveHistory.isEmpty
                  ? const Center(
                      child: Text(
                        'No moves played yet. Start playing on the board!',
                        style: TextStyle(
                          color: AppColors.ivoryMuted,
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(8),
                      itemCount: (moveHistory.length + 1) ~/ 2,
                      itemBuilder: (context, index) {
                        final moveNum = index + 1;
                        final whiteMoveIndex = index * 2;
                        final blackMoveIndex = index * 2 + 1;

                        final whiteMove = moveHistory[whiteMoveIndex];
                        final blackMove = blackMoveIndex < moveHistory.length
                            ? moveHistory[blackMoveIndex]
                            : null;

                        final isWhiteSelected =
                            activeMoveIndex == whiteMoveIndex ||
                            (isLive &&
                                whiteMoveIndex == moveHistory.length - 1);

                        final isBlackSelected =
                            activeMoveIndex == blackMoveIndex ||
                            (isLive &&
                                blackMoveIndex == moveHistory.length - 1);

                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3.0),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 36,
                                child: Text(
                                  '$moveNum.',
                                  style: const TextStyle(
                                    color: AppColors.gold,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              // White Move Card
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => onSelectMove(whiteMoveIndex),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isWhiteSelected
                                          ? AppColors.gold
                                          : AppColors.ivory,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: isWhiteSelected
                                            ? AppColors.gold
                                            : AppColors.ivory,
                                      ),
                                    ),
                                    child: Text(
                                      whiteMove.san,
                                      style: TextStyle(
                                        color: isWhiteSelected
                                            ? AppColors.backgroundDark
                                            : Colors.black,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              // Black Move Card
                              Expanded(
                                child: blackMove == null
                                    ? const SizedBox()
                                    : GestureDetector(
                                        onTap: () =>
                                            onSelectMove(blackMoveIndex),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isBlackSelected
                                                ? AppColors.gold
                                                : AppColors.surfaceCard,
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                            border: Border.all(
                                              color: isBlackSelected
                                                  ? AppColors.gold
                                                  : AppColors.surfaceCard,
                                            ),
                                          ),
                                          child: Text(
                                            blackMove.san,
                                            style: TextStyle(
                                              color: isBlackSelected
                                                  ? AppColors.backgroundDark
                                                  : AppColors.gold,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                      ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ),

          const SizedBox(height: 12),

          // 4. Bottom Stepper Controls & End Match Button
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.surfaceCard,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.surfaceDark),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  iconSize: 20,
                  icon: const Icon(Icons.first_page, color: AppColors.ivory),
                  tooltip: 'Start of Game',
                  onPressed: moveHistory.isEmpty ? null : () => onSelectMove(0),
                ),
                IconButton(
                  iconSize: 20,
                  icon: const Icon(Icons.chevron_left, color: AppColors.gold),
                  tooltip: 'Undo Move (Prev)',
                  onPressed: moveHistory.isEmpty ? null : onStepBack,
                ),
                InkWell(
                  onTap: onJumpToLive,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isLive
                          ? AppColors.gold.withAlpha(40)
                          : AppColors.gold,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.gold),
                    ),
                    child: Text(
                      isLive ? 'LIVE TURN' : 'JUMP TO LIVE ›|',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: isLive
                            ? AppColors.gold
                            : AppColors.backgroundDark,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  iconSize: 20,
                  icon: const Icon(Icons.chevron_right, color: AppColors.gold),
                  tooltip: 'Redo Move (Next)',
                  onPressed: isLive ? null : onStepForward,
                ),
                IconButton(
                  iconSize: 20,
                  icon: const Icon(Icons.exit_to_app, color: Colors.redAccent),
                  tooltip: 'End Match / Exit',
                  onPressed: onEndMatch,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
