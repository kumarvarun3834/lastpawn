import 'package:material_ui/material_ui.dart';

import '../../core/engine/models/piece.dart';
import '../../screens/dashboard/widgets/game_setup_modal.dart';

enum DashboardPanelRoute {
  home,
  botRoster,
  gameSetup,
  learn,
  puzzles,
  stats,
  recentMatches,
  friends,
  profile,
  settings,
}

class NavigationStateProvider extends ChangeNotifier {
  static final NavigationStateProvider _instance =
      NavigationStateProvider._internal();
  factory NavigationStateProvider() => _instance;
  NavigationStateProvider._internal();

  DashboardPanelRoute _currentRoute = DashboardPanelRoute.home;
  GameModeType _selectedMode = GameModeType.bot;
  String? _selectedBotId;
  int _activeNavIndex = 0;

  // Active Match State for Left-Side Gaming Board
  bool _isMatchRunning = false;
  GameModeType _activeMatchMode = GameModeType.local;
  String? _activeMatchBotId;
  int _activeMatchTimeSeconds = 600;
  PieceColor _activeMatchPlayerColor = PieceColor.white;
  int _matchStartCount = 0;

  DashboardPanelRoute get currentRoute => _currentRoute;
  GameModeType get selectedMode => _selectedMode;
  String? get selectedBotId => _selectedBotId;
  int get activeNavIndex => _activeNavIndex;

  bool get isMatchRunning => _isMatchRunning;
  GameModeType get activeMatchMode => _activeMatchMode;
  String? get activeMatchBotId => _activeMatchBotId;
  int get activeMatchTimeSeconds => _activeMatchTimeSeconds;
  PieceColor get activeMatchPlayerColor => _activeMatchPlayerColor;
  int get matchStartCount => _matchStartCount;

  void startMatch({
    required GameModeType mode,
    String? botId,
    int timeSeconds = 600,
    PieceColor playerColor = PieceColor.white,
  }) {
    _activeMatchMode = mode;
    _activeMatchBotId = botId;
    _activeMatchTimeSeconds = timeSeconds;
    _activeMatchPlayerColor = playerColor;
    _isMatchRunning = true;
    _matchStartCount++;
    _currentRoute = DashboardPanelRoute.home;
    notifyListeners();
  }

  void endMatch() {
    _isMatchRunning = false;
    _activeMatchBotId = null;
    notifyListeners();
  }

  void selectNavTab(int index) {
    _activeNavIndex = index;
    switch (index) {
      case 0:
        _currentRoute = DashboardPanelRoute.home;
        break;
      case 1:
        _currentRoute = DashboardPanelRoute.learn;
        break;
      case 2:
        _currentRoute = DashboardPanelRoute.stats;
        break;
      case 3:
        _currentRoute = DashboardPanelRoute.profile;
        break;
      case 4:
        _currentRoute = DashboardPanelRoute.settings;
        break;
      case 5:
        _currentRoute = DashboardPanelRoute.recentMatches;
        break;
      case 6:
        _currentRoute = DashboardPanelRoute.puzzles;
        break;
      case 7:
        _currentRoute = DashboardPanelRoute.friends;
        break;
      default:
        _currentRoute = DashboardPanelRoute.home;
    }
    notifyListeners();
  }

  void navigateToHome() {
    _activeNavIndex = 0;
    _currentRoute = DashboardPanelRoute.home;
    _selectedBotId = null;
    notifyListeners();
  }

  void navigateToBotRoster() {
    _activeNavIndex = 0;
    _currentRoute = DashboardPanelRoute.botRoster;
    notifyListeners();
  }

  void selectBotForGame(String botId) {
    _activeNavIndex = 0;
    _selectedBotId = botId;
    _selectedMode = GameModeType.bot;
    _currentRoute = DashboardPanelRoute.gameSetup;
    notifyListeners();
  }

  void openGameSetup(GameModeType mode) {
    _activeNavIndex = 0;
    _selectedMode = mode;
    _selectedBotId = null;
    _currentRoute = DashboardPanelRoute.gameSetup;
    notifyListeners();
  }
}
