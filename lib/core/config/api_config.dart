/// Centralized Backend API and WebSocket Event Configuration with 3-Tier Failover.
///
/// Primary host: Fly.io (`https://lastpawn-api.fly.dev`) — used while credits remain.
/// Secondary host: Railway (`https://lastpawn-api-production.up.railway.app`) — first failover host.
/// Backup host: Render (`https://lastpawn-api.onrender.com`) — tertiary failover host (configured via `render.yaml`).
///
/// All URLs can be overridden at build time with:
/// `--dart-define=FLY_BACKEND_URL=https://...`
/// `--dart-define=RAILWAY_BACKEND_URL=https://...`
/// `--dart-define=RENDER_BACKEND_URL=https://...`
class ApiConfig {
  /// Primary Hosted Backend URL (Fly.io)
  static const String primaryBackendUrl = String.fromEnvironment(
    'FLY_BACKEND_URL',
    defaultValue: 'https://lastpawn-api.fly.dev',
  );

  /// Secondary Fallback Backend URL (Railway)
  static const String fallbackBackendUrl = String.fromEnvironment(
    'RAILWAY_BACKEND_URL',
    defaultValue: 'https://lastpawn-api-production.up.railway.app',
  );

  /// Tertiary Backup Backend URL (Render)
  static const String backupBackendUrl = String.fromEnvironment(
    'RENDER_BACKEND_URL',
    defaultValue: 'https://lastpawn-api.onrender.com',
  );

  static String _activeBaseUrl = primaryBackendUrl;

  /// Ordered list of backend base URLs to try (primary -> secondary -> backup).
  static List<String> get backendBaseUrls {
    final urls = <String>[];
    for (final raw in [
      primaryBackendUrl,
      fallbackBackendUrl,
      backupBackendUrl,
    ]) {
      final trimmed = raw.trim().replaceAll(RegExp(r'/+$'), '');
      if (trimmed.isNotEmpty && !urls.contains(trimmed)) {
        urls.add(trimmed);
      }
    }
    return urls;
  }

  /// Active Base URL (switches automatically when failover succeeds)
  static String get baseUrl => _activeBaseUrl;

  /// Active HTTP base endpoint
  static String get httpBaseUrl => _activeBaseUrl;

  /// Active WebSocket base endpoint for Socket.IO
  static String get wsBaseUrl => toWsUrl(_activeBaseUrl);

  /// Updates the active backend URL after a successful request or failover.
  static void setActiveBackend(String url) {
    final trimmed = url.trim().replaceAll(RegExp(r'/+$'), '');
    if (trimmed.isNotEmpty) {
      _activeBaseUrl = trimmed;
    }
  }

  /// Resets active backend back to primary (Fly.io).
  static void resetToPrimary() {
    _activeBaseUrl = primaryBackendUrl;
  }

  /// Converts an HTTP(S) base URL to its corresponding WS(S) base URL.
  static String toWsUrl(String httpUrl) {
    final trimmed = httpUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (trimmed.startsWith('https://')) {
      return 'wss://${trimmed.substring('https://'.length)}';
    }
    if (trimmed.startsWith('http://')) {
      return 'ws://${trimmed.substring('http://'.length)}';
    }
    return trimmed;
  }

  /// Implemented REST API Endpoint Paths (Flask + Stockfish Backend)
  static const String botMoveEndpoint = '/api/v1/bot/move';
  static const String analyzeEndpoint = '/api/v1/analyze';
  static const String recordMatchEndpoint = '/api/v1/matches/record';
  static const String healthEndpoint = '/health';

  /// Planned REST API Endpoints (currently NOT implemented on Flask backend;
  /// user profiles, stats, and match history are stored in Firebase Firestore)
  static const String profileEndpoint = '/api/v1/user/profile';
  static const String statsEndpoint = '/api/v1/user/stats';
  static const String matchesEndpoint = '/api/v1/user/matches';
  static const String leaderboardEndpoint = '/api/v1/leaderboard';

  /// Socket.IO Event Names (Client -> Server)
  static const String eventCreateRoom = 'CREATE_ROOM';
  static const String eventJoinRoom = 'JOIN_ROOM';
  static const String eventMakeMove = 'MAKE_MOVE';
  static const String eventResign = 'RESIGN';
  static const String eventPing = 'PING';

  /// Socket.IO Event Names (Server -> Client)
  static const String eventConnected = 'CONNECTED';
  static const String eventRoomCreated = 'ROOM_CREATED';
  static const String eventRoomJoined = 'ROOM_JOINED';
  static const String eventMatchStarted = 'MATCH_STARTED';
  static const String eventMoveRelayed = 'MOVE_RELAYED';
  static const String eventInvalidMove = 'INVALID_MOVE';
  static const String eventMatchEnded = 'MATCH_ENDED';
  static const String eventOpponentDisconnected = 'OPPONENT_DISCONNECTED';
  static const String eventPong = 'PONG';
  static const String eventError = 'ERROR';
}
