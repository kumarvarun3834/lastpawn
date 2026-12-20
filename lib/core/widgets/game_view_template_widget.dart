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
      child: Column(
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
          ),

          // Middle 1:1 Chessboard with Game Over Overlay
          Expanded(
            child: Stack(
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
                          style: TextStyle(
                            color: AppColors.ivoryMuted,
                            fontSize: 12,
                          ),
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
                                side: const BorderSide(
                                  color: AppColors.ivoryMuted,
                                ),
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
            ),
          ),

          // Move History Ticker & Stepper Controls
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
          ),
        ],
      ),
    );
  }
}
