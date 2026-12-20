import 'package:material_ui/material_ui.dart';

import '../../screens/pvp/local/widgets/chess_board_widget.dart';
import '../../screens/pvp/local/widgets/move_history_ticker_widget.dart';
import '../../screens/pvp/local/widgets/player_header_widget.dart';
import '../engine/chess_board.dart';
import '../engine/models/board_square.dart';
import '../engine/models/chess_move.dart';
import '../engine/models/piece.dart';
import '../theme/app_colors.dart';

class GameViewTemplateWidget extends StatelessWidget {
  final ChessBoard board;
  final BoardSquare? selectedSquare;
  final List<ChessMove> legalMovesForSelected;
  final bool isFlipped;
  final int activeMoveIndex;

  final String topPlayerName;
  final String bottomPlayerName;
  final int topTimeSeconds;
  final int bottomTimeSeconds;
  final bool topIsActive;
  final bool bottomIsActive;
  final List<Piece> topCapturedPieces;
  final List<Piece> bottomCapturedPieces;
  final bool topIsWinner;
  final bool topIsLoser;
  final bool bottomIsWinner;
  final bool bottomIsLoser;

  final bool isGameOver;
  final String? gameOverTitle;
  final bool hideGameOverOverlay;
  final bool showSideMoveLogWhenWide;
  final bool showBottomMoveTicker;
  final bool? isUntimed;
  final BoardSquare? premoveFromSquare;
  final BoardSquare? premoveToSquare;
  final PieceColor? draggableColor;
  final PieceColor? playerColor;
  final bool allowPremove;

  final Function(BoardSquare) onSquareTapped;
  final Function(int) onSelectMove;
  final VoidCallback onStepBack;
  final VoidCallback onStepForward;
  final VoidCallback onJumpToLive;
  final VoidCallback onResetBoard;
  final VoidCallback? onToggleGameOverOverlay;
  final VoidCallback? onBackToHome;

  const GameViewTemplateWidget({
    super.key,
    required this.board,
    required this.selectedSquare,
    required this.legalMovesForSelected,
    this.isFlipped = false,
    this.activeMoveIndex = -1,
    required this.topPlayerName,
    required this.bottomPlayerName,
    required this.topTimeSeconds,
    required this.bottomTimeSeconds,
    required this.topIsActive,
    required this.bottomIsActive,
    required this.topCapturedPieces,
    required this.bottomCapturedPieces,
    this.topIsWinner = false,
    this.topIsLoser = false,
    this.bottomIsWinner = false,
    this.bottomIsLoser = false,
    this.isGameOver = false,
    this.gameOverTitle,
    this.hideGameOverOverlay = false,
    this.showSideMoveLogWhenWide = true,
    this.showBottomMoveTicker = true,
    this.isUntimed,
    this.premoveFromSquare,
    this.premoveToSquare,
    this.draggableColor,
    this.playerColor,
    this.allowPremove = false,
    required this.onSquareTapped,
    required this.onSelectMove,
    required this.onStepBack,
    required this.onStepForward,
    required this.onJumpToLive,
    required this.onResetBoard,
    this.onToggleGameOverOverlay,
    this.onBackToHome,
  });

  @override
  Widget build(BuildContext context) {
    final activeBoard = activeMoveIndex == -1
        ? board
        : board.getBoardAtMoveIndex(activeMoveIndex);

    final String resultMessage = gameOverTitle ?? 'GAME OVER';

    return Container(
      color: AppColors.backgroundDark,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final bool useSidePanel =
              showSideMoveLogWhenWide && constraints.maxWidth >= 600;

          if (useSidePanel) {
            // Reserve only the minimum width needed for the move log so the
            // board expands to fill as much vertical/horizontal space as possible.
            const double estimatedHeadersHeight = 104.0;
            final double maxBoardByHeight =
                (constraints.maxHeight - estimatedHeadersHeight).clamp(
                  220.0,
                  constraints.maxWidth,
                );
            final double sidePanelWidth =
                (constraints.maxWidth - maxBoardByHeight - 12.0).clamp(
                  210.0,
                  320.0,
                );

            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Column(
                    children: [
                      PlayerHeaderWidget(
                        color: isFlipped ? PieceColor.white : PieceColor.black,
                        playerName: topPlayerName,
                        timeSeconds: topTimeSeconds,
                        isActive: topIsActive,
                        capturedPieces: topCapturedPieces,
                        isWinner: topIsWinner,
                        isLoser: topIsLoser,
                        compact: true,
                        isUntimed: isUntimed,
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: _buildBoardWithOverlay(
                            activeBoard,
                            resultMessage,
                          ),
                        ),
                      ),
                      PlayerHeaderWidget(
                        color: isFlipped ? PieceColor.black : PieceColor.white,
                        playerName: bottomPlayerName,
                        timeSeconds: bottomTimeSeconds,
                        isActive: bottomIsActive,
                        capturedPieces: bottomCapturedPieces,
                        isWinner: bottomIsWinner,
                        isLoser: bottomIsLoser,
                        compact: true,
                        isUntimed: isUntimed,
                      ),
                    ],
                  ),
                ),
                const VerticalDivider(
                  thickness: 1,
                  width: 1,
                  color: AppColors.surfaceCard,
                ),
                SizedBox(
                  width: sidePanelWidth,
                  child: _SideMoveLogPanel(
                    moveHistory: board.moveHistory,
                    activeMoveIndex: activeMoveIndex,
                    isGameOver: isGameOver,
                    onSelectMove: onSelectMove,
                    onStepBack: onStepBack,
                    onStepForward: onStepForward,
                    onJumpToLive: onJumpToLive,
                    onResetBoard: onResetBoard,
                    onShowResult: onToggleGameOverOverlay,
                    onBackToHome: onBackToHome,
                  ),
                ),
              ],
            );
          }

          return Column(
            children: [
              // Top Player Bar
              PlayerHeaderWidget(
                color: isFlipped ? PieceColor.white : PieceColor.black,
                playerName: topPlayerName,
                timeSeconds: topTimeSeconds,
                isActive: topIsActive,
                capturedPieces: topCapturedPieces,
                isWinner: topIsWinner,
                isLoser: topIsLoser,
                compact: !showBottomMoveTicker,
                isUntimed: isUntimed,
              ),

              // Middle 1:1 Chessboard with Game Over Overlay
              Expanded(
                child: _buildBoardWithOverlay(activeBoard, resultMessage),
              ),

              // Move History Ticker & Stepper Controls (hidden when external panel owns moves)
              if (showBottomMoveTicker)
                MoveHistoryTickerWidget(
                  moveHistory: board.moveHistory,
                  activeMoveIndex: activeMoveIndex,
                  onSelectMove: onSelectMove,
                  onStepBack: onStepBack,
                  onStepForward: onStepForward,
                  onJumpToLive: onJumpToLive,
                  onResetBoard: onResetBoard,
                  isGameOver: isGameOver,
                  onShowResult: onToggleGameOverOverlay,
                  onBackToHome: onBackToHome,
                ),

              // Bottom Player Bar
              PlayerHeaderWidget(
                color: isFlipped ? PieceColor.black : PieceColor.white,
                playerName: bottomPlayerName,
                timeSeconds: bottomTimeSeconds,
                isActive: bottomIsActive,
                capturedPieces: bottomCapturedPieces,
                isWinner: bottomIsWinner,
                isLoser: bottomIsLoser,
                compact: !showBottomMoveTicker,
                isUntimed: isUntimed,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBoardWithOverlay(ChessBoard activeBoard, String resultMessage) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Center(
          child: AspectRatio(
            aspectRatio: 1.0,
            child: ChessBoardWidget(
              board: activeBoard,
              selectedSquare: selectedSquare,
              legalMovesForSelected: legalMovesForSelected,
              isFlipped: isFlipped,
              inCheck: activeBoard.isInCheck(activeBoard.currentTurn),
              premoveFromSquare: activeMoveIndex == -1
                  ? premoveFromSquare
                  : null,
              premoveToSquare: activeMoveIndex == -1 ? premoveToSquare : null,
              draggableColor: draggableColor,
              playerColor: playerColor,
              allowPremove: allowPremove && activeMoveIndex == -1,
              onSquareTapped: onSquareTapped,
            ),
          ),
        ),
        // Game Over Overlay Banner (Centered Directly Over the Board)
        if (isGameOver && !hideGameOverOverlay)
          Container(
            margin: const EdgeInsets.all(20),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.surfaceDark.withAlpha(245),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.gold, width: 2),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black87,
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  resultMessage,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.gold,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Game over! Inspect the board, reset, or start a new match.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.ivoryMuted, fontSize: 12),
                ),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.ivory,
                        side: const BorderSide(color: AppColors.ivoryMuted),
                      ),
                      icon: const Icon(Icons.visibility, size: 16),
                      label: const Text(
                        'View Board',
                        style: TextStyle(fontSize: 12),
                      ),
                      onPressed: onToggleGameOverOverlay,
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.gold,
                        foregroundColor: AppColors.backgroundDark,
                      ),
                      icon: const Icon(Icons.refresh, size: 16),
                      label: const Text(
                        'Reset Board',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                      onPressed: onResetBoard,
                    ),
                    if (onBackToHome != null)
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.gold,
                          side: const BorderSide(color: AppColors.gold),
                        ),
                        icon: const Icon(Icons.home_outlined, size: 16),
                        label: const Text(
                          'Back to Home',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                        onPressed: onBackToHome,
                      ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Vertical move-log panel shown on the right side on wide/unfolded screens
/// so the chessboard gets maximum vertical height.
class _SideMoveLogPanel extends StatefulWidget {
  final List<ChessMove> moveHistory;
  final int activeMoveIndex;
  final bool isGameOver;
  final Function(int) onSelectMove;
  final VoidCallback onStepBack;
  final VoidCallback onStepForward;
  final VoidCallback onJumpToLive;
  final VoidCallback onResetBoard;
  final VoidCallback? onShowResult;
  final VoidCallback? onBackToHome;

  const _SideMoveLogPanel({
    required this.moveHistory,
    required this.activeMoveIndex,
    required this.isGameOver,
    required this.onSelectMove,
    required this.onStepBack,
    required this.onStepForward,
    required this.onJumpToLive,
    required this.onResetBoard,
    this.onShowResult,
    this.onBackToHome,
  });

  @override
  State<_SideMoveLogPanel> createState() => _SideMoveLogPanelState();
}

class _SideMoveLogPanelState extends State<_SideMoveLogPanel> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToActive());
  }

  @override
  void didUpdateWidget(covariant _SideMoveLogPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.moveHistory.length != widget.moveHistory.length ||
        oldWidget.activeMoveIndex != widget.activeMoveIndex) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToActive());
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToActive() {
    if (!_scrollController.hasClients || widget.moveHistory.isEmpty) return;
    final int moveIdx = widget.activeMoveIndex == -1
        ? widget.moveHistory.length - 1
        : widget.activeMoveIndex;
    final int rowIndex = moveIdx ~/ 2;
    const double approxRowHeight = 34.0;
    final double target = (rowIndex * approxRowHeight).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isLive =
        widget.activeMoveIndex == -1 ||
        widget.activeMoveIndex == widget.moveHistory.length - 1;
    final int rowCount = (widget.moveHistory.length + 1) ~/ 2;

    return Container(
      color: AppColors.surfaceDark,
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.surfaceCard,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'MOVE LOGS',
                  style: TextStyle(
                    color: AppColors.gold,
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                    letterSpacing: 1.1,
                  ),
                ),
                Text(
                  '${widget.moveHistory.length}',
                  style: const TextStyle(
                    color: AppColors.ivoryMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.backgroundDark,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.surfaceCard),
              ),
              child: widget.moveHistory.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: Text(
                          'No moves yet.\nStart playing!',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.ivoryMuted,
                            fontSize: 12,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.all(6),
                      itemCount: rowCount,
                      itemBuilder: (context, index) {
                        final moveNum = index + 1;
                        final whiteIdx = index * 2;
                        final blackIdx = index * 2 + 1;
                        final whiteMove = widget.moveHistory[whiteIdx];
                        final blackMove = blackIdx < widget.moveHistory.length
                            ? widget.moveHistory[blackIdx]
                            : null;

                        final bool whiteSelected =
                            widget.activeMoveIndex == whiteIdx ||
                            (isLive &&
                                whiteIdx == widget.moveHistory.length - 1);
                        final bool blackSelected =
                            widget.activeMoveIndex == blackIdx ||
                            (isLive &&
                                blackIdx == widget.moveHistory.length - 1);

                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 26,
                                child: Text(
                                  '$moveNum.',
                                  style: const TextStyle(
                                    color: AppColors.ivoryMuted,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: _moveCell(
                                  label: whiteMove.san,
                                  isWhite: true,
                                  selected: whiteSelected,
                                  onTap: () => widget.onSelectMove(whiteIdx),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: blackMove == null
                                    ? const SizedBox()
                                    : _moveCell(
                                        label: blackMove.san,
                                        isWhite: false,
                                        selected: blackSelected,
                                        onTap: () =>
                                            widget.onSelectMove(blackIdx),
                                      ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ),
          const SizedBox(height: 8),
          if (widget.isGameOver)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.gold,
                  foregroundColor: AppColors.backgroundDark,
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: widget.onShowResult,
                icon: const Icon(Icons.emoji_events, size: 15),
                label: const Text(
                  'SHOW RESULT',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: InkWell(
                onTap: widget.onJumpToLive,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(
                    color: isLive
                        ? AppColors.gold.withAlpha(35)
                        : AppColors.gold,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.gold),
                  ),
                  child: Text(
                    isLive ? 'LIVE TURN' : 'JUMP TO LIVE ›|',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: isLive ? AppColors.gold : AppColors.backgroundDark,
                    ),
                  ),
                ),
              ),
            ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.surfaceCard,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  iconSize: 18,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 30,
                    minHeight: 30,
                  ),
                  icon: const Icon(Icons.first_page, color: AppColors.ivory),
                  tooltip: 'Start of Game',
                  onPressed: widget.moveHistory.isEmpty
                      ? null
                      : () => widget.onSelectMove(0),
                ),
                IconButton(
                  iconSize: 18,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 30,
                    minHeight: 30,
                  ),
                  icon: const Icon(Icons.chevron_left, color: AppColors.gold),
                  tooltip: 'Undo Move (Prev)',
                  onPressed: widget.moveHistory.isEmpty
                      ? null
                      : widget.onStepBack,
                ),
                IconButton(
                  iconSize: 18,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 30,
                    minHeight: 30,
                  ),
                  icon: const Icon(Icons.chevron_right, color: AppColors.gold),
                  tooltip: 'Redo Move (Next)',
                  onPressed: isLive ? null : widget.onStepForward,
                ),
                IconButton(
                  iconSize: 18,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 30,
                    minHeight: 30,
                  ),
                  icon: const Icon(Icons.refresh, color: AppColors.ivory),
                  tooltip: 'Reset Board',
                  onPressed: widget.onResetBoard,
                ),
                if (widget.onBackToHome != null)
                  IconButton(
                    iconSize: 18,
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 30,
                      minHeight: 30,
                    ),
                    icon: const Icon(
                      Icons.home_outlined,
                      color: AppColors.gold,
                    ),
                    tooltip: 'Back to Home',
                    onPressed: widget.onBackToHome,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _moveCell({
    required String label,
    required bool isWhite,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final Color bg = selected
        ? AppColors.gold
        : (isWhite ? AppColors.ivory : AppColors.surfaceCard);
    final Color fg = selected
        ? AppColors.backgroundDark
        : (isWhite ? Colors.black : AppColors.gold);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(5),
        ),
        child: Text(
          label,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: fg,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
