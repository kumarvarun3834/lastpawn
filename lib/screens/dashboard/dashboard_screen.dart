import 'package:material_ui/material_ui.dart';

import '../../core/engine/chess_board.dart';
import '../../core/engine/models/board_square.dart';
import '../../core/engine/models/chess_move.dart';
import '../../core/engine/models/game_status.dart';
import '../../core/engine/models/piece.dart';
import '../../core/providers/navigation_state_provider.dart';
import '../../core/services/chess_api_service.dart';
import '../../core/services/firebase_helper.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_logo.dart';
import '../../core/widgets/game_view_template_widget.dart';
import '../../core/widgets/match_control_panel_widget.dart';
import '../auth/widgets/auth_prompt_dialog.dart';
import '../bot/bot_roster_screen.dart';
import '../learn/learn_tab_screen.dart';
import '../profile/profile_tab_screen.dart';
import '../pvp/online/online_pvp_screen.dart';
import '../settings/settings_screen.dart';
import '../stats/stats_tab_screen.dart';
import 'widgets/color_selection_animation_dialog.dart';
import 'widgets/desktop_right_panel.dart';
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
  final ChessApiService _apiService = ChessApiService();
  late ChessBoard _previewBoard;
  BoardSquare? _selectedSquare;
  List<ChessMove> _legalMoves = [];
  int _viewingMoveIndex = -1; // -1 means live current turn
  bool _hideGameOverOverlay = false;
  bool _isBotCalculating = false;
  bool _activeMatchRecorded = false;

  // Quick Play Inline State (Rendered Directly on Screen)
  int _quickPlayMinutes = 5;
  String _quickPlaySide = 'random';

  @override
  void initState() {
    super.initState();
    _previewBoard = ChessBoard();
  }

  void _triggerActiveBotMove() async {
    final navProvider = NavigationStateProvider();
    if (!navProvider.isMatchRunning ||
        navProvider.activeMatchMode != GameModeType.bot) {
      return;
    }

    final botColor = navProvider.activeMatchPlayerColor == PieceColor.white
        ? PieceColor.black
        : PieceColor.white;

    if (_previewBoard.currentTurn != botColor) return;

    setState(() => _isBotCalculating = true);
    final currentFen = _previewBoard.toFen();
    final result = await _apiService.getBotMove(
      fen: currentFen,
      botId: navProvider.activeMatchBotId,
    );

    if (!mounted) return;
    setState(() => _isBotCalculating = false);

    if (result.containsKey('san')) {
      final updatedFen = result['fen'] as String?;
      final uci = result['bestMove'] as String?;
      final san = result['san'] as String?;
      setState(() {
        final applied =
            uci != null && _previewBoard.makeMoveFromUci(uci, sanOverride: san);
        if (!applied && updatedFen != null) {
          _previewBoard.loadFen(updatedFen);
        }
      });

      final status = _previewBoard.getGameStatus();
      if (status == GameStatus.checkmate ||
          result['isCheckmate'] == true ||
          status == GameStatus.stalemate ||
          result['isDraw'] == true) {
        _recordActiveBotMatch(status, apiResult: result);
      }
    }
  }

  Future<void> _recordActiveBotMatch(
    GameStatus status, {
    Map<String, dynamic>? apiResult,
  }) async {
    if (_activeMatchRecorded) return;
    final navProvider = NavigationStateProvider();
    if (!navProvider.isMatchRunning ||
        navProvider.activeMatchMode != GameModeType.bot) {
      return;
    }
    _activeMatchRecorded = true;

    final firebase = FirebaseHelper();
    final idToken = await firebase.getIdToken();
    if (idToken == null) return;

    final isCheckmate =
        status == GameStatus.checkmate || apiResult?['isCheckmate'] == true;
    final winner = isCheckmate
        ? (_previewBoard.currentTurn == PieceColor.white ? 'black' : 'white')
        : 'draw';
    final reason = isCheckmate ? 'checkmate' : 'draw';
    final botId = navProvider.activeMatchBotId;
    final botProfile = BotRosterScreen.findBotById(botId);
    final opponentName =
        (botProfile?['name'] as String?) ??
        (botId != null ? '${botId.toUpperCase()} Bot' : 'Bot');
    final opponentElo = (botProfile?['elo'] as int?) ?? 1200;

    final pgnBuffer = StringBuffer();
    final moves = <Map<String, dynamic>>[];
    for (int i = 0; i < _previewBoard.moveHistory.length; i++) {
      final mv = _previewBoard.moveHistory[i];
      if (i % 2 == 0) {
        if (pgnBuffer.isNotEmpty) pgnBuffer.write(' ');
        pgnBuffer.write('${(i ~/ 2) + 1}. ${mv.san}');
      } else {
        pgnBuffer.write(' ${mv.san}');
      }
      moves.add({'san': mv.san, 'uci': mv.toUci()});
    }

    final playerColor = navProvider.activeMatchPlayerColor == PieceColor.black
        ? 'black'
        : 'white';
    final timeSeconds = navProvider.activeMatchTimeSeconds;
    final tc = timeSeconds > 0 ? '${timeSeconds ~/ 60}+0 Bot' : 'Untimed Bot';
    final playerName =
        firebase.currentUser?.displayName?.trim().isNotEmpty == true
        ? firebase.currentUser!.displayName!.trim()
        : (firebase.currentUser?.email?.split('@').first ?? 'Player');

    await _apiService.recordMatch(
      idToken: idToken,
      playerColor: playerColor,
      winner: winner,
      reason: reason,
      timeControl: tc,
      finalFen: _previewBoard.toFen(),
      pgn: pgnBuffer.toString(),
      moves: moves,
      playerName: playerName,
      opponentName: opponentName,
      opponentElo: opponentElo,
    );
  }

  void _resetPreviewBoard() {
    setState(() {
      _previewBoard.reset();
      _selectedSquare = null;
      _legalMoves = [];
      _viewingMoveIndex = -1;
      _hideGameOverOverlay = false;
      _activeMatchRecorded = false;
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

        final navProvider = NavigationStateProvider();
        if (navProvider.isMatchRunning &&
            navProvider.activeMatchMode == GameModeType.bot) {
          final status = _previewBoard.getGameStatus();
          if (status == GameStatus.checkmate ||
              status == GameStatus.stalemate) {
            _recordActiveBotMatch(status);
          } else {
            _triggerActiveBotMove();
          }
        }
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
    final bool isDesktop = MediaQuery.of(context).size.width >= 1000;

    return Scaffold(
      appBar: isDesktop
          ? null
          : AppBar(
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

              final navProvider = NavigationStateProvider();
              final bool isMatch = navProvider.isMatchRunning;
              final String topName = isMatch
                  ? (navProvider.activeMatchBotId != null
                        ? '${navProvider.activeMatchBotId!.toUpperCase()} BOT'
                        : 'Opponent')
                  : 'Black Player';
              final String bottomName = isMatch ? 'Player 1' : 'White Player';
              final int timeSecs = isMatch
                  ? navProvider.activeMatchTimeSeconds
                  : 0;

              return Row(
                children: [
                  // Left Side: Template Game Board View
                  Expanded(
                    flex: 1,
                    child: GameViewTemplateWidget(
                      board: _previewBoard,
                      selectedSquare: _selectedSquare,
                      legalMovesForSelected: _legalMoves,
                      activeMoveIndex: _viewingMoveIndex,
                      topPlayerName: topName,
                      bottomPlayerName: bottomName,
                      topTimeSeconds: timeSecs,
                      bottomTimeSeconds: timeSecs,
                      topIsActive: activeBoard.currentTurn == PieceColor.black,
                      bottomIsActive:
                          activeBoard.currentTurn == PieceColor.white,
                      topCapturedPieces: activeBoard.capturedWhitePieces,
                      bottomCapturedPieces: activeBoard.capturedBlackPieces,
                      topIsWinner: blackWon,
                      topIsLoser: whiteWon,
                      bottomIsWinner: whiteWon,
                      bottomIsLoser: blackWon,
                      isGameOver: isCheckmate || isStalemate,
                      gameOverTitle: isCheckmate
                          ? 'CHECKMATE! $winnerName WINS 🏆'
                          : 'STALEMATE! DRAW 🤝',
                      hideGameOverOverlay: _hideGameOverOverlay,
                      showSideMoveLogWhenWide: false,
                      showBottomMoveTicker: !isMatch,
                      onSquareTapped: _onPreviewSquareTapped,
                      onSelectMove: _onSelectMoveIndex,
                      onStepBack: _onStepBack,
                      onStepForward: _onStepForward,
                      onJumpToLive: _onJumpToLive,
                      onResetBoard: _resetPreviewBoard,
                      onToggleGameOverOverlay: () {
                        setState(() {
                          _hideGameOverOverlay = !_hideGameOverOverlay;
                        });
                      },
                      onBackToHome: isMatch
                          ? () {
                              navProvider.endMatch();
                              _resetPreviewBoard();
                            }
                          : null,
                    ),
                  ),
                  const VerticalDivider(
                    thickness: 1,
                    width: 1,
                    color: AppColors.surfaceCard,
                  ),
                  // Right Side: Match Control Panel (during active gameplay) OR Options Menu (during setup/navigation)
                  Expanded(
                    flex: 1,
                    child: ListenableBuilder(
                      listenable: NavigationStateProvider(),
                      builder: (context, _) {
                        final provider = NavigationStateProvider();

                        if (provider.isMatchRunning) {
                          final String botName =
                              provider.activeMatchBotId != null
                              ? '${provider.activeMatchBotId!.toUpperCase()} BOT'
                              : 'Opponent';

                          return MatchControlPanelWidget(
                            opponentName: botName,
                            opponentElo: 1400,
                            statusQuote: _isBotCalculating
                                ? '$botName is calculating...'
                                : 'Match in progress. Stay focused!',
                            moveHistory: _previewBoard.moveHistory,
                            activeMoveIndex: _viewingMoveIndex,
                            isGameOver: isCheckmate || isStalemate,
                            resultTitle: isCheckmate
                                ? '$winnerName WINS 🏆'
                                : (isStalemate ? 'DRAW 🤝' : null),
                            onSelectMove: _onSelectMoveIndex,
                            onStepBack: _onStepBack,
                            onStepForward: _onStepForward,
                            onJumpToLive: _onJumpToLive,
                            onEndMatch: () {
                              provider.endMatch();
                              _resetPreviewBoard();
                            },
                          );
                        }

                        switch (provider.currentRoute) {
                          case DashboardPanelRoute.botRoster:
                            return BotRosterScreen(
                              isEmbedded: true,
                              onClose: () => provider.navigateToHome(),
                            );
                          case DashboardPanelRoute.gameSetup:
                            return GameSetupModal(
                              mode: provider.selectedMode,
                              initialBotId: provider.selectedBotId,
                              isEmbedded: true,
                              onClose: () {
                                if (provider.selectedBotId != null) {
                                  provider.navigateToBotRoster();
                                } else {
                                  provider.navigateToHome();
                                }
                              },
                            );
                          case DashboardPanelRoute.learn:
                            return LearnTabScreen(
                              onOpenDrawer: widget.onOpenDrawer,
                              isEmbedded: true,
                            );
                          case DashboardPanelRoute.stats:
                            return StatsTabScreen(
                              onOpenDrawer: widget.onOpenDrawer,
                              isEmbedded: true,
                            );
                          case DashboardPanelRoute.profile:
                            return ProfileTabScreen(
                              onOpenDrawer: widget.onOpenDrawer,
                              isEmbedded: true,
                            );
                          case DashboardPanelRoute.settings:
                            return const SettingsScreen(isEmbedded: true);
                          case DashboardPanelRoute.home:
                            return DesktopRightPanel(
                              quickPlayMinutes: _quickPlayMinutes,
                              quickPlaySide: _quickPlaySide,
                              onMinutesChanged: (mins) =>
                                  setState(() => _quickPlayMinutes = mins),
                              onSideChanged: (side) =>
                                  setState(() => _quickPlaySide = side),
                              onStartQuickMatch: _startQuickMatch,
                              onPlayComputer: () => _openPlayComputer(true),
                              onPlayOnline: () => _openPlayOnline(true),
                              onPlayLocal: () => _openPlayLocal(true),
                            );
                        }
                      },
                    ),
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

  void _openPlayComputer(bool isWideScreen) {
    if (FirebaseHelper().isAnonymous) {
      AuthPromptDialog.show(context, 'Stockfish AI Computer');
      return;
    }
    if (isWideScreen) {
      NavigationStateProvider().navigateToBotRoster();
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const BotRosterScreen()),
      );
    }
  }

  void _openPlayOnline(bool isWideScreen) {
    if (FirebaseHelper().isAnonymous) {
      AuthPromptDialog.show(context, 'Online Multiplayer');
      return;
    }
    if (isWideScreen) {
      NavigationStateProvider().openGameSetup(GameModeType.online);
    } else {
      GameSetupModal.show(context, GameModeType.online);
    }
  }

  void _openPlayLocal(bool isWideScreen) {
    if (isWideScreen) {
      NavigationStateProvider().openGameSetup(GameModeType.local);
    } else {
      GameSetupModal.show(context, GameModeType.local);
    }
  }

  Widget _buildGameModes(BuildContext context, bool isWideScreen) {
    var playVsBot = GameModeCard(
      title: 'Play Computer',
      subtitle: '28 Character Bots (10-2800+ Elo)',
      icon: Icons.smart_toy_outlined,
      layout: GameModeCardLayout.standard,
      onTap: () => _openPlayComputer(isWideScreen),
    );

    var onlineMultiplayer = GameModeCard(
      title: 'Play Online',
      subtitle: 'Matchmaking & rooms',
      icon: Icons.public,
      layout: GameModeCardLayout.standard,
      onTap: () => _openPlayOnline(isWideScreen),
    );

    var passAndPlay = GameModeCard(
      title: 'Local Play',
      subtitle: 'Pass & Play 1v1',
      icon: Icons.people_outline,
      layout: GameModeCardLayout.standard,
      onTap: () => _openPlayLocal(isWideScreen),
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
