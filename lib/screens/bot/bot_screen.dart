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
import '../pvp/local/widgets/player_header_widget.dart';

class BotScreen extends StatefulWidget {
  const BotScreen({super.key});

  @override
  State<BotScreen> createState() => _BotScreenState();
}

class _BotScreenState extends State<BotScreen> {
  final ChessApiService _apiService = ChessApiService();
  late ChessBoard board;
  BoardSquare? selectedSquare;
  List<ChessMove> legalMovesForSelected = [];

  String difficulty = 'medium';
  bool isThinking = false;
  bool isGameActive = true;

  int playerTimeSeconds = 600;
  int botTimeSeconds = 600;
  Timer? gameTimer;

  @override
  void initState() {
    super.initState();
    board = ChessBoard();
    _startTimer();
  }

  void _startTimer() {
    gameTimer?.cancel();
    gameTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!isGameActive) return;
      setState(() {
        if (board.currentTurn == PieceColor.white) {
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

  void _onSquareTapped(BoardSquare square) {
    if (!isGameActive || isThinking || board.currentTurn != PieceColor.white) {
      return;
    }

    final pieceAtSquare = board.getPiece(square);

    if (selectedSquare != null) {
      final dummyMove = ChessMove(
        from: const BoardSquare(0, 0),
        to: const BoardSquare(0, 0),
        piece: const Piece(type: PieceType.pawn, color: PieceColor.white),
        san: '',
      );

      final matchingMove = legalMovesForSelected.firstWhere(
        (m) => m.to == square,
        orElse: () => dummyMove,
      );

      if (matchingMove != dummyMove) {
        board.makeMove(matchingMove);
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

    if (pieceAtSquare != null && pieceAtSquare.color == PieceColor.white) {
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

      if (result['isCheckmate'] == true) {
        isGameActive = false;
        _showGameOverDialog('Defeat! Stockfish Checkmated You');
      } else if (result['isDraw'] == true) {
        isGameActive = false;
        _showGameOverDialog('Game Over: Draw');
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
                playerTimeSeconds = 600;
                botTimeSeconds = 600;
              });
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('VS STOCKFISH BOT'),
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
        child: Column(
          children: [
            PlayerHeaderWidget(
              color: PieceColor.black,
              timeSeconds: botTimeSeconds,
              isActive: board.currentTurn == PieceColor.black,
              capturedPieces: board.capturedBlackPieces,
            ),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1.0,
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Stack(
                      children: [
                        ChessBoardWidget(
                          board: board,
                          selectedSquare: selectedSquare,
                          legalMovesForSelected: legalMovesForSelected,
                          isFlipped: false,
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
                                  CircularProgressIndicator(
                                    color: AppColors.gold,
                                  ),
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
                    ),
                  ),
                ),
              ),
            ),
            PlayerHeaderWidget(
              color: PieceColor.white,
              timeSeconds: playerTimeSeconds,
              isActive: board.currentTurn == PieceColor.white,
              capturedPieces: board.capturedWhitePieces,
            ),
            MoveHistoryStrip(moveHistory: board.moveHistory),
          ],
        ),
      ),
    );
  }
}
