import 'package:flutter/foundation.dart';

/// Centralized Backend API and WebSocket Event Configuration.
class ApiConfig {
  /// Local Python Flask Backend URL for Android Emulator
  static const String androidLocalUrl = 'http://10.0.2.2:7860';

  /// Local Python Flask Backend URL for Web & Desktop
  static const String webLocalUrl = 'http://localhost:7860';

  /// Remote Hosted Backend URL
  static const String remoteBackendUrl = 'https://tempo127-lastpawn.hf.space';

  /// Toggle to switch between Remote Hugging Face Space & Local Backend
  static const bool useRemoteBackend = false;

  /// Active Base URL
  static String get baseUrl {
    if (useRemoteBackend) {
      return remoteBackendUrl;
    }
    if (kIsWeb) {
      return webLocalUrl;
    }
    return androidLocalUrl;
  }

  /// Active HTTP base endpoint
  static String get httpBaseUrl => baseUrl;

  /// Active WebSocket base endpoint for Socket.IO
  static String get wsBaseUrl =>
      baseUrl.replaceAll('https://', 'wss://').replaceAll('http://', 'ws://');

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
