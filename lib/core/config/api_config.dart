/// Centralized Backend API and WebSocket Event Configuration.
class ApiConfig {
  /// Remote Hosted Backend URL (Hugging Face Space)
  static const String remoteBackendUrl = 'https://tempo127-lastpawn.hf.space';

  /// Active Base URL - Always uses Remote Hugging Face Space Server
  static String get baseUrl => remoteBackendUrl;

  /// Active HTTP base endpoint
  static String get httpBaseUrl => baseUrl;

  /// Active WebSocket base endpoint for Socket.IO
  static String get wsBaseUrl => 'wss://tempo127-lastpawn.hf.space';

  /// REST API Endpoint Paths
  static const String botMoveEndpoint = '/api/v1/bot/move';
  static const String analyzeEndpoint = '/api/v1/analyze';
  static const String healthEndpoint = '/health';
  static const String profileEndpoint = '/api/v1/user/profile';
  static const String statsEndpoint = '/api/v1/user/stats';
  static const String matchesEndpoint = '/api/v1/user/matches';
  static const String leaderboardEndpoint = '/api/v1/leaderboard';

  /// Socket.IO Event Names (Client -> Server)
  static const String eventCreateRoom = 'create_room';
  static const String eventJoinRoom = 'join_room';
  static const String eventMakeMove = 'make_move';
  static const String eventResign = 'resign';

  /// Socket.IO Event Names (Server -> Client)
  static const String eventRoomCreated = 'room_created';
  static const String eventRoomJoined = 'room_joined';
  static const String eventMatchStarted = 'match_started';
  static const String eventMoveRelayed = 'move_relayed';
  static const String eventInvalidMove = 'invalid_move';
  static const String eventMatchEnded = 'match_ended';
  static const String eventOpponentDisconnected = 'opponent_disconnected';
  static const String eventError = 'error';
}
