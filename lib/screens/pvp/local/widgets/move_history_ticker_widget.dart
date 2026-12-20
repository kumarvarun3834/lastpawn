import 'package:material_ui/material_ui.dart';

import '../../../../core/engine/models/chess_move.dart';
import '../../../../core/engine/models/piece.dart';
import '../../../../core/theme/app_colors.dart';

class MoveHistoryTickerWidget extends StatefulWidget {
  final List<ChessMove> moveHistory;
  final int activeMoveIndex; // -1 means live current position
  final Function(int index) onSelectMove;
  final VoidCallback onStepBack;
  final VoidCallback onStepForward;
  final VoidCallback onJumpToLive;
  final VoidCallback onResetBoard;
  final bool isGameOver;
  final VoidCallback? onShowResult;
  final VoidCallback? onBackToHome;

  const MoveHistoryTickerWidget({
    super.key,
    required this.moveHistory,
    required this.activeMoveIndex,
    required this.onSelectMove,
    required this.onStepBack,
    required this.onStepForward,
    required this.onJumpToLive,
    required this.onResetBoard,
    this.isGameOver = false,
    this.onShowResult,
    this.onBackToHome,
  });

  @override
  State<MoveHistoryTickerWidget> createState() =>
      _MoveHistoryTickerWidgetState();
}

class _MoveHistoryTickerWidgetState extends State<MoveHistoryTickerWidget> {
  late ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToActiveMove());
  }

  @override
  void didUpdateWidget(covariant MoveHistoryTickerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeMoveIndex != widget.activeMoveIndex ||
        oldWidget.moveHistory.length != widget.moveHistory.length) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _scrollToActiveMove(),
      );
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToActiveMove() {
    if (!_scrollController.hasClients || widget.moveHistory.isEmpty) return;
    final int targetIndex = widget.activeMoveIndex == -1
        ? widget.moveHistory.length - 1
        : widget.activeMoveIndex;

    const double itemWidth = 52.0;
    final double viewportWidth = _scrollController.position.viewportDimension;
    final double itemCenterOffset = (targetIndex * itemWidth) + (itemWidth / 2);
    final double centeredOffset = itemCenterOffset - (viewportWidth / 2);

    final double targetOffset = centeredOffset.clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );

    _scrollController.animateTo(
      targetOffset,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isLive =
        widget.activeMoveIndex == -1 ||
        widget.activeMoveIndex == widget.moveHistory.length - 1;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isLive ? AppColors.surfaceDark : AppColors.gold,
          width: 1.5,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Top Row: Fixed 24px Compact Reserved Space Horizontal Scrolling Moves List
          SizedBox(
            height: 24,
            child: widget.moveHistory.isEmpty
                ? const Center(
                    child: Text(
                      'No moves played yet. Start playing!',
                      style: TextStyle(
                        color: AppColors.ivoryMuted,
                        fontSize: 10,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    scrollDirection: Axis.horizontal,
                    itemCount: widget.moveHistory.length,
                    itemBuilder: (context, index) {
                      final move = widget.moveHistory[index];
                      final isSelected =
                          widget.activeMoveIndex == index ||
                          (isLive && index == widget.moveHistory.length - 1);
                      final isWhite = move.piece.color == PieceColor.white;
                      final stepNumber = index + 1; // 1, 2, 3, 4, 5...

                      final cardBgColor = isSelected
                          ? AppColors.gold
                          : (isWhite ? AppColors.ivory : AppColors.surfaceDark);

                      final cardTextColor = isSelected
                          ? AppColors.backgroundDark
                          : (isWhite ? Colors.black : AppColors.gold);

                      final cardBorderColor = isSelected
                          ? AppColors.gold
                          : (isWhite ? AppColors.ivory : AppColors.surfaceCard);

                      return GestureDetector(
                        onTap: () => widget.onSelectMove(index),
                        child: Container(
                          margin: const EdgeInsets.only(right: 4),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: cardBgColor,
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(
                              color: cardBorderColor,
                              width: 1,
                            ),
                          ),
                          child: Text(
                            '$stepNumber. ${move.san}',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.w600,
                              color: cardTextColor,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),

          const SizedBox(height: 4),

          // Bottom Row: Stepper Controls
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                iconSize: 16,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                icon: const Icon(Icons.first_page, color: AppColors.ivory),
                tooltip: 'Start of Game',
                onPressed: widget.moveHistory.isEmpty
                    ? null
                    : () => widget.onSelectMove(0),
              ),
              IconButton(
                iconSize: 16,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                icon: const Icon(Icons.chevron_left, color: AppColors.gold),
                tooltip: 'Undo Move (Prev)',
                onPressed: widget.moveHistory.isEmpty
                    ? null
                    : widget.onStepBack,
              ),
              if (widget.isGameOver)
                InkWell(
                  onTap: widget.onShowResult,
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.gold,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppColors.gold),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black45,
                          blurRadius: 4,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.emoji_events,
                          size: 12,
                          color: AppColors.backgroundDark,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'RESULT 🏆',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                            color: AppColors.backgroundDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                InkWell(
                  onTap: widget.onJumpToLive,
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: isLive
                          ? AppColors.gold.withAlpha(40)
                          : AppColors.gold,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppColors.gold),
                    ),
                    child: Text(
                      isLive ? 'LIVE TURN' : 'JUMP TO LIVE ›|',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                        color: isLive
                            ? AppColors.gold
                            : AppColors.backgroundDark,
                      ),
                    ),
                  ),
                ),
              IconButton(
                iconSize: 16,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                icon: const Icon(Icons.chevron_right, color: AppColors.gold),
                tooltip: 'Redo Move (Next)',
                onPressed: isLive ? null : widget.onStepForward,
              ),
              IconButton(
                iconSize: 16,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                icon: const Icon(Icons.refresh, color: AppColors.ivory),
                tooltip: 'Reset Board',
                onPressed: widget.onResetBoard,
              ),
              if (widget.onBackToHome != null)
                IconButton(
                  iconSize: 16,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 28,
                  ),
                  icon: const Icon(Icons.home_outlined, color: AppColors.gold),
                  tooltip: 'Back to Home',
                  onPressed: widget.onBackToHome,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
