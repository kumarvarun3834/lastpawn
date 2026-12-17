import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as socket_io;

import '../config/api_config.dart';

class PvPSocketService {
  socket_io.Socket? _socket;
  bool _isConnected = false;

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

  void connect() {
    if (_socket != null && _socket!.connected) return;

    // Use polling first, then upgrade to websocket (required for Cloudflare/HF Spaces proxy)
    _socket = socket_io.io(
      ApiConfig.wsBaseUrl,
      socket_io.OptionBuilder()
          .setTransports(['polling', 'websocket'])
          .disableAutoConnect()
          .enableForceNew()
          .enableReconnection()
          .build(),
    );

    _socket!.onConnect((_) {
      _isConnected = true;
      debugPrint('[PvPSocketService] Connected to backend WS: ${_socket!.id}');
    });

    _socket!.onDisconnect((_) {
      _isConnected = false;
      debugPrint('[PvPSocketService] Disconnected from backend WS');
    });

    _socket!.onConnectError((data) {
      _isConnected = false;
      debugPrint('[PvPSocketService] Connection Error: $data');
      _errorController.add({
        'code': 'CONNECT_ERROR',
        'message': data.toString(),
      });
    });

    _socket!.on('ROOM_CREATED', (data) {
      _roomCreatedController.add(Map<String, dynamic>.from(data));
    });

    _socket!.on('ROOM_JOINED', (data) {
      _roomJoinedController.add(Map<String, dynamic>.from(data));
    });

    _socket!.on('MATCH_STARTED', (data) {
      _matchStartedController.add(Map<String, dynamic>.from(data));
    });

    _socket!.on('MOVE_RELAYED', (data) {
      _moveRelayedController.add(Map<String, dynamic>.from(data));
    });

    _socket!.on('INVALID_MOVE', (data) {
      _invalidMoveController.add(Map<String, dynamic>.from(data));
    });

    _socket!.on('MATCH_ENDED', (data) {
      _matchEndedController.add(Map<String, dynamic>.from(data));
    });

    _socket!.on('OPPONENT_DISCONNECTED', (data) {
      _opponentDisconnectedController.add(Map<String, dynamic>.from(data));
    });

    _socket!.on('ERROR', (data) {
      _errorController.add(Map<String, dynamic>.from(data));
    });

    _socket!.connect();
  }

  void createRoom({required String displayName, String timeControl = '10+0'}) {
    _socket?.emit('CREATE_ROOM', {
      'displayName': displayName,
      'timeControl': timeControl,
    });
  }

  void joinRoom({required String roomCode, required String displayName}) {
    _socket?.emit('JOIN_ROOM', {
      'roomCode': roomCode,
      'displayName': displayName,
    });
  }

  void sendMove({
    required String roomId,
    required String san,
    required String uci,
    required String fen,
  }) {
    _socket?.emit('MAKE_MOVE', {
      'roomId': roomId,
      'san': san,
      'uci': uci,
      'fen': fen,
    });
  }

  void disconnect() {
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
    _isConnected = false;
  }

  void dispose() {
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
