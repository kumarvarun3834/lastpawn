import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/engine/chess_board.dart';
import '../../../../core/engine/models/board_square.dart';
import '../../../../core/engine/models/chess_move.dart';
import '../../../../core/engine/models/game_status.dart';
import '../../../../core/engine/models/piece.dart';
import '../../../../core/services/firebase_helper.dart';
import '../../../../core/services/pvp_socket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/game_view_template_widget.dart';
import '../local/widgets/pawn_promotion_dialog.dart';

class OnlinePvPScreen extends StatefulWidget {
  final int initialTimeSeconds;
  final PieceColor? preferredColor;
  final bool isRated;

  const OnlinePvPScreen({
    super.key,
    this.initialTimeSeconds = 600,
    this.preferredColor,
    this.isRated = true,
  });

  @override
  State<OnlinePvPScreen> createState() => _OnlinePvPScreenState();
}

class _OnlinePvPScreenState extends State<OnlinePvPScreen> {
  final PvPSocketService _socketService = PvPSocketService();
  final TextEditingController _joinCodeController = TextEditingController();
  final TextEditingController _nameController = TextEditingController(
    text: 'Player',
  );

  late ChessBoard board;
  BoardSquare? selectedSquare;
  List<ChessMove> legalMovesForSelected = [];

  // Room State
  String? roomId;
  PieceColor? myColor;
  String opponentName = 'Opponent';
  bool isInLobby = true;
  bool isWaitingForOpponent = false;

  // Timers
  late int whiteTimeSeconds;
  late int blackTimeSeconds;
  Timer? gameTimer;
  bool isGameActive = false;
  int _viewingMoveIndex = -1;
  bool _hideGameOverOverlay = false;

  final List<StreamSubscription> _subscriptions = [];

  @override
  void initState() {
    super.initState();
    board = ChessBoard();
    whiteTimeSeconds = widget.initialTimeSeconds;
    blackTimeSeconds = widget.initialTimeSeconds;
    _socketService.connect();
    _listenToEvents();
  }

  void _listenToEvents() {
    _subscriptions.add(
      _socketService.onRoomCreated.listen((data) {
        setState(() {
          roomId = data['roomId'];
          myColor = PieceColor.white;
          isWaitingForOpponent = true;
        });
      }),
    );

    _subscriptions.add(
      _socketService.onRoomJoined.listen((data) {
        setState(() {
          roomId = data['roomId'];
          myColor = PieceColor.black;
          opponentName = data['opponentName'] ?? 'Host';
        });
      }),
    );

    _subscriptions.add(
      _socketService.onMatchStarted.listen((data) {
        setState(() {
          isInLobby = false;
          isWaitingForOpponent = false;
          isGameActive = true;
          if (myColor == PieceColor.white) {
            opponentName = data['blackPlayer'] ?? 'Black Player';
          } else {
            opponentName = data['whitePlayer'] ?? 'White Player';
          }
        });
        _startTimer();
      }),
    );

    _subscriptions.add(
      _socketService.onMoveRelayed.listen((data) {
        if (!mounted) return;
        final fen = data['fen'];
        final uci = data['uci'];
        final san = data['san'];
        if (fen is String) {
          final currentKey = board.toFen().trim().split(' ').take(2).join(' ');
          final incomingKey = fen.trim().split(' ').take(2).join(' ');
          if (currentKey == incomingKey) {
            return;
          }
          setState(() {
            final applied =
                uci is String &&
                board.makeMoveFromUci(
                  uci,
                  sanOverride: san is String ? san : null,
                );
            if (!applied) {
              board.loadFen(fen);
            }
            selectedSquare = null;
            legalMovesForSelected = [];
          });
        }
      }),
    );

    _subscriptions.add(
      _socketService.onInvalidMove.listen((data) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(data['message'] ?? 'Invalid move rejected by server'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }),
    );

    _subscriptions.add(
      _socketService.onMatchEnded.listen((data) {
        if (!mounted || !isGameActive) return;
        isGameActive = false;
        gameTimer?.cancel();
        final finalFen = data['finalFen'];
        if (finalFen is String) {
          final currentKey = board.toFen().trim().split(' ').take(2).join(' ');
          final incomingKey = finalFen.trim().split(' ').take(2).join(' ');
          if (currentKey != incomingKey) {
            setState(() {
              board.loadFen(finalFen);
              selectedSquare = null;
              legalMovesForSelected = [];
            });
          }
        }
        final winner = data['winner'];
        final reason = data['reason'];
        final myCode = myColor == PieceColor.white ? 'W' : 'B';
        final suffix = reason == 'resignation' ? ' (Resignation)' : '';
        final message = winner == myCode
            ? 'Victory! You Won$suffix 🎉'
            : (winner == null
                  ? 'Game Over: Draw'
                  : 'Defeat! Opponent Won$suffix');
        _showGameOverDialog(message);
      }),
    );

    _subscriptions.add(
      _socketService.onOpponentDisconnected.listen((data) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Opponent disconnected! Waiting 30s grace period...'),
            backgroundColor: AppColors.warning,
          ),
        );
      }),
    );

    _subscriptions.add(
      _socketService.onError.listen((data) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(data['message'] ?? 'An error occurred'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }),
    );
  }

  void _startTimer() {
    gameTimer?.cancel();
    if (widget.initialTimeSeconds <= 0) return; // Untimed / No Limit mode

    gameTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!isGameActive) return;
      setState(() {
        if (board.currentTurn == PieceColor.white) {
          if (whiteTimeSeconds > 0) whiteTimeSeconds--;
        } else {
          if (blackTimeSeconds > 0) blackTimeSeconds--;
        }
      });
    });
  }

  @override
  void dispose() {
    gameTimer?.cancel();
    for (var sub in _subscriptions) {
      sub.cancel();
    }
    _socketService.dispose();
    _joinCodeController.dispose();
    _nameController.dispose();
    super.dispose();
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
    if (!isGameActive || board.currentTurn != myColor) return;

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
            myColor ?? PieceColor.white,
          );
          if (selectedType == null) return;

          move = matchingMoves.firstWhere(
            (m) => m.promotion == selectedType,
            orElse: () => matchingMoves.first,
          );
        }

        final san = move.san;
        board.makeMove(move);

        // Send move to backend WebSocket
        if (roomId != null) {
          _socketService.sendMove(
            roomId: roomId!,
            san: san,
            uci: move.toUci(),
            fen: board.toFen(),
          );
        }

        setState(() {
          selectedSquare = null;
          legalMovesForSelected = [];
        });
        return;
      }
    }

    if (pieceAtSquare != null && pieceAtSquare.color == myColor) {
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
              Navigator.pop(context);
            },
            child: const Text(
              'Back to Dashboard',
              style: TextStyle(color: AppColors.gold),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isInLobby) {
      return Scaffold(
        appBar: AppBar(
          toolbarHeight: 44,
          title: const Text(
            'ONLINE PVP LOBBY',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppColors.gold,
              letterSpacing: 1.2,
            ),
          ),
          backgroundColor: AppColors.surfaceDark,
          iconTheme: const IconThemeData(color: AppColors.gold, size: 20),
        ),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 450),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.surfaceCard,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.gold.withAlpha(60)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.public, size: 56, color: AppColors.gold),
                  const SizedBox(height: 12),
                  const Text(
                    'ONLINE MULTIPLAYER',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: AppColors.gold,
                    ),
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _nameController,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'Your Display Name',
                      labelStyle: const TextStyle(color: AppColors.ivoryMuted),
                      prefixIcon: const Icon(
                        Icons.person,
                        color: AppColors.gold,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: AppColors.gold.withAlpha(80),
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppColors.gold),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (isWaitingForOpponent && roomId != null) ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceDark,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.gold),
                      ),
                      child: Column(
                        children: [
                          const Text(
                            'ROOM CODE CREATED',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.ivoryMuted,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SelectableText(
                                roomId!,
                                style: const TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.gold,
                                  letterSpacing: 2,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.copy,
                                  color: AppColors.gold,
                                ),
                                onPressed: () {
                                  Clipboard.setData(
                                    ClipboardData(text: roomId!),
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Room code copied!'),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.gold,
                                ),
                              ),
                              SizedBox(width: 12),
                              Text(
                                'Waiting for opponent to join...',
                                style: TextStyle(color: AppColors.ivoryMuted),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.gold,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.add),
                      label: const Text(
                        'CREATE ROOM CODE',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      onPressed: () async {
                        final idToken = await FirebaseHelper().getIdToken();
                        final minutes = widget.initialTimeSeconds ~/ 60;
                        final tc = widget.initialTimeSeconds > 0
                            ? '$minutes+0'
                            : 'Untimed';
                        _socketService.createRoom(
                          displayName: _nameController.text.trim(),
                          timeControl: tc,
                          idToken: idToken,
                        );
                      },
                    ),
                    const SizedBox(height: 20),
                    const Row(
                      children: [
                        Expanded(child: Divider(color: AppColors.ivoryMuted)),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            'OR JOIN GAME',
                            style: TextStyle(
                              color: AppColors.ivoryMuted,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        Expanded(child: Divider(color: AppColors.ivoryMuted)),
                      ],
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _joinCodeController,
                      style: const TextStyle(
                        color: Colors.white,
                        letterSpacing: 1.5,
                      ),
                      textCapitalization: TextCapitalization.characters,
                      decoration: InputDecoration(
                        hintText: 'PAWN-123456',
                        hintStyle: TextStyle(
                          color: AppColors.ivoryMuted.withAlpha(100),
                        ),
                        labelText: 'Enter 6-Digit Room Code',
                        labelStyle: const TextStyle(
                          color: AppColors.ivoryMuted,
                        ),
                        prefixIcon: const Icon(
                          Icons.vpn_key,
                          color: AppColors.gold,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: AppColors.gold.withAlpha(80),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppColors.gold),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.gold,
                        side: const BorderSide(color: AppColors.gold),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.login),
                      label: const Text(
                        'JOIN ROOM',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      onPressed: () async {
                        final code = _joinCodeController.text
                            .trim()
                            .toUpperCase();
                        if (code.isNotEmpty) {
                          final idToken = await FirebaseHelper().getIdToken();
                          _socketService.joinRoom(
                            roomCode: code,
                            displayName: _nameController.text.trim(),
                            idToken: idToken,
                          );
                        }
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    final bool isFlipped = (myColor == PieceColor.black);
    final GameStatus status = board.getGameStatus();
    final bool isGameOver = !isGameActive || status != GameStatus.active;
    final bool opponentWon =
        status == GameStatus.checkmate && board.currentTurn == myColor;
    final bool playerWon =
        status == GameStatus.checkmate && board.currentTurn != myColor;

    final activeBoard = _viewingMoveIndex == -1
        ? board
        : board.getBoardAtMoveIndex(_viewingMoveIndex);

    final gameTemplate = GameViewTemplateWidget(
      board: board,
      selectedSquare: selectedSquare,
      legalMovesForSelected: legalMovesForSelected,
      isFlipped: isFlipped,
      activeMoveIndex: _viewingMoveIndex,
      topPlayerName: opponentName,
      bottomPlayerName: 'You',
      topTimeSeconds: isFlipped ? whiteTimeSeconds : blackTimeSeconds,
      bottomTimeSeconds: isFlipped ? blackTimeSeconds : whiteTimeSeconds,
      topIsActive:
          activeBoard.currentTurn ==
          (isFlipped ? PieceColor.white : PieceColor.black),
      bottomIsActive:
          activeBoard.currentTurn ==
          (isFlipped ? PieceColor.black : PieceColor.white),
      topCapturedPieces: isFlipped
          ? activeBoard.capturedWhitePieces
          : activeBoard.capturedBlackPieces,
      bottomCapturedPieces: isFlipped
          ? activeBoard.capturedBlackPieces
          : activeBoard.capturedWhitePieces,
      topIsWinner: opponentWon,
      topIsLoser: playerWon,
      bottomIsWinner: playerWon,
      bottomIsLoser: opponentWon,
      isGameOver: isGameOver,
      gameOverTitle: playerWon
          ? 'VICTORY! YOU WON 🎉'
          : (opponentWon ? 'DEFEAT! OPPONENT WON 🏆' : 'GAME OVER: DRAW 🤝'),
      hideGameOverOverlay: _hideGameOverOverlay,
      onSquareTapped: _onSquareTapped,
      onSelectMove: _onSelectMoveIndex,
      onStepBack: _onStepBack,
      onStepForward: _onStepForward,
      onJumpToLive: _onJumpToLive,
      onResetBoard: () => Navigator.pop(context),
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
          'ONLINE PVP ($roomId)',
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
          IconButton(
            iconSize: 20,
            icon: const Icon(Icons.flag, color: Colors.redAccent),
            tooltip: 'Resign Match',
            onPressed: () => _showGameOverDialog('Resigned match'),
          ),
        ],
      ),
      body: SafeArea(child: gameTemplate),
    );
  }
}
