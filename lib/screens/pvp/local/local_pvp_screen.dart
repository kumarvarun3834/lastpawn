import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/engine/chess_board.dart';
import '../../../../core/engine/models/board_square.dart';
import '../../../../core/engine/models/chess_move.dart';
import '../../../../core/engine/models/game_status.dart';
import '../../../../core/engine/models/piece.dart';
import '../../../../core/theme/app_colors.dart';
import 'widgets/chess_board_widget.dart';
import 'widgets/move_history_strip.dart';
import 'widgets/pawn_promotion_dialog.dart';
import 'widgets/player_header_widget.dart';

class LocalPvPScreen extends StatefulWidget {
  final int initialTimeSeconds;
  final bool autoFlipBoard;

  const LocalPvPScreen({
    super.key,
    this.initialTimeSeconds = 600,
    this.autoFlipBoard = false,
  });

  @override
  State<LocalPvPScreen> createState() => _LocalPvPScreenState();
}

class _LocalPvPScreenState extends State<LocalPvPScreen> {
  late ChessBoard board;
  BoardSquare? selectedSquare;
  List<ChessMove> legalMovesForSelected = [];
  late bool autoFlipBoard;
  bool isFlipped = false;

  late int whiteTimeSeconds;
  late int blackTimeSeconds;
  Timer? gameTimer;
  bool isGameActive = false;
  GameStatus gameStatus = GameStatus.active;

  ChessMove? preMove;
  BoardSquare? preMoveSelectedSquare;
  List<ChessMove> preMoveLegalMoves = [];

  @override
  void initState() {
    super.initState();
    board = ChessBoard();
    autoFlipBoard = widget.autoFlipBoard;
    whiteTimeSeconds = widget.initialTimeSeconds;
    blackTimeSeconds = widget.initialTimeSeconds;
    _startTimer();
  }

  @override
  void dispose() {
    gameTimer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    gameTimer?.cancel();
    isGameActive = true;
    if (widget.initialTimeSeconds <= 0) return; // Untimed / No Limit mode

    gameTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!isGameActive || gameStatus != GameStatus.active) return;
      setState(() {
        if (board.currentTurn == PieceColor.white) {
          if (whiteTimeSeconds > 0) {
            whiteTimeSeconds--;
          } else {
            gameStatus = GameStatus.timeout;
            isGameActive = false;
            _showGameOverDialog('Time Out! Black Wins 🎉');
          }
        } else {
          if (blackTimeSeconds > 0) {
            blackTimeSeconds--;
          } else {
            gameStatus = GameStatus.timeout;
            isGameActive = false;
            _showGameOverDialog('Time Out! White Wins 🎉');
          }
        }
      });
    });
  }

  void _resetGame() {
    setState(() {
      board.reset();
      selectedSquare = null;
      legalMovesForSelected = [];
      preMove = null;
      preMoveSelectedSquare = null;
      preMoveLegalMoves = [];
      whiteTimeSeconds = widget.initialTimeSeconds;
      blackTimeSeconds = widget.initialTimeSeconds;
      isFlipped = false;
      gameStatus = GameStatus.active;
      isGameActive = true;
    });
    _startTimer();
  }

  void _onSquareTapped(BoardSquare square) async {
    if (gameStatus != GameStatus.active) return;

    final pieceAtSquare = board.getPiece(square);

    // 1. Regular turn move selection
    if (board.currentTurn == (pieceAtSquare?.color ?? board.currentTurn) ||
        selectedSquare != null) {
      if (pieceAtSquare != null && pieceAtSquare.color == board.currentTurn) {
        setState(() {
          selectedSquare = square;
          legalMovesForSelected = board.getLegalMoves(square);
          preMove = null;
          preMoveSelectedSquare = null;
          preMoveLegalMoves = [];
        });
        return;
      }

      if (selectedSquare != null) {
        final matchingMoves = legalMovesForSelected
            .where((m) => m.to == square)
            .toList();

        if (matchingMoves.isNotEmpty) {
          ChessMove move = matchingMoves.first;

          if (matchingMoves.length > 1 || move.promotion != null) {
            final PieceColor currentColor = board.currentTurn;
            final selectedType = await PawnPromotionDialog.show(
              context,
              currentColor,
            );
            if (selectedType == null) return;

            move = matchingMoves.firstWhere(
              (m) => m.promotion == selectedType,
              orElse: () => matchingMoves.first,
            );
          }

          setState(() {
            board.makeMove(move);
            selectedSquare = null;
            legalMovesForSelected = [];

            // Check and execute pre-move if scheduled
            _checkAndExecutePreMove();

            if (autoFlipBoard) {
              isFlipped = board.currentTurn == PieceColor.black;
            }

            final status = board.getGameStatus();
            if (status != GameStatus.active) {
              gameStatus = status;
              isGameActive = false;
              if (status == GameStatus.checkmate) {
                final winner = board.currentTurn == PieceColor.white
                    ? 'Black'
                    : 'White';
                _showGameOverDialog('Checkmate! $winner Wins 🏆');
              } else if (status == GameStatus.stalemate) {
                _showGameOverDialog('Stalemate! Game Draw 🤝');
              }
            }
          });
          return;
        }
      }
    }

    // 2. Pre-move scheduling (when it's opponent's turn)
    if (pieceAtSquare != null && pieceAtSquare.color != board.currentTurn) {
      setState(() {
        preMoveSelectedSquare = square;
        preMoveLegalMoves = board.getPseudoLegalMoves(square);
        selectedSquare = null;
        legalMovesForSelected = [];
      });
      return;
    }

    if (preMoveSelectedSquare != null) {
      final matchingPreMoves = preMoveLegalMoves
          .where((m) => m.to == square)
          .toList();

      if (matchingPreMoves.isNotEmpty) {
        setState(() {
          preMove = matchingPreMoves.first;
          preMoveSelectedSquare = null;
          preMoveLegalMoves = [];
        });
        debugPrint(
          '[PreMove] Pre-move scheduled successfully: ${preMove?.san}',
        );
        return;
      }
    }
  }

  void _checkAndExecutePreMove() {
    if (preMove == null) return;
    final legalMoves = board.getLegalMoves(preMove!.from);
    final validMove = legalMoves.any(
      (m) => m.from == preMove!.from && m.to == preMove!.to,
    );

    if (validMove) {
      final actualMove = legalMoves.firstWhere(
        (m) => m.from == preMove!.from && m.to == preMove!.to,
        orElse: () => preMove!,
      );
      board.makeMove(actualMove);
      debugPrint('[PreMove] Executed scheduled pre-move successfully');
    } else {
      debugPrint('[PreMove] Scheduled pre-move was illegal, discarded');
    }
    preMove = null;
  }

  void _showGameOverDialog(String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surfaceDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.gold, width: 2),
        ),
        title: const Text(
          'GAME OVER',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.gold,
            fontWeight: FontWeight.bold,
            letterSpacing: 2,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.emoji_events, color: AppColors.gold, size: 64),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.ivory,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Total Moves: ${board.moveHistory.length}',
              style: const TextStyle(color: AppColors.ivoryMuted, fontSize: 14),
            ),
          ],
        ),
        actionsAlignment: MainAxisAlignment.spaceAround,
        actions: [
          OutlinedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: const Text('Exit'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _resetGame();
            },
            child: const Text('Rematch'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWhiteTurn = board.currentTurn == PieceColor.white;
    final inCheck = board.isInCheck(board.currentTurn);

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 44,
        title: const Text(
          'LOCAL PASS & PLAY',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: AppColors.gold,
            letterSpacing: 1.2,
          ),
        ),
        backgroundColor: AppColors.surfaceDark,
        iconTheme: const IconThemeData(color: AppColors.gold, size: 20),
        actions: [
          IconButton(
            icon: Icon(
              autoFlipBoard ? Icons.autorenew : Icons.screen_rotation,
              color: autoFlipBoard ? AppColors.gold : AppColors.ivoryMuted,
            ),
            tooltip: 'Auto-flip Board on Turn',
            onPressed: () {
              setState(() {
                autoFlipBoard = !autoFlipBoard;
              });
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Reset Board',
            onPressed: _resetGame,
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWideScreen = constraints.maxWidth >= 800;

            if (isWideScreen) {
              // Web / Desktop / Tablet Side-by-Side Responsive Layout
              return Row(
                children: [
                  // Left Side: Chessboard & Player Headers
                  Expanded(
                    flex: 3,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          PlayerHeaderWidget(
                            color: isFlipped
                                ? PieceColor.white
                                : PieceColor.black,
                            timeSeconds: isFlipped
                                ? whiteTimeSeconds
                                : blackTimeSeconds,
                            isActive: isFlipped ? isWhiteTurn : !isWhiteTurn,
                            capturedPieces: isFlipped
                                ? board.capturedBlackPieces
                                : board.capturedWhitePieces,
                          ),
                          const SizedBox(height: 12),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 520),
                            child: ChessBoardWidget(
                              board: board,
                              selectedSquare: selectedSquare,
                              legalMovesForSelected: legalMovesForSelected,
                              isFlipped: isFlipped,
                              inCheck: inCheck,
                              onSquareTapped: _onSquareTapped,
                            ),
                          ),
                          const SizedBox(height: 12),
                          PlayerHeaderWidget(
                            color: isFlipped
                                ? PieceColor.black
                                : PieceColor.white,
                            timeSeconds: isFlipped
                                ? blackTimeSeconds
                                : whiteTimeSeconds,
                            isActive: isFlipped ? !isWhiteTurn : isWhiteTurn,
                            capturedPieces: isFlipped
                                ? board.capturedWhitePieces
                                : board.capturedBlackPieces,
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Right Side: Sidebar Panel with Controls & Move Log
                  Expanded(
                    flex: 2,
                    child: Container(
                      margin: const EdgeInsets.all(16.0),
                      padding: const EdgeInsets.all(20.0),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceDark,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.gold.withAlpha(60)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'MATCH PANEL',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.gold,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: isWhiteTurn
                                      ? AppColors.ivory
                                      : AppColors.surfaceCard,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: AppColors.gold),
                                ),
                                child: Text(
                                  isWhiteTurn ? 'White Turn' : 'Black Turn',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: isWhiteTurn
                                        ? Colors.black
                                        : AppColors.gold,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 16),
                          const Divider(color: Colors.white12),
                          const SizedBox(height: 12),

                          const Text(
                            'MOVE HISTORY',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppColors.ivoryMuted,
                              letterSpacing: 1.0,
                            ),
                          ),

                          const SizedBox(height: 8),

                          // Scrollable Vertical Move History Table
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppColors.backgroundDark,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: ListView.builder(
                                itemCount: (board.moveHistory.length + 1) ~/ 2,
                                itemBuilder: (context, index) {
                                  final moveNum = index + 1;
                                  final whiteMove =
                                      board.moveHistory[index * 2].san;
                                  final blackMove =
                                      (index * 2 + 1 < board.moveHistory.length)
                                      ? board.moveHistory[index * 2 + 1].san
                                      : '';

                                  return Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 4.0,
                                      horizontal: 8.0,
                                    ),
                                    child: Row(
                                      children: [
                                        SizedBox(
                                          width: 32,
                                          child: Text(
                                            '$moveNum.',
                                            style: const TextStyle(
                                              color: AppColors.gold,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          child: Text(
                                            whiteMove,
                                            style: const TextStyle(
                                              color: AppColors.ivory,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          child: Text(
                                            blackMove,
                                            style: const TextStyle(
                                              color: AppColors.ivory,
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

                          const SizedBox(height: 16),

                          // Action Controls
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    setState(() {
                                      isFlipped = !isFlipped;
                                    });
                                  },
                                  icon: const Icon(Icons.flip_camera_android),
                                  label: const Text('Flip Board'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: _resetGame,
                                  icon: const Icon(Icons.replay),
                                  label: const Text('Restart'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            }

            // Mobile Portrait Layout
            return Column(
              children: [
                PlayerHeaderWidget(
                  color: isFlipped ? PieceColor.white : PieceColor.black,
                  timeSeconds: isFlipped ? whiteTimeSeconds : blackTimeSeconds,
                  isActive: isFlipped ? isWhiteTurn : !isWhiteTurn,
                  capturedPieces: isFlipped
                      ? board.capturedBlackPieces
                      : board.capturedWhitePieces,
                ),
                const Spacer(),
                ChessBoardWidget(
                  board: board,
                  selectedSquare: selectedSquare,
                  legalMovesForSelected: legalMovesForSelected,
                  isFlipped: isFlipped,
                  inCheck: inCheck,
                  onSquareTapped: _onSquareTapped,
                ),
                const Spacer(),
                PlayerHeaderWidget(
                  color: isFlipped ? PieceColor.black : PieceColor.white,
                  timeSeconds: isFlipped ? blackTimeSeconds : whiteTimeSeconds,
                  isActive: isFlipped ? !isWhiteTurn : isWhiteTurn,
                  capturedPieces: isFlipped
                      ? board.capturedWhitePieces
                      : board.capturedBlackPieces,
                ),
                const SizedBox(height: 8),
                MoveHistoryStrip(moveHistory: board.moveHistory),
              ],
            );
          },
        ),
      ),
    );
  }
}
