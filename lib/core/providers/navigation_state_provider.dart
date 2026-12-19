import 'package:material_ui/material_ui.dart';

import '../../screens/dashboard/widgets/game_setup_modal.dart';

enum DashboardPanelRoute {
  home,
  botRoster,
  gameSetup,
  learn,
  stats,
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

  DashboardPanelRoute get currentRoute => _currentRoute;
  GameModeType get selectedMode => _selectedMode;
  String? get selectedBotId => _selectedBotId;
  int get activeNavIndex => _activeNavIndex;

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
