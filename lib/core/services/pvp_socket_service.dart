import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as socket_io;

import '../config/api_config.dart';
import 'firebase_helper.dart';

/// Singleton-friendly Socket.IO client PINNED to Render for real-time PvP,
/// unified CSPRNG side-roll, rematch, draw offers, friend requests, and invites.
///
/// Unlike bot/analysis HTTP calls (which fail over Fly -> Railway -> Render),
/// PvP sockets stay pinned to Render so every player shares one runtime hub.
class PvPSocketService {
  static final PvPSocketService _instance = PvPSocketService._internal();
  factory PvPSocketService() => _instance;
  PvPSocketService._internal();

  socket_io.Socket? _socket;
  bool _isConnected = false;
  bool _isConnecting = false;
  Timer? _pingTimer;
  int _serverOffsetMs = 0;

  // Pending actions queued while the WebSocket is still connecting (e.g. cold start)
  final List<(String, Map<String, dynamic>)> _pendingEmits = [];
  String? _activeRoomId;
  String? _activePlayerToken;

  bool get isConnected => _isConnected;
  bool get isConnecting => _isConnecting;
  String? get socketId => _socket?.id;

  /// Estimated `(serverTimeMs - localTimeMs)` from Socket.IO PING/PONG.
  int get serverOffsetMs => _serverOffsetMs;
  int get estimatedServerNowMs =>
      DateTime.now().millisecondsSinceEpoch + _serverOffsetMs;

  // Stream Controllers for event broadcasts
  final _connectedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _roomCreatedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _roomJoinedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _roomAttachedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _playerTokenController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _matchFoundController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _sideRollController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _matchStartedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _moveRelayedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _invalidMoveController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _stateResyncedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _reconnectSuccessController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _opponentReconnectedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _drawOfferedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _drawDeclinedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _rematchOfferedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _matchEndedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _opponentDisconnectedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _friendRequestReceivedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _friendRequestUpdatedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _matchInviteReceivedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _matchInviteCancelledController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _errorController = StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get onConnected => _connectedController.stream;
  Stream<Map<String, dynamic>> get onRoomCreated =>
      _roomCreatedController.stream;
  Stream<Map<String, dynamic>> get onRoomJoined => _roomJoinedController.stream;
  Stream<Map<String, dynamic>> get onRoomAttached =>
      _roomAttachedController.stream;
  Stream<Map<String, dynamic>> get onPlayerToken =>
      _playerTokenController.stream;
  Stream<Map<String, dynamic>> get onMatchFound => _matchFoundController.stream;
  Stream<Map<String, dynamic>> get onSideRoll => _sideRollController.stream;
  Stream<Map<String, dynamic>> get onMatchStarted =>
      _matchStartedController.stream;
  Stream<Map<String, dynamic>> get onMoveRelayed =>
      _moveRelayedController.stream;
  Stream<Map<String, dynamic>> get onInvalidMove =>
      _invalidMoveController.stream;
  Stream<Map<String, dynamic>> get onStateResynced =>
      _stateResyncedController.stream;
  Stream<Map<String, dynamic>> get onReconnectSuccess =>
      _reconnectSuccessController.stream;
  Stream<Map<String, dynamic>> get onOpponentReconnected =>
      _opponentReconnectedController.stream;
  Stream<Map<String, dynamic>> get onDrawOffered =>
      _drawOfferedController.stream;
  Stream<Map<String, dynamic>> get onDrawDeclined =>
      _drawDeclinedController.stream;
  Stream<Map<String, dynamic>> get onRematchOffered =>
      _rematchOfferedController.stream;
  Stream<Map<String, dynamic>> get onMatchEnded => _matchEndedController.stream;
  Stream<Map<String, dynamic>> get onOpponentDisconnected =>
      _opponentDisconnectedController.stream;
  Stream<Map<String, dynamic>> get onFriendRequestReceived =>
      _friendRequestReceivedController.stream;
  Stream<Map<String, dynamic>> get onFriendRequestUpdated =>
      _friendRequestUpdatedController.stream;
  Stream<Map<String, dynamic>> get onMatchInviteReceived =>
      _matchInviteReceivedController.stream;
  Stream<Map<String, dynamic>> get onMatchInviteCancelled =>
      _matchInviteCancelledController.stream;
  Stream<Map<String, dynamic>> get onError => _errorController.stream;

  void _emitIfMap(
    StreamController<Map<String, dynamic>> controller,
    dynamic data,
  ) {
    if (controller.isClosed) return;
    if (data is Map) {
      controller.add(Map<String, dynamic>.from(data));
    } else if (data != null) {
      controller.add({'message': data.toString()});
    }
  }

  void _updateClockOffset(dynamic data) {
    if (data is! Map) return;
    final serverMs = data['serverTimeMs'];
    if (serverMs is! num) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final sentTs = data['timestamp'];
    if (sentTs is num) {
      final rtt = (now - sentTs.toInt()).clamp(0, 10000);
      _serverOffsetMs = serverMs.toInt() - (sentTs.toInt() + (rtt ~/ 2));
    } else {
      _serverOffsetMs = serverMs.toInt() - now;
    }
  }

  void connect() {
    if (_socket != null && (_socket!.connected || _isConnecting)) return;

    final wsUrl = ApiConfig.wsBaseUrl;
    _isConnecting = true;

    _socket?.disconnect();
    _socket?.dispose();

    // Pinned to Render with automatic reconnection (survives cold starts without split-brain).
    _socket = socket_io.io(
      wsUrl,
      socket_io.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .enableForceNew()
          .enableReconnection()
          .setReconnectionAttempts(12)
          .setReconnectionDelay(1500)
          .setReconnectionDelayMax(6000)
          .setTimeout(25000)
          .build(),
    );

    _socket!.onConnect((_) async {
      _isConnected = true;
      _isConnecting = false;
      debugPrint(
        '[PvPSocketService] Connected to Render $wsUrl: ${_socket!.id}',
      );
      _startPingLoop();
      await identify();
      _flushPendingEmits();
    });

    _socket!.onDisconnect((_) {
      _isConnected = false;
      _isConnecting = false;
      _pingTimer?.cancel();
      debugPrint('[PvPSocketService] Disconnected from $wsUrl');
    });

    _socket!.onConnectError((data) {
      _isConnected = false;
      _isConnecting = false;
      debugPrint('[PvPSocketService] Render WS connect error: $data');
      if (!_errorController.isClosed) {
        _errorController.add({
          'code': 'CONNECT_ERROR',
          'message': 'Connecting to game server...',
          'detail': data.toString(),
        });
      }
    });

    _socket!.on(ApiConfig.eventConnected, (data) {
      _updateClockOffset(data);
      _emitIfMap(_connectedController, data);
    });
    _socket!.on(ApiConfig.eventPong, _updateClockOffset);

    _socket!.on(
      ApiConfig.eventRoomCreated,
      (d) => _emitIfMap(_roomCreatedController, d),
    );
    _socket!.on(
      ApiConfig.eventRoomJoined,
      (d) => _emitIfMap(_roomJoinedController, d),
    );
    _socket!.on(
      ApiConfig.eventRoomAttached,
      (d) => _emitIfMap(_roomAttachedController, d),
    );
    _socket!.on(
      ApiConfig.eventPlayerToken,
      (d) => _emitIfMap(_playerTokenController, d),
    );
    _socket!.on(ApiConfig.eventMatchFound, (d) {
      _updateClockOffset(d);
      _emitIfMap(_matchFoundController, d);
    });
    _socket!.on(ApiConfig.eventSideRoll, (d) {
      _updateClockOffset(d);
      _emitIfMap(_sideRollController, d);
    });
    _socket!.on(ApiConfig.eventMatchStarted, (d) {
      _updateClockOffset(d);
      _emitIfMap(_matchStartedController, d);
    });
    _socket!.on(ApiConfig.eventMoveRelayed, (d) {
      _updateClockOffset(d);
      _emitIfMap(_moveRelayedController, d);
    });
    _socket!.on(
      ApiConfig.eventInvalidMove,
      (d) => _emitIfMap(_invalidMoveController, d),
    );
    _socket!.on(
      ApiConfig.eventStateResynced,
      (d) => _emitIfMap(_stateResyncedController, d),
    );
    _socket!.on(
      ApiConfig.eventReconnectSuccess,
      (d) => _emitIfMap(_reconnectSuccessController, d),
    );
    _socket!.on(
      ApiConfig.eventOpponentReconnected,
      (d) => _emitIfMap(_opponentReconnectedController, d),
    );
    _socket!.on(
      ApiConfig.eventDrawOffered,
      (d) => _emitIfMap(_drawOfferedController, d),
    );
    _socket!.on(
      ApiConfig.eventDrawDeclined,
      (d) => _emitIfMap(_drawDeclinedController, d),
    );
    _socket!.on(
      ApiConfig.eventRematchOffered,
      (d) => _emitIfMap(_rematchOfferedController, d),
    );
    _socket!.on(
      ApiConfig.eventMatchEnded,
      (d) => _emitIfMap(_matchEndedController, d),
    );
    _socket!.on(
      ApiConfig.eventOpponentDisconnected,
      (d) => _emitIfMap(_opponentDisconnectedController, d),
    );
    _socket!.on(
      ApiConfig.eventFriendRequestReceived,
      (d) => _emitIfMap(_friendRequestReceivedController, d),
    );
    _socket!.on(
      ApiConfig.eventFriendRequestUpdated,
      (d) => _emitIfMap(_friendRequestUpdatedController, d),
    );
    _socket!.on(
      ApiConfig.eventMatchInviteReceived,
      (d) => _emitIfMap(_matchInviteReceivedController, d),
    );
    _socket!.on(
      ApiConfig.eventMatchInviteCancelled,
      (d) => _emitIfMap(_matchInviteCancelledController, d),
    );
    _socket!.on(ApiConfig.eventError, (d) => _emitIfMap(_errorController, d));

    _socket!.connect();
  }

  void _startPingLoop() {
    _pingTimer?.cancel();
    _sendPing();
    _pingTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _sendPing(),
    );
  }

  void _sendPing() {
    if (!_isConnected || _socket == null) return;
    _socket!.emit(ApiConfig.eventPing, {
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<void> identify({String? displayName}) async {
    if (!_isConnected || _socket == null) return;
    if (FirebaseHelper().isAnonymous) return;
    final token = await FirebaseHelper().getIdToken();
    if (token == null || token.isEmpty) return;
    _socket!.emit(ApiConfig.eventAuthIdentify, {
      'idToken': token,
      if (displayName != null && displayName.isNotEmpty)
        'displayName': displayName,
    });
  }

  void _emitOrQueue(String event, Map<String, dynamic> payload) {
    if (_isConnected && _socket != null) {
      _socket!.emit(event, payload);
      return;
    }
    if (event == ApiConfig.eventAttachRoom ||
        event == ApiConfig.eventReconnect) {
      _pendingEmits.removeWhere(
        (entry) => entry.$1 == event && entry.$2['roomId'] == payload['roomId'],
      );
    }
    _pendingEmits.add((event, payload));
    connect();
  }

  void _flushPendingEmits() {
    if (!_isConnected || _socket == null) return;
    final queued = List<(String, Map<String, dynamic>)>.from(_pendingEmits);
    _pendingEmits.clear();
    bool flushedActiveAttach = false;
    for (final entry in queued) {
      if (entry.$1 == ApiConfig.eventAttachRoom &&
          entry.$2['roomId'] == _activeRoomId) {
        flushedActiveAttach = true;
      }
      _socket!.emit(entry.$1, entry.$2);
    }
    if (!flushedActiveAttach &&
        _activeRoomId != null &&
        _activePlayerToken != null &&
        _activePlayerToken!.isNotEmpty) {
      _socket!.emit(ApiConfig.eventAttachRoom, {
        'roomId': _activeRoomId,
        'playerToken': _activePlayerToken,
      });
    }
  }

  void clearActiveRoom() {
    _activeRoomId = null;
    _activePlayerToken = null;
    _pendingEmits.removeWhere(
      (entry) =>
          entry.$1 == ApiConfig.eventAttachRoom ||
          entry.$1 == ApiConfig.eventReconnect,
    );
  }

  void createRoom({
    required String displayName,
    String timeControl = '10+0',
    bool isRated = false,
    String mode = 'room',
    String? idToken,
  }) {
    final payload = <String, dynamic>{
      'displayName': displayName,
      'timeControl': timeControl,
      'isRated': isRated,
      'mode': mode,
    };
    if (idToken != null && idToken.isNotEmpty) {
      payload['idToken'] = idToken;
    }
    _emitOrQueue(ApiConfig.eventCreateRoom, payload);
  }

  void joinRoom({
    required String roomCode,
    required String displayName,
    String? idToken,
    String? joinToken,
  }) {
    final payload = <String, dynamic>{
      'roomCode': roomCode,
      'displayName': displayName,
    };
    if (idToken != null && idToken.isNotEmpty) {
      payload['idToken'] = idToken;
    }
    if (joinToken != null && joinToken.isNotEmpty) {
      payload['joinToken'] = joinToken;
    }
    _emitOrQueue(
      joinToken != null && joinToken.isNotEmpty
          ? ApiConfig.eventJoinQrRoom
          : ApiConfig.eventJoinRoom,
      payload,
    );
  }

  void attachRoom({required String roomId, required String playerToken}) {
    _activeRoomId = roomId;
    _activePlayerToken = playerToken;
    _emitOrQueue(ApiConfig.eventAttachRoom, {
      'roomId': roomId,
      'playerToken': playerToken,
    });
  }

  void reconnectRoom({required String roomId, required String playerToken}) {
    _activeRoomId = roomId;
    _activePlayerToken = playerToken;
    _emitOrQueue(ApiConfig.eventReconnect, {
      'roomId': roomId,
      'playerToken': playerToken,
    });
  }

  void resyncState({required String roomId}) {
    _socket?.emit(ApiConfig.eventResyncState, {'roomId': roomId});
  }

  void sendMove({
    required String roomId,
    required String san,
    required String uci,
    required String fen,
    bool isPremove = false,
  }) {
    _socket?.emit(ApiConfig.eventMakeMove, {
      'roomId': roomId,
      'san': san,
      'uci': uci,
      'fen': fen,
      if (isPremove) 'isPremove': true,
    });
  }

  void claimTimeout({required String roomId}) {
    _socket?.emit(ApiConfig.eventClaimTimeout, {'roomId': roomId});
  }

  void offerDraw({required String roomId}) {
    _socket?.emit(ApiConfig.eventOfferDraw, {'roomId': roomId});
  }

  void respondDraw({required String roomId, required bool accepted}) {
    _socket?.emit(ApiConfig.eventRespondDraw, {
      'roomId': roomId,
      'accepted': accepted,
    });
  }

  void offerRematch({required String roomId}) {
    _socket?.emit(ApiConfig.eventRematchOffer, {'roomId': roomId});
  }

  void acceptRematch({required String roomId}) {
    _socket?.emit(ApiConfig.eventRematchAccept, {'roomId': roomId});
  }

  void resignRoom({required String roomId}) {
    _socket?.emit(ApiConfig.eventResign, {'roomId': roomId});
  }

  void disconnect() {
    _pingTimer?.cancel();
    _pendingEmits.clear();
    _activeRoomId = null;
    _activePlayerToken = null;
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
    _isConnected = false;
    _isConnecting = false;
  }

  /// No-op on singleton to prevent one popped screen from killing global notifications/invites.
  void dispose() {}
}
