import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/engine/chess_board.dart';
import '../../core/engine/models/board_square.dart';
import '../../core/engine/models/chess_move.dart';
import '../../core/engine/models/game_status.dart';
import '../../core/engine/models/piece.dart';
import '../../core/services/chess_api_service.dart';
import '../../core/theme/app_colors.dart';
import '../pvp/local/widgets/chess_board_widget.dart';
import '../pvp/local/widgets/move_history_strip.dart';
import '../pvp/local/widgets/pawn_promotion_dialog.dart';
import '../pvp/local/widgets/player_header_widget.dart';

class BotScreen extends StatefulWidget {
  final int initialTimeSeconds;
  final String difficulty;
  final String? botId;
  final PieceColor playerColor;

  const BotScreen({
    super.key,
    this.initialTimeSeconds = 600,
    this.difficulty = 'medium',
    this.botId,
    this.playerColor = PieceColor.white,
  });

  @override
  State<BotScreen> createState() => _BotScreenState();
}

class _BotScreenState extends State<BotScreen> {
  final ChessApiService _apiService = ChessApiService();
  late ChessBoard board;
  BoardSquare? selectedSquare;
  List<ChessMove> legalMovesForSelected = [];

  late String difficulty;
  late PieceColor playerColor;
  bool isThinking = false;
  bool isGameActive = true;

  late int playerTimeSeconds;
  late int botTimeSeconds;
  Timer? gameTimer;

  @override
  void initState() {
    super.initState();
    board = ChessBoard();
    difficulty = widget.difficulty;
    playerColor = widget.playerColor;
    playerTimeSeconds = widget.initialTimeSeconds;
    botTimeSeconds = widget.initialTimeSeconds;
    _startTimer();

    if (playerColor == PieceColor.black) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _triggerBotMove();
      });
    }
  }

  void _startTimer() {
    gameTimer?.cancel();
    if (widget.initialTimeSeconds <= 0) return; // Untimed / No Limit mode

    gameTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!isGameActive) return;
      setState(() {
        if (board.currentTurn == playerColor) {
          if (playerTimeSeconds > 0) playerTimeSeconds--;
        } else {
          if (botTimeSeconds > 0) botTimeSeconds--;
        }
      });
    });
  }

  @override
  void dispose() {
    gameTimer?.cancel();
    super.dispose();
  }

  void _onSquareTapped(BoardSquare square) async {
    if (!isGameActive || isThinking || board.currentTurn != playerColor) {
      return;
    }

    final pieceAtSquare = board.getPiece(square);

    if (selectedSquare != null) {
      final matchingMoves = legalMovesForSelected
          .where((m) => m.to == square)
          .toList();

      if (matchingMoves.isNotEmpty) {
        ChessMove move = matchingMoves.first;

        if (matchingMoves.length > 1 || move.promotion != null) {
          final selectedType = await PawnPromotionDialog.show(
            context,
            playerColor,
          );
          if (selectedType == null) return;

          move = matchingMoves.firstWhere(
            (m) => m.promotion == selectedType,
            orElse: () => matchingMoves.first,
          );
        }

        board.makeMove(move);
        setState(() {
          selectedSquare = null;
          legalMovesForSelected = [];
        });

        final status = board.getGameStatus();
        if (status == GameStatus.checkmate || status == GameStatus.stalemate) {
          isGameActive = false;
          _showGameOverDialog(
            status == GameStatus.checkmate
                ? 'Victory! You Checkmated the Bot 🎉'
                : 'Draw',
          );
          return;
        }

        // Trigger Bot move from Stockfish API
        _triggerBotMove();
        return;
      }
    }

    if (pieceAtSquare != null && pieceAtSquare.color == playerColor) {
      setState(() {
        selectedSquare = square;
        legalMovesForSelected = board.getLegalMoves(square);
      });
    } else {
      setState(() {
        selectedSquare = null;
        legalMovesForSelected = [];
      });
    }
  }

  Future<void> _triggerBotMove() async {
    setState(() => isThinking = true);

    final currentFen = board.toFen();
    final result = await _apiService.getBotMove(
      fen: currentFen,
      difficulty: difficulty,
      botId: widget.botId,
    );

    if (!mounted) return;

    setState(() => isThinking = false);

    if (result.containsKey('san')) {
      final updatedFen = result['fen'];
      if (updatedFen != null) {
        setState(() {
          board.loadFen(updatedFen);
        });
      }

      final status = board.getGameStatus();
      if (status == GameStatus.checkmate || result['isCheckmate'] == true) {
        isGameActive = false;
        _showGameOverDialog('Defeat! Checkmated by Bot 🏆');
        return;
      } else if (status == GameStatus.stalemate || result['isDraw'] == true) {
        isGameActive = false;
        _showGameOverDialog('Game Over: Draw 🤝');
        return;
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result['message'] ?? 'Failed to receive bot move'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  void _showGameOverDialog(String title) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surfaceCard,
        title: Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.gold,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                board.reset();
                selectedSquare = null;
                legalMovesForSelected = [];
                isGameActive = true;
                playerTimeSeconds = widget.initialTimeSeconds;
                botTimeSeconds = widget.initialTimeSeconds;
              });
              if (playerColor == PieceColor.black) {
                _triggerBotMove();
              }
            },
            child: const Text(
              'Play Again',
              style: TextStyle(color: AppColors.gold),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final PieceColor botColor = playerColor == PieceColor.white
        ? PieceColor.black
        : PieceColor.white;
    final bool isFlipped = playerColor == PieceColor.black;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 44,
        title: Text(
          widget.botId != null
              ? 'VS ${widget.botId!.toUpperCase()} BOT'
              : 'VS STOCKFISH BOT',
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: AppColors.gold,
            letterSpacing: 1.2,
          ),
        ),
        backgroundColor: AppColors.surfaceDark,
        iconTheme: const IconThemeData(color: AppColors.gold, size: 20),
        actions: [
          DropdownButton<String>(
            value: difficulty,
            dropdownColor: AppColors.surfaceCard,
            underline: const SizedBox(),
            icon: const Icon(Icons.tune, color: AppColors.gold),
            items: const [
              DropdownMenuItem(
                value: 'easy',
                child: Text(
                  'EASY (800)',
                  style: TextStyle(color: AppColors.gold),
                ),
              ),
              DropdownMenuItem(
                value: 'medium',
                child: Text(
                  'MEDIUM (1400)',
                  style: TextStyle(color: AppColors.gold),
                ),
              ),
              DropdownMenuItem(
                value: 'hard',
                child: Text(
                  'HARD (2000)',
                  style: TextStyle(color: AppColors.gold),
                ),
              ),
              DropdownMenuItem(
                value: 'grandmaster',
                child: Text(
                  'GM (2800+)',
                  style: TextStyle(color: AppColors.gold),
                ),
              ),
            ],
            onChanged: (val) {
              if (val != null) setState(() => difficulty = val);
            },
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWideScreen = constraints.maxWidth >= 800;

            final botHeader = PlayerHeaderWidget(
              color: botColor,
              timeSeconds: botTimeSeconds,
              isActive: board.currentTurn == botColor,
              capturedPieces: botColor == PieceColor.white
                  ? board.capturedWhitePieces
                  : board.capturedBlackPieces,
            );

            final playerHeader = PlayerHeaderWidget(
              color: playerColor,
              timeSeconds: playerTimeSeconds,
              isActive: board.currentTurn == playerColor,
              capturedPieces: playerColor == PieceColor.white
                  ? board.capturedWhitePieces
                  : board.capturedBlackPieces,
            );

            final boardWidget = Stack(
              children: [
                ChessBoardWidget(
                  board: board,
                  selectedSquare: selectedSquare,
                  legalMovesForSelected: legalMovesForSelected,
                  isFlipped: isFlipped,
                  inCheck: board.isInCheck(board.currentTurn),
                  onSquareTapped: _onSquareTapped,
                ),
                if (isThinking)
                  Container(
                    color: Colors.black45,
                    child: const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(color: AppColors.gold),
                          SizedBox(height: 12),
                          Text(
                            'Stockfish is calculating...',
                            style: TextStyle(
                              color: AppColors.gold,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );

            if (isWideScreen) {
              return Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 540),
                          child: boardWidget,
                        ),
                      ),
                    ),
                  ),
                  const VerticalDivider(
                    thickness: 1,
                    width: 1,
                    color: AppColors.surfaceCard,
                  ),
                  Expanded(
                    flex: 2,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          botHeader,
                          const SizedBox(height: 16),
                          playerHeader,
                          const SizedBox(height: 16),
                          Expanded(
                            child: SingleChildScrollView(
                              child: MoveHistoryStrip(
                                moveHistory: board.moveHistory,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            }

            return Column(
              children: [
                botHeader,
                Expanded(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: 1.0,
                      child: Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: boardWidget,
                      ),
                    ),
                  ),
                ),
                playerHeader,
                MoveHistoryStrip(moveHistory: board.moveHistory),
              ],
            );
          },
        ),
      ),
    );
  }
}
