import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'firebase_helper.dart';
import 'pvp_socket_service.dart';

/// Lifecycle-aware active presence webhook service pinned to Render.
///
/// Sends `POST /api/v1/presence/ping` every 25s while foregrounded so the
/// backend runtime registry tracks online / searching / in-game status without
/// consuming Firestore writes.
class PresenceHeartbeatService extends ChangeNotifier
    with WidgetsBindingObserver {
  static final PresenceHeartbeatService _instance =
      PresenceHeartbeatService._internal();
  factory PresenceHeartbeatService() => _instance;
  PresenceHeartbeatService._internal();

  static const Duration _pingInterval = Duration(seconds: 25);

  Timer? _timer;
  bool _started = false;
  bool _isForeground = true;
  bool _isServerAwake = false;
  bool _isPinging = false;
  String _currentStatus = 'online';
  String? _currentRoomId;

  int _onlineUsers = 0;
  int _searchingUsers = 0;
  int _pendingRequests = 0;
  int _pendingInvites = 0;
  Map<String, dynamic>? _pendingMatch;

  bool get isServerAwake => _isServerAwake;
  int get onlineUsers => _onlineUsers;
  int get searchingUsers => _searchingUsers;
  int get pendingRequests => _pendingRequests;
  int get pendingInvites => _pendingInvites;
  Map<String, dynamic>? get pendingMatch => _pendingMatch;

  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    _scheduleTimer();
    unawaited(sendPing());
    PvPSocketService().connect();
  }

  void stop({bool sendOfflineBeacon = true}) {
    _timer?.cancel();
    _timer = null;
    if (_started) {
      WidgetsBinding.instance.removeObserver(this);
      _started = false;
    }
    if (sendOfflineBeacon) {
      unawaited(sendOffline());
    }
  }

  void setStatus(String status, {String? roomId}) {
    _currentStatus = status;
    _currentRoomId = roomId;
    if (_started && _isForeground) {
      unawaited(sendPing());
    }
  }

  void clearPendingMatch() {
    _pendingMatch = null;
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _isForeground = true;
      _scheduleTimer();
      unawaited(sendPing());
      PvPSocketService().connect();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _isForeground = false;
      _timer?.cancel();
      _timer = null;
      if (state == AppLifecycleState.detached) {
        unawaited(sendOffline());
      }
    }
  }

  void _scheduleTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(_pingInterval, (_) {
      if (_isForeground) unawaited(sendPing());
    });
  }

  /// Lightweight unauthenticated wake-up call for Render free-tier cold starts.
  Future<bool> prewarmRender({
    Duration timeout = const Duration(seconds: 50),
  }) async {
    try {
      final resp = await http
          .get(
            Uri.parse(
              '${ApiConfig.realtimeHttpBaseUrl}${ApiConfig.healthEndpoint}',
            ),
          )
          .timeout(timeout);
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is Map) {
          _onlineUsers = (data['onlineUsers'] as num?)?.toInt() ?? _onlineUsers;
          _searchingUsers =
              (data['searchingUsers'] as num?)?.toInt() ?? _searchingUsers;
        }
        _isServerAwake = true;
        notifyListeners();
        return true;
      }
    } catch (e) {
      debugPrint('[PresenceHeartbeat] prewarm failed: $e');
    }
    return false;
  }

  Future<void> sendPing() async {
    if (_isPinging) return;
    if (!FirebaseHelper().isSignedIn || FirebaseHelper().isAnonymous) return;

    final token = await FirebaseHelper().getIdToken();
    if (token == null || token.isEmpty) return;

    _isPinging = true;
    try {
      final uid = FirebaseHelper().currentUserId;
      Map<String, dynamic>? profile;
      Map<String, dynamic>? stats;
      if (uid != null) {
        profile = await FirebaseHelper().getUserProfile(uid);
        stats = await FirebaseHelper().getUserStats(uid);
      }

      final resp = await http
          .post(
            Uri.parse(
              '${ApiConfig.realtimeHttpBaseUrl}${ApiConfig.presencePingEndpoint}',
            ),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'status': _currentStatus,
              if (_currentRoomId != null) 'roomId': _currentRoomId,
              if (profile?['name'] != null) 'name': profile!['name'],
              if (profile?['username'] != null)
                'username': profile!['username'],
              if (profile?['avatarUrl'] != null)
                'avatarUrl': profile!['avatarUrl'],
              if (stats?['elo'] != null) 'elo': stats!['elo'],
              if (stats?['rank'] != null) 'rank': stats!['rank'],
            }),
          )
          .timeout(const Duration(seconds: 45));

      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        _isServerAwake = true;
        _onlineUsers = (data['onlineUsers'] as num?)?.toInt() ?? 0;
        _searchingUsers = (data['searchingUsers'] as num?)?.toInt() ?? 0;
        _pendingRequests = (data['pendingRequests'] as num?)?.toInt() ?? 0;
        _pendingInvites = (data['pendingInvites'] as num?)?.toInt() ?? 0;
        final pm = data['pendingMatch'];
        _pendingMatch = pm is Map ? Map<String, dynamic>.from(pm) : null;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('[PresenceHeartbeat] ping error: $e');
    } finally {
      _isPinging = false;
    }
  }

  Future<void> sendOffline() async {
    if (!FirebaseHelper().isSignedIn || FirebaseHelper().isAnonymous) return;
    final token = await FirebaseHelper().getIdToken();
    if (token == null || token.isEmpty) return;
    try {
      await http
          .post(
            Uri.parse(
              '${ApiConfig.realtimeHttpBaseUrl}${ApiConfig.presenceOfflineEndpoint}',
            ),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 5));
    } catch (_) {}
  }
}
