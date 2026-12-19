import 'package:material_ui/material_ui.dart';

import '../../core/engine/chess_board.dart';
import '../../core/engine/models/board_square.dart';
import '../../core/engine/models/chess_move.dart';
import '../../core/engine/models/game_status.dart';
import '../../core/engine/models/piece.dart';
import '../../core/services/firebase_helper.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_logo.dart';
import '../auth/widgets/auth_prompt_dialog.dart';
import '../bot/bot_roster_screen.dart';
import '../pvp/local/widgets/chess_board_widget.dart';
import '../pvp/local/widgets/move_history_ticker_widget.dart';
import '../pvp/local/widgets/player_header_widget.dart';
import '../pvp/online/online_pvp_screen.dart';
import 'widgets/color_selection_animation_dialog.dart';
import 'widgets/game_mode_card.dart';
import 'widgets/game_setup_modal.dart';
import 'widgets/quick_access_section.dart';
import 'widgets/recent_matches_section.dart';

class DashboardScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;

  const DashboardScreen({super.key, this.onOpenDrawer});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late ChessBoard _previewBoard;
  BoardSquare? _selectedSquare;
  List<ChessMove> _legalMoves = [];
  int _viewingMoveIndex = -1; // -1 means live current turn
  bool _hideGameOverOverlay = false;
  bool _showBotRoster = false;

  // Quick Play Inline State (Rendered Directly on Screen)
  int _quickPlayMinutes = 5;
  String _quickPlaySide = 'random';

  @override
  void initState() {
    super.initState();
    _previewBoard = ChessBoard();
  }

  void _resetPreviewBoard() {
    setState(() {
      _previewBoard.reset();
      _selectedSquare = null;
      _legalMoves = [];
      _viewingMoveIndex = -1;
      _hideGameOverOverlay = false;
    });
  }

  void _onPreviewSquareTapped(BoardSquare square) {
    if (_viewingMoveIndex != -1) {
      setState(() => _viewingMoveIndex = -1);
    }

    final piece = _previewBoard.getPiece(square);
    if (_selectedSquare != null) {
      final matchingMove = _legalMoves.firstWhere(
        (m) => m.to == square,
        orElse: () => ChessMove(
          from: const BoardSquare(-1, -1),
          to: const BoardSquare(-1, -1),
          piece: const Piece(type: PieceType.pawn, color: PieceColor.white),
          san: '',
        ),
      );
      if (matchingMove.from.isValid) {
        setState(() {
          _previewBoard.makeMove(matchingMove);
          _selectedSquare = null;
          _legalMoves = [];
          _viewingMoveIndex = -1;
          _hideGameOverOverlay = false;
        });
        return;
      }
    }
    if (piece != null && piece.color == _previewBoard.currentTurn) {
      setState(() {
        _selectedSquare = square;
        _legalMoves = _previewBoard.getLegalMoves(square);
      });
    } else {
      setState(() {
        _selectedSquare = null;
        _legalMoves = [];
      });
    }
  }

  void _onStepBack() {
    if (_previewBoard.moveHistory.isEmpty) return;
    setState(() {
      if (_viewingMoveIndex == -1) {
        _viewingMoveIndex = _previewBoard.moveHistory.length - 2;
      } else if (_viewingMoveIndex > 0) {
        _viewingMoveIndex--;
      }
      _selectedSquare = null;
      _legalMoves = [];
    });
  }

  void _onStepForward() {
    if (_viewingMoveIndex == -1) return;
    setState(() {
      if (_viewingMoveIndex < _previewBoard.moveHistory.length - 1) {
        _viewingMoveIndex++;
      } else {
        _viewingMoveIndex = -1;
      }
      _selectedSquare = null;
      _legalMoves = [];
    });
  }

  void _onJumpToLive() {
    setState(() {
      _viewingMoveIndex = -1;
      _selectedSquare = null;
      _legalMoves = [];
    });
  }

  void _onSelectMoveIndex(int index) {
    setState(() {
      if (index >= _previewBoard.moveHistory.length - 1) {
        _viewingMoveIndex = -1;
      } else {
        _viewingMoveIndex = index;
      }
      _selectedSquare = null;
      _legalMoves = [];
    });
  }

  Widget _inlineSideChoiceChip(String label, String value) {
    final isSelected = _quickPlaySide == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      selectedColor: AppColors.gold,
      backgroundColor: AppColors.backgroundDark,
      visualDensity: VisualDensity.compact,
      labelStyle: TextStyle(
        fontSize: 11,
        color: isSelected ? AppColors.backgroundDark : AppColors.ivory,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
      ),
      onSelected: (val) {
        if (val) setState(() => _quickPlaySide = value);
      },
    );
  }

  void _startQuickMatch() {
    if (FirebaseHelper().isAnonymous) {
      AuthPromptDialog.show(context, 'Quick Play Online');
      return;
    }

    PieceColor? preferredColor;
    if (_quickPlaySide == 'white') {
      preferredColor = PieceColor.white;
    } else if (_quickPlaySide == 'black') {
      preferredColor = PieceColor.black;
    }

    ColorSelectionAnimationDialog.show(context, _quickPlaySide, () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => OnlinePvPScreen(
            initialTimeSeconds: _quickPlayMinutes * 60,
            preferredColor: preferredColor,
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 44,
        leading: IconButton(
          iconSize: 20,
          icon: const Icon(Icons.menu, color: AppColors.gold),
          onPressed: () {
            debugPrint('[DEV CLICK] Hamburger menu clicked in Dashboard');
            widget.onOpenDrawer?.call();
          },
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            AppLogo(size: 24, showBorder: false),
            SizedBox(width: 8),
            Text(
              'LAST PAWN',
              style: TextStyle(
                color: AppColors.gold,
                fontWeight: FontWeight.bold,
                fontSize: 14,
                letterSpacing: 1.2,
              ),
            ),
          ],
        ),
        backgroundColor: AppColors.surfaceDark,
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final double width = constraints.maxWidth;
            final bool isWideScreen = width >= 750;
            final bool isSmall = width < 600;

            final dashboardContent = SingleChildScrollView(
              padding: EdgeInsets.all(isSmall ? 16.0 : 24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Quick Play Direct Render Card
                  Card(
                    color: AppColors.surfaceCard,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: const BorderSide(color: AppColors.gold, width: 1.2),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16.0,
                        vertical: 12.0,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.flash_on,
                                color: AppColors.gold,
                                size: 20,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'QUICK PLAY',
                                style: TextStyle(
                                  color: AppColors.gold,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Divider(
                            color: AppColors.backgroundDark,
                            height: 12,
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'TIMER TEMPLATE',
                            style: TextStyle(
                              color: AppColors.gold,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.0,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            alignment: WrapAlignment.center,
                            children: [1, 3, 5, 10, 15, 30, 0].map((mins) {
                              final isSelected = _quickPlayMinutes == mins;
                              final label = mins == 0
                                  ? '∞ No Limit'
                                  : '$mins min';
                              return ChoiceChip(
                                label: Text(label),
                                selected: isSelected,
                                selectedColor: AppColors.gold,
                                backgroundColor: AppColors.backgroundDark,
                                visualDensity: VisualDensity.compact,
                                labelStyle: TextStyle(
                                  fontSize: 11,
                                  color: isSelected
                                      ? AppColors.backgroundDark
                                      : AppColors.ivory,
                                  fontWeight: isSelected
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                                onSelected: (val) {
                                  if (val) {
                                    setState(() => _quickPlayMinutes = mins);
                                  }
                                },
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'SIDE COLOUR',
                            style: TextStyle(
                              color: AppColors.gold,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.0,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            alignment: WrapAlignment.center,
                            children: [
                              _inlineSideChoiceChip('White', 'white'),
                              _inlineSideChoiceChip('Random', 'random'),
                              _inlineSideChoiceChip('Black', 'black'),
                            ],
                          ),
                          const SizedBox(height: 14),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.gold,
                              foregroundColor: AppColors.backgroundDark,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: _startQuickMatch,
                            child: const Text(
                              'START QUICK MATCH',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                letterSpacing: 1.1,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 28),

                  const Text(
                    'GAME MODES',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppColors.gold,
                      letterSpacing: 1.5,
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Game Modes: List View (Computer, Online, Local Play)
                  _buildGameModes(context, isWideScreen),

                  const SizedBox(height: 32),

                  // Additional Sections
                  if (width >= 600) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Expanded(child: QuickAccessSection()),
                        const SizedBox(width: 24),
                        const Expanded(child: RecentMatchesSection()),
                      ],
                    ),
                  ] else ...[
                    const QuickAccessSection(),
                    const SizedBox(height: 24),
                    const RecentMatchesSection(),
                  ],
                ],
              ),
            );

            if (isWideScreen) {
              final previewStatus = _previewBoard.getGameStatus();
              final isCheckmate = previewStatus == GameStatus.checkmate;
              final isStalemate = previewStatus == GameStatus.stalemate;
              final bool blackWon =
                  isCheckmate && _previewBoard.currentTurn == PieceColor.white;
              final bool whiteWon =
                  isCheckmate && _previewBoard.currentTurn == PieceColor.black;
              final String winnerName = blackWon
                  ? 'BLACK'
                  : (whiteWon ? 'WHITE' : '');

              final activeBoard = _viewingMoveIndex == -1
                  ? _previewBoard
                  : _previewBoard.getBoardAtMoveIndex(_viewingMoveIndex);

              return Row(
                children: [
                  // Left Side: Top/Bottom Player Bars + 1:1 Chess Board + Move History Ticker
                  Expanded(
                    flex: 1,
                    child: Container(
                      color: AppColors.backgroundDark,
                      child: Column(
                        children: [
                          // Top Player Bar (Black) - Untimed Pass & Play
                          PlayerHeaderWidget(
                            color: PieceColor.black,
                            playerName: 'Black Player',
                            timeSeconds: 0,
                            isActive:
                                activeBoard.currentTurn == PieceColor.black,
                            capturedPieces: activeBoard.capturedWhitePieces,
                            isWinner: blackWon,
                            isLoser: whiteWon,
                          ),
                          Expanded(
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Center(
                                  child: AspectRatio(
                                    aspectRatio: 1.0,
                                    child: ChessBoardWidget(
                                      board: activeBoard,
                                      selectedSquare: _selectedSquare,
                                      legalMovesForSelected: _legalMoves,
                                      isFlipped: false,
                                      inCheck: activeBoard.isInCheck(
                                        activeBoard.currentTurn,
                                      ),
                                      onSquareTapped: _onPreviewSquareTapped,
                                    ),
                                  ),
                                ),
                                // Board-Constrained Game Over Overlay Card (Constrained strictly to left board)
                                if ((isCheckmate || isStalemate) &&
                                    !_hideGameOverOverlay)
                                  Container(
                                    margin: const EdgeInsets.all(20),
                                    padding: const EdgeInsets.all(20),
                                    decoration: BoxDecoration(
                                      color: AppColors.surfaceDark.withAlpha(
                                        245,
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: AppColors.gold,
                                        width: 2,
                                      ),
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
                                          isCheckmate
                                              ? 'Checkmate! $winnerName Wins 🏆'
                                              : 'Stalemate! Draw 🤝',
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            color: AppColors.gold,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 18,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        const Text(
                                          'Game over! Would you like to view the board, reset, or start a match?',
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
                                                foregroundColor:
                                                    AppColors.ivory,
                                                side: const BorderSide(
                                                  color: AppColors.ivoryMuted,
                                                ),
                                              ),
                                              icon: const Icon(
                                                Icons.visibility,
                                                size: 16,
                                              ),
                                              label: const Text(
                                                'View Board',
                                                style: TextStyle(fontSize: 12),
                                              ),
                                              onPressed: () {
                                                setState(() {
                                                  _hideGameOverOverlay = true;
                                                });
                                              },
                                            ),
                                            TextButton.icon(
                                              style: TextButton.styleFrom(
                                                foregroundColor:
                                                    AppColors.ivory,
                                              ),
                                              icon: const Icon(
                                                Icons.refresh,
                                                size: 16,
                                              ),
                                              label: const Text(
                                                'Reset',
                                                style: TextStyle(fontSize: 12),
                                              ),
                                              onPressed: _resetPreviewBoard,
                                            ),
                                            ElevatedButton.icon(
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: AppColors.gold,
                                                foregroundColor:
                                                    AppColors.backgroundDark,
                                              ),
                                              icon: const Icon(
                                                Icons.flash_on,
                                                size: 16,
                                              ),
                                              label: const Text(
                                                'Quick Match',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 12,
                                                ),
                                              ),
                                              onPressed: _startQuickMatch,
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
                            moveHistory: _previewBoard.moveHistory,
                            activeMoveIndex: _viewingMoveIndex,
                            onSelectMove: _onSelectMoveIndex,
                            onStepBack: _onStepBack,
                            onStepForward: _onStepForward,
                            onJumpToLive: _onJumpToLive,
                            onResetBoard: _resetPreviewBoard,
                            isGameOver: isCheckmate || isStalemate,
                            onShowResult: () {
                              setState(() {
                                _hideGameOverOverlay = false;
                              });
                            },
                          ),
                          // Bottom Player Bar (White) - Untimed Pass & Play
                          PlayerHeaderWidget(
                            color: PieceColor.white,
                            playerName: 'White Player',
                            timeSeconds: 0,
                            isActive:
                                activeBoard.currentTurn == PieceColor.white,
                            capturedPieces: activeBoard.capturedBlackPieces,
                            isWinner: whiteWon,
                            isLoser: blackWon,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const VerticalDivider(
                    thickness: 1,
                    width: 1,
                    color: AppColors.surfaceCard,
                  ),
                  // Right Side: Embedded Bot Roster or Dashboard Home Screen
                  Expanded(
                    flex: 1,
                    child: _showBotRoster
                        ? BotRosterScreen(
                            isEmbedded: true,
                            onClose: () {
                              setState(() => _showBotRoster = false);
                            },
                          )
                        : dashboardContent,
                  ),
                ],
              );
            }

            return dashboardContent;
          },
        ),
      ),
    );
  }

  Widget _buildGameModes(BuildContext context, bool isWideScreen) {
    var playVsBot = GameModeCard(
      title: 'Play Computer',
      subtitle: '28 Character Bots (10-2800+ Elo)',
      icon: Icons.smart_toy_outlined,
      layout: GameModeCardLayout.standard,
      onTap: () {
        if (FirebaseHelper().isAnonymous) {
          AuthPromptDialog.show(context, 'Stockfish AI Computer');
        } else {
          if (isWideScreen) {
            setState(() => _showBotRoster = true);
          } else {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const BotRosterScreen()),
            );
          }
        }
      },
    );

    var onlineMultiplayer = GameModeCard(
      title: 'Play Online',
      subtitle: 'Matchmaking & rooms',
      icon: Icons.public,
      layout: GameModeCardLayout.standard,
      onTap: () {
        if (FirebaseHelper().isAnonymous) {
          AuthPromptDialog.show(context, 'Online Multiplayer');
        } else {
          GameSetupModal.show(context, GameModeType.online);
        }
      },
    );

    var passAndPlay = GameModeCard(
      title: 'Local Play',
      subtitle: 'Pass & Play 1v1',
      icon: Icons.people_outline,
      layout: GameModeCardLayout.standard,
      onTap: () {
        GameSetupModal.show(context, GameModeType.local);
      },
    );

    return Column(
      children: [
        playVsBot,
        const SizedBox(height: 12),
        onlineMultiplayer,
        const SizedBox(height: 12),
        passAndPlay,
      ],
    );
  }
}
