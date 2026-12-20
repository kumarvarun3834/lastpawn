/// Centralized Backend API and WebSocket Event Configuration.
///
/// - Stockfish Bot & Analysis keep 3-tier failover:
///   Fly.io -> Railway -> Render.
/// - Stateful Real-Time PvP, Matchmaking, Presence, QR Rooms, Friends, and
///   Match Invites are PINNED to Render (`https://lastpawn-api.onrender.com`)
///   so all active players share one consistent runtime hub.
///
/// All URLs can be overridden at build time with:
/// `--dart-define=FLY_BACKEND_URL=https://...`
/// `--dart-define=RAILWAY_BACKEND_URL=https://...`
/// `--dart-define=RENDER_BACKEND_URL=https://...`
/// `--dart-define=REALTIME_BACKEND_URL=https://...`
class ApiConfig {
  /// Primary Hosted Backend URL for Bot/Analysis (Fly.io)
  static const String primaryBackendUrl = String.fromEnvironment(
    'FLY_BACKEND_URL',
    defaultValue: 'https://lastpawn-api.fly.dev',
  );

  /// Secondary Fallback Backend URL for Bot/Analysis (Railway)
  static const String fallbackBackendUrl = String.fromEnvironment(
    'RAILWAY_BACKEND_URL',
    defaultValue: 'https://lastpawn-api-production.up.railway.app',
  );

  /// Tertiary Backup Backend URL (Render)
  static const String backupBackendUrl = String.fromEnvironment(
    'RENDER_BACKEND_URL',
    defaultValue: 'https://lastpawn-api.onrender.com',
  );

  /// Dedicated Real-Time PvP / Presence / Matchmaking / Social Backend (Render)
  static const String realtimeBackendUrl = String.fromEnvironment(
    'REALTIME_BACKEND_URL',
    defaultValue: backupBackendUrl,
  );

  static String _activeBaseUrl = primaryBackendUrl;

  /// Ordered list of backend base URLs for stateless bot/analysis failover.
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

  /// Active Base URL for bot/analysis (switches automatically when failover succeeds)
  static String get baseUrl => _activeBaseUrl;

  /// Active HTTP base endpoint for bot/analysis
  static String get httpBaseUrl => _activeBaseUrl;

  /// Pinned HTTP base endpoint for PvP, presence, matchmaking, friends & invites (Render)
  static String get realtimeHttpBaseUrl =>
      realtimeBackendUrl.trim().replaceAll(RegExp(r'/+$'), '');

  /// Pinned WebSocket base endpoint for Socket.IO PvP & real-time events (Render)
  static String get wsBaseUrl => toWsUrl(realtimeHttpBaseUrl);

  /// Updates the active bot/analysis backend URL after a successful request or failover.
  static void setActiveBackend(String url) {
    final trimmed = url.trim().replaceAll(RegExp(r'/+$'), '');
    if (trimmed.isNotEmpty) {
      _activeBaseUrl = trimmed;
    }
  }

  /// Resets active bot/analysis backend back to primary (Fly.io).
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

  /// Bot & Analysis Endpoints
  static const String botMoveEndpoint = '/api/v1/bot/move';
  static const String analyzeEndpoint = '/api/v1/analyze';
  static const String recordMatchEndpoint = '/api/v1/matches/record';
  static const String healthEndpoint = '/health';

  /// Render-Pinned Presence, Matchmaking, QR & Social Endpoints
  static const String presencePingEndpoint = '/api/v1/presence/ping';
  static const String presenceOfflineEndpoint = '/api/v1/presence/offline';
  static const String presenceBatchEndpoint = '/api/v1/presence/batch';
  static const String matchmakingPingEndpoint = '/api/v1/matchmaking/ping';
  static const String matchmakingCancelEndpoint = '/api/v1/matchmaking/cancel';
  static const String qrRoomEndpoint = '/api/v1/pvp/qr-room';
  static const String searchPlayersEndpoint = '/api/v1/players/search';
  static const String friendRequestEndpoint = '/api/v1/friends/request';
  static const String friendRespondEndpoint = '/api/v1/friends/respond';
  static const String friendRemovePrefix = '/api/v1/friends/';
  static const String inviteSendEndpoint = '/api/v1/invites/send';
  static const String inviteRespondEndpoint = '/api/v1/invites/respond';

  /// Socket.IO Event Names (Client -> Server)
  static const String eventAuthIdentify = 'AUTH_IDENTIFY';
  static const String eventCreateRoom = 'CREATE_ROOM';
  static const String eventJoinRoom = 'JOIN_ROOM';
  static const String eventJoinQrRoom = 'JOIN_QR_ROOM';
  static const String eventAttachRoom = 'ATTACH_ROOM';
  static const String eventReconnect = 'RECONNECT';
  static const String eventResyncState = 'RESYNC_STATE';
  static const String eventMakeMove = 'MAKE_MOVE';
  static const String eventClaimTimeout = 'CLAIM_TIMEOUT';
  static const String eventOfferDraw = 'OFFER_DRAW';
  static const String eventRespondDraw = 'RESPOND_DRAW';
  static const String eventRematchOffer = 'REMATCH_OFFER';
  static const String eventRematchAccept = 'REMATCH_ACCEPT';
  static const String eventResign = 'RESIGN';
  static const String eventPing = 'PING';

  /// Socket.IO Event Names (Server -> Client)
  static const String eventConnected = 'CONNECTED';
  static const String eventAuthIdentified = 'AUTH_IDENTIFIED';
  static const String eventRoomCreated = 'ROOM_CREATED';
  static const String eventRoomJoined = 'ROOM_JOINED';
  static const String eventRoomAttached = 'ROOM_ATTACHED';
  static const String eventPlayerToken = 'PLAYER_TOKEN';
  static const String eventMatchFound = 'MATCH_FOUND';
  static const String eventSideRoll = 'SIDE_ROLL';
  static const String eventMatchStarted = 'MATCH_STARTED';
  static const String eventMoveRelayed = 'MOVE_RELAYED';
  static const String eventInvalidMove = 'INVALID_MOVE';
  static const String eventStateResynced = 'STATE_RESYNCED';
  static const String eventReconnectSuccess = 'RECONNECT_SUCCESS';
  static const String eventOpponentReconnected = 'OPPONENT_RECONNECTED';
  static const String eventDrawOffered = 'DRAW_OFFERED';
  static const String eventDrawDeclined = 'DRAW_DECLINED';
  static const String eventRematchOffered = 'REMATCH_OFFERED';
  static const String eventMatchEnded = 'MATCH_ENDED';
  static const String eventOpponentDisconnected = 'OPPONENT_DISCONNECTED';
  static const String eventFriendRequestReceived = 'FRIEND_REQUEST_RECEIVED';
  static const String eventFriendRequestUpdated = 'FRIEND_REQUEST_UPDATED';
  static const String eventMatchInviteReceived = 'MATCH_INVITE_RECEIVED';
  static const String eventMatchInviteCancelled = 'MATCH_INVITE_CANCELLED';
  static const String eventPong = 'PONG';
  static const String eventError = 'ERROR';
}
