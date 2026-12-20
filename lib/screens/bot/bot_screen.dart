import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/engine/chess_board.dart';
import '../../core/engine/models/board_square.dart';
import '../../core/engine/models/chess_move.dart';
import '../../core/engine/models/game_status.dart';
import '../../core/engine/models/piece.dart';
import '../../core/services/chess_api_service.dart';
import '../../core/services/firebase_helper.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/game_view_template_widget.dart';
import '../pvp/local/widgets/pawn_promotion_dialog.dart';
import 'bot_roster_screen.dart';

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
  bool _isEngineInitializing = false;
  bool isGameActive = true;

  static const Duration _openingBotDelay = Duration(milliseconds: 900);

  late int playerTimeSeconds;
  late int botTimeSeconds;
  Timer? gameTimer;
  int _viewingMoveIndex = -1;
  bool _hideGameOverOverlay = false;
  bool _matchRecorded = false;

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
      _isEngineInitializing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _triggerBotMove(isOpening: true);
      });
    }
  }

  void _startTimer() {
    gameTimer?.cancel();
    if (widget.initialTimeSeconds <= 0) return; // Untimed / No Limit mode

    gameTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!isGameActive || _isEngineInitializing || board.moveHistory.isEmpty) {
        return;
      }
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

  void _resetGame() {
    setState(() {
      board.reset();
      selectedSquare = null;
      legalMovesForSelected = [];
      playerTimeSeconds = widget.initialTimeSeconds;
      botTimeSeconds = widget.initialTimeSeconds;
      isGameActive = true;
      _isEngineInitializing = playerColor == PieceColor.black;
      _viewingMoveIndex = -1;
      _hideGameOverOverlay = false;
      _matchRecorded = false;
    });
    _startTimer();
    if (playerColor == PieceColor.black) {
      _triggerBotMove(isOpening: true);
    }
  }

  void _onStepBack() {
    if (board.moveHistory.isEmpty) return;
    setState(() {
      if (_viewingMoveIndex == -1) {
        _viewingMoveIndex = board.moveHistory.length - 2;
      } else if (_viewingMoveIndex > 0) {
        _viewingMoveIndex--;
      }
      selectedSquare = null;
      legalMovesForSelected = [];
    });
  }

  void _onStepForward() {
    if (_viewingMoveIndex == -1) return;
    setState(() {
      if (_viewingMoveIndex < board.moveHistory.length - 1) {
        _viewingMoveIndex++;
      } else {
        _viewingMoveIndex = -1;
      }
      selectedSquare = null;
      legalMovesForSelected = [];
    });
  }

  void _onJumpToLive() {
    setState(() {
      _viewingMoveIndex = -1;
      selectedSquare = null;
      legalMovesForSelected = [];
    });
  }

  void _onSelectMoveIndex(int index) {
    setState(() {
      if (index >= board.moveHistory.length - 1) {
        _viewingMoveIndex = -1;
      } else {
        _viewingMoveIndex = index;
      }
      selectedSquare = null;
      legalMovesForSelected = [];
    });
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
          setState(() {
            isGameActive = false;
            _hideGameOverOverlay = false;
          });
          _recordCompletedMatch(status);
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

  Future<void> _triggerBotMove({bool isOpening = false}) async {
    setState(() {
      isThinking = true;
      if (isOpening) _isEngineInitializing = true;
    });

    final currentFen = board.toFen();
    final stopwatch = Stopwatch()..start();
    final result = await _apiService.getBotMove(
      fen: currentFen,
      difficulty: difficulty,
      botId: widget.botId,
    );
    stopwatch.stop();

    if (isOpening) {
      final remaining = _openingBotDelay - stopwatch.elapsed;
      if (remaining > Duration.zero) {
        await Future.delayed(remaining);
      }
    }

    if (!mounted) return;

    setState(() {
      isThinking = false;
      if (isOpening) _isEngineInitializing = false;
    });

    if (result.containsKey('san')) {
      final updatedFen = result['fen'] as String?;
      final uci = result['bestMove'] as String?;
      final san = result['san'] as String?;
      setState(() {
        final applied =
            uci != null && board.makeMoveFromUci(uci, sanOverride: san);
        if (!applied && updatedFen != null) {
          board.loadFen(updatedFen);
        }
      });

      final status = board.getGameStatus();
      if (status == GameStatus.checkmate ||
          result['isCheckmate'] == true ||
          status == GameStatus.stalemate ||
          result['isDraw'] == true) {
        setState(() {
          isGameActive = false;
          _hideGameOverOverlay = false;
        });
        _recordCompletedMatch(status, apiResult: result);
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

  Future<void> _recordCompletedMatch(
    GameStatus status, {
    Map<String, dynamic>? apiResult,
  }) async {
    if (_matchRecorded) return;
    _matchRecorded = true;

    final firebase = FirebaseHelper();
    final idToken = await firebase.getIdToken();
    if (idToken == null) return;

    final botColor = playerColor == PieceColor.white
        ? PieceColor.black
        : PieceColor.white;
    final bool isCheckmate =
        status == GameStatus.checkmate || apiResult?['isCheckmate'] == true;
    final String winner;
    if (isCheckmate) {
      winner = board.currentTurn == PieceColor.white ? 'black' : 'white';
    } else {
      winner = 'draw';
    }
    final String reason = isCheckmate ? 'checkmate' : 'draw';
    final botProfile = BotRosterScreen.findBotById(widget.botId);
    final String opponentName =
        (botProfile?['name'] as String?) ??
        (widget.botId != null ? '${widget.botId!.toUpperCase()} Bot' : 'Bot');
    final int opponentElo =
        (botProfile?['elo'] as int?) ??
        (difficulty == 'hard' ? 1800 : (difficulty == 'easy' ? 800 : 1200));

    final pgnBuffer = StringBuffer();
    final moves = <Map<String, dynamic>>[];
    for (int i = 0; i < board.moveHistory.length; i++) {
      final mv = board.moveHistory[i];
      if (i % 2 == 0) {
        if (pgnBuffer.isNotEmpty) pgnBuffer.write(' ');
        pgnBuffer.write('${(i ~/ 2) + 1}. ${mv.san}');
      } else {
        pgnBuffer.write(' ${mv.san}');
      }
      moves.add({'san': mv.san, 'uci': mv.toUci()});
    }

    final tc = widget.initialTimeSeconds > 0
        ? '${widget.initialTimeSeconds ~/ 60}+0 Bot'
        : 'Untimed Bot';
    final playerName =
        firebase.currentUser?.displayName?.trim().isNotEmpty == true
        ? firebase.currentUser!.displayName!.trim()
        : (firebase.currentUser?.email?.split('@').first ?? 'Player');

    await _apiService.recordMatch(
      idToken: idToken,
      playerColor: botColor == PieceColor.black ? 'white' : 'black',
      winner: winner,
      reason: reason,
      timeControl: tc,
      finalFen: board.toFen(),
      pgn: pgnBuffer.toString(),
      moves: moves,
      playerName: playerName,
      opponentName: opponentName,
      opponentElo: opponentElo,
    );
  }

  @override
  Widget build(BuildContext context) {
    final PieceColor botColor = playerColor == PieceColor.white
        ? PieceColor.black
        : PieceColor.white;
    final bool isFlipped = playerColor == PieceColor.black;

    final GameStatus status = board.getGameStatus();
    final bool isGameOver = !isGameActive || status != GameStatus.active;
    final bool botWon =
        status == GameStatus.checkmate && board.currentTurn == playerColor;
    final bool playerWon =
        status == GameStatus.checkmate && board.currentTurn == botColor;
    final String botNameLabel = widget.botId != null
        ? widget.botId!.toUpperCase()
        : 'BOT';

    final activeBoard = _viewingMoveIndex == -1
        ? board
        : board.getBoardAtMoveIndex(_viewingMoveIndex);

    final gameTemplate = GameViewTemplateWidget(
      board: board,
      selectedSquare: selectedSquare,
      legalMovesForSelected: legalMovesForSelected,
      isFlipped: isFlipped,
      activeMoveIndex: _viewingMoveIndex,
      topPlayerName: '$botNameLabel BOT',
      bottomPlayerName: 'Player',
      topTimeSeconds: botTimeSeconds,
      bottomTimeSeconds: playerTimeSeconds,
      topIsActive: activeBoard.currentTurn == botColor,
      bottomIsActive: activeBoard.currentTurn == playerColor,
      topCapturedPieces: botColor == PieceColor.white
          ? activeBoard.capturedWhitePieces
          : activeBoard.capturedBlackPieces,
      bottomCapturedPieces: playerColor == PieceColor.white
          ? activeBoard.capturedWhitePieces
          : activeBoard.capturedBlackPieces,
      topIsWinner: botWon,
      topIsLoser: playerWon,
      bottomIsWinner: playerWon,
      bottomIsLoser: botWon,
      isGameOver: isGameOver,
      gameOverTitle: playerWon
          ? 'VICTORY! YOU CHECKMATED $botNameLabel 🎉'
          : (botWon
                ? 'DEFEAT! $botNameLabel CHECKMATED YOU 🏆'
                : 'GAME OVER: DRAW 🤝'),
      hideGameOverOverlay: _hideGameOverOverlay,
      onSquareTapped: _onSquareTapped,
      onSelectMove: _onSelectMoveIndex,
      onStepBack: _onStepBack,
      onStepForward: _onStepForward,
      onJumpToLive: _onJumpToLive,
      onResetBoard: _resetGame,
      onToggleGameOverOverlay: () {
        setState(() {
          _hideGameOverOverlay = !_hideGameOverOverlay;
        });
      },
      onBackToHome: () => Navigator.of(context).popUntil((r) => r.isFirst),
    );

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 44,
        title: Text(
          'VS $botNameLabel BOT',
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: AppColors.gold,
            letterSpacing: 1.2,
          ),
        ),
        backgroundColor: AppColors.surfaceDark,
        iconTheme: const IconThemeData(color: AppColors.gold, size: 20),
      ),
      body: SafeArea(
        child: Stack(
          children: [
            gameTemplate,
            if (_isEngineInitializing)
              const Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: LinearProgressIndicator(
                  minHeight: 2,
                  color: AppColors.gold,
                  backgroundColor: Colors.transparent,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
