import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as socket_io;

import '../config/api_config.dart';

class PvPSocketService {
  socket_io.Socket? _socket;
  bool _isConnected = false;
  bool _isDisposed = false;
  final Set<String> _attemptedBaseUrls = <String>{};

  bool get isConnected => _isConnected;
  String? get socketId => _socket?.id;

  // Stream Controllers for event broadcasts
  final _roomCreatedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _roomJoinedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _matchStartedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _moveRelayedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _invalidMoveController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _matchEndedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _opponentDisconnectedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _errorController = StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get onRoomCreated =>
      _roomCreatedController.stream;
  Stream<Map<String, dynamic>> get onRoomJoined => _roomJoinedController.stream;
  Stream<Map<String, dynamic>> get onMatchStarted =>
      _matchStartedController.stream;
  Stream<Map<String, dynamic>> get onMoveRelayed =>
      _moveRelayedController.stream;
  Stream<Map<String, dynamic>> get onInvalidMove =>
      _invalidMoveController.stream;
  Stream<Map<String, dynamic>> get onMatchEnded => _matchEndedController.stream;
  Stream<Map<String, dynamic>> get onOpponentDisconnected =>
      _opponentDisconnectedController.stream;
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

  void connect() {
    if (_isDisposed) return;
    if (_socket != null && _socket!.connected) return;
    _attemptedBaseUrls.clear();
    _connectToBaseUrl(ApiConfig.httpBaseUrl);
  }

  void _connectToBaseUrl(String baseUrl) {
    if (_isDisposed) return;
    _attemptedBaseUrls.add(baseUrl);
    final wsUrl = ApiConfig.toWsUrl(baseUrl);

    _socket?.disconnect();
    _socket?.dispose();

    // Use direct websocket transport to avoid proxy polling upgrade failures
    _socket = socket_io.io(
      wsUrl,
      socket_io.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .enableForceNew()
          .enableReconnection()
          .build(),
    );

    _socket!.onConnect((_) {
      _isConnected = true;
      ApiConfig.setActiveBackend(baseUrl);
      debugPrint('[PvPSocketService] Connected to $wsUrl: ${_socket!.id}');
    });

    _socket!.onDisconnect((_) {
      _isConnected = false;
      debugPrint('[PvPSocketService] Disconnected from $wsUrl');
    });

    _socket!.onConnectError((data) {
      _isConnected = false;
      debugPrint('[PvPSocketService] Connection Error on $wsUrl: $data');

      // Automatic failover to next configured host (Fly.io -> Railway -> Render)
      final nextHost = ApiConfig.backendBaseUrls.cast<String?>().firstWhere(
        (u) => u != null && !_attemptedBaseUrls.contains(u),
        orElse: () => null,
      );
      if (nextHost != null && !_isDisposed) {
        debugPrint('[PvPSocketService] Failing over WebSocket to $nextHost');
        _connectToBaseUrl(nextHost);
        return;
      }

      if (!_errorController.isClosed) {
        _errorController.add({
          'code': 'CONNECT_ERROR',
          'message': data.toString(),
        });
      }
    });

    _socket!.on(ApiConfig.eventRoomCreated, (data) {
      _emitIfMap(_roomCreatedController, data);
    });

    _socket!.on(ApiConfig.eventRoomJoined, (data) {
      _emitIfMap(_roomJoinedController, data);
    });

    _socket!.on(ApiConfig.eventMatchStarted, (data) {
      _emitIfMap(_matchStartedController, data);
    });

    _socket!.on(ApiConfig.eventMoveRelayed, (data) {
      _emitIfMap(_moveRelayedController, data);
    });

    _socket!.on(ApiConfig.eventInvalidMove, (data) {
      _emitIfMap(_invalidMoveController, data);
    });

    _socket!.on(ApiConfig.eventMatchEnded, (data) {
      _emitIfMap(_matchEndedController, data);
    });

    _socket!.on(ApiConfig.eventOpponentDisconnected, (data) {
      _emitIfMap(_opponentDisconnectedController, data);
    });

    _socket!.on(ApiConfig.eventError, (data) {
      _emitIfMap(_errorController, data);
    });

    _socket!.connect();
  }

  void createRoom({
    required String displayName,
    String timeControl = '10+0',
    String? idToken,
  }) {
    final payload = <String, dynamic>{
      'displayName': displayName,
      'timeControl': timeControl,
    };
    if (idToken != null && idToken.isNotEmpty) {
      payload['idToken'] = idToken;
    }
    _socket?.emit(ApiConfig.eventCreateRoom, payload);
  }

  void joinRoom({
    required String roomCode,
    required String displayName,
    String? idToken,
  }) {
    final payload = <String, dynamic>{
      'roomCode': roomCode,
      'displayName': displayName,
    };
    if (idToken != null && idToken.isNotEmpty) {
      payload['idToken'] = idToken;
    }
    _socket?.emit(ApiConfig.eventJoinRoom, payload);
  }

  void sendMove({
    required String roomId,
    required String san,
    required String uci,
    required String fen,
  }) {
    _socket?.emit(ApiConfig.eventMakeMove, {
      'roomId': roomId,
      'san': san,
      'uci': uci,
      'fen': fen,
    });
  }

  void resignRoom({required String roomId}) {
    _socket?.emit(ApiConfig.eventResign, {'roomId': roomId});
  }

  void disconnect() {
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
    _isConnected = false;
  }

  void dispose() {
    _isDisposed = true;
    disconnect();
    _roomCreatedController.close();
    _roomJoinedController.close();
    _matchStartedController.close();
    _moveRelayedController.close();
    _invalidMoveController.close();
    _matchEndedController.close();
    _opponentDisconnectedController.close();
    _errorController.close();
  }
}
