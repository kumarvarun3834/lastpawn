/// Centralized Default Configuration, Metrics, Static Text, and Fallback Data.
/// All UI display text, profile values, metrics, and default values are collected here
/// for clean backend API integration.
class AppDefaults {
  // Brand Info
  static const String appTitle = 'LAST PAWN';
  static const String appTagline = 'REAL-TIME CHESS PLATFORM';
  static const String engineVersion = 'v1.0.0 • Stockfish UCI Engine';
  static const String engineName = 'v1.0.0 • LastPawn Engine';

  // Fresh Player Profile & Initial Stats Defaults
  static const String playerName = 'Player';
  static const String playerId = '#PAWN-0001';
  static const int playerElo = 1200;
  static const String playerRank = 'UNRANKED';
  static const String miniCardStats = '1200 Elo • 0.0% Win';
  static const int totalMatches = 0;
  static const String winRate = '0.0%';
  static const int totalWins = 0;
  static const int totalLosses = 0;

  // Learn & Puzzle Defaults
  static const int streakDays = 0;
  static const int puzzleRating = 1200;
  static const String dailyPuzzleTitle = 'DAILY TACTICAL PUZZLE';
  static const String dailyPuzzleDescription =
      'White to move and find Mate in 2';

  // Section Headers
  static const String gameModesTitle = 'GAME MODES';
  static const String quickAccessTitle = 'QUICK ACCESS';
  static const String recentMatchesTitle = 'RECENT MATCHES';
  static const String trainingModulesTitle = 'TRAINING MODULES';
  static const String careerMetricsTitle = 'CAREER METRICS';
  static const String achievementsTitle = 'UNLOCKED ACHIEVEMENTS';
  static const String preferencesTitle = 'APPLICATION PREFERENCES';

  // Time & Match Defaults
  static const int defaultTimeMinutes = 10;
  static const int defaultTimeSeconds = 600; // 10 minutes
  static const List<int> timeControlPresets = [1, 3, 5, 10, 15, 30];
  static const int minCustomTimeMinutes = 1;
  static const int maxCustomTimeMinutes = 60;

  // Game Mode & Bot Defaults
  static const String defaultBotDifficulty = 'medium';
  static const List<String> botDifficultyLevels = [
    'easy',
    'medium',
    'hard',
    'grandmaster',
  ];

  static const bool defaultAutoFlipBoard = false;
  static const bool defaultIsRated = true;

  // Settings & Theme Defaults
  static const bool defaultSoundEnabled = true;
  static const bool defaultHapticsEnabled = true;
  static const String defaultTheme = 'Gold & Ivory';
  static const List<String> availableThemes = [
    'Gold & Ivory',
    'Classic Wood',
    'Midnight Dark',
  ];

  // Default Recent Matches (Empty initial state before backend sync)
  static const List<Map<String, String>> defaultRecentMatches = [];

  // Default Achievements (Empty initial state before backend sync)
  static const List<Map<String, String>> defaultAchievements = [];
}
