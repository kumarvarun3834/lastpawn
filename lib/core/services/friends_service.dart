import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'firebase_helper.dart';

String computeShortId(String uid) {
  final clean = uid.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toUpperCase();
  if (clean.isEmpty) return '';
  return 'LP-${clean.length >= 8 ? clean.substring(0, 8) : clean}';
}

class FriendEntry {
  final String uid;
  final String shortId;
  final String name;
  final String username;
  final String avatarUrl;
  final String addedVia;
  final DateTime? addedAt;

  const FriendEntry({
    required this.uid,
    required this.shortId,
    required this.name,
    required this.username,
    required this.avatarUrl,
    required this.addedVia,
    this.addedAt,
  });

  factory FriendEntry.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    final ts = d['addedAt'];
    return FriendEntry(
      uid: (d['friendUid'] as String?) ?? doc.id,
      shortId: (d['friendShortId'] as String?) ?? computeShortId(doc.id),
      name: (d['friendName'] as String?) ?? 'Player',
      username: (d['friendUsername'] as String?) ?? '',
      avatarUrl: (d['friendAvatarUrl'] as String?) ?? '',
      addedVia: (d['addedVia'] as String?) ?? 'search',
      addedAt: ts is Timestamp ? ts.toDate() : null,
    );
  }
}

class FriendRequestEntry {
  final String requestId;
  final String fromUid;
  final String fromName;
  final String fromUsername;
  final String fromShortId;
  final String toUid;
  final String toName;
  final String toUsername;
  final String toShortId;
  final String status;
  final String source;
  final DateTime? updatedAt;

  const FriendRequestEntry({
    required this.requestId,
    required this.fromUid,
    required this.fromName,
    required this.fromUsername,
    required this.fromShortId,
    required this.toUid,
    required this.toName,
    required this.toUsername,
    required this.toShortId,
    required this.status,
    required this.source,
    this.updatedAt,
  });

  factory FriendRequestEntry.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final d = doc.data() ?? {};
    final ts = d['updatedAt'];
    return FriendRequestEntry(
      requestId: (d['requestId'] as String?) ?? doc.id,
      fromUid: (d['fromUid'] as String?) ?? '',
      fromName: (d['fromName'] as String?) ?? 'Player',
      fromUsername: (d['fromUsername'] as String?) ?? '',
      fromShortId:
          (d['fromShortId'] as String?) ??
          computeShortId((d['fromUid'] as String?) ?? ''),
      toUid: (d['toUid'] as String?) ?? '',
      toName: (d['toName'] as String?) ?? 'Player',
      toUsername: (d['toUsername'] as String?) ?? '',
      toShortId:
          (d['toShortId'] as String?) ??
          computeShortId((d['toUid'] as String?) ?? ''),
      status: (d['status'] as String?) ?? 'pending',
      source: (d['source'] as String?) ?? 'search',
      updatedAt: ts is Timestamp ? ts.toDate() : null,
    );
  }
}

class PlayerSearchResult {
  final String uid;
  final String shortId;
  final String name;
  final String username;
  final String avatarUrl;
  final int elo;
  final String rank;
  final bool isFriend;
  final String requestStatus; // 'none' | 'outgoing' | 'incoming'
  final String
  presenceStatus; // 'online' | 'searching' | 'in_game' | 'away' | 'offline'

  const PlayerSearchResult({
    required this.uid,
    required this.shortId,
    required this.name,
    required this.username,
    required this.avatarUrl,
    required this.elo,
    required this.rank,
    required this.isFriend,
    required this.requestStatus,
    required this.presenceStatus,
  });

  factory PlayerSearchResult.fromJson(Map<String, dynamic> j) {
    final uid = (j['uid'] as String?) ?? '';
    return PlayerSearchResult(
      uid: uid,
      shortId: (j['shortId'] as String?) ?? computeShortId(uid),
      name: (j['name'] as String?) ?? 'Player',
      username: (j['username'] as String?) ?? '',
      avatarUrl: (j['avatarUrl'] as String?) ?? '',
      elo: (j['elo'] as num?)?.toInt() ?? 0,
      rank: (j['rank'] as String?) ?? 'UNRANKED',
      isFriend: j['isFriend'] == true,
      requestStatus: (j['requestStatus'] as String?) ?? 'none',
      presenceStatus: (j['presenceStatus'] as String?) ?? 'offline',
    );
  }
}

class AppNotification {
  final String id;
  final String type;
  final String fromUid;
  final String fromName;
  final String title;
  final String body;
  final Map<String, dynamic> payload;
  final bool read;
  final bool actionable;
  final String status;
  final DateTime? createdAt;

  const AppNotification({
    required this.id,
    required this.type,
    required this.fromUid,
    required this.fromName,
    required this.title,
    required this.body,
    required this.payload,
    required this.read,
    required this.actionable,
    required this.status,
    this.createdAt,
  });

  factory AppNotification.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    final ts = d['createdAt'];
    final pl = d['payload'];
    return AppNotification(
      id: (d['id'] as String?) ?? doc.id,
      type: (d['type'] as String?) ?? '',
      fromUid: (d['fromUid'] as String?) ?? '',
      fromName: (d['fromName'] as String?) ?? 'Player',
      title: (d['title'] as String?) ?? 'Notification',
      body: (d['body'] as String?) ?? '',
      payload: pl is Map ? Map<String, dynamic>.from(pl) : const {},
      read: d['read'] == true,
      actionable: d['actionable'] == true,
      status: (d['status'] as String?) ?? 'active',
      createdAt: ts is Timestamp ? ts.toDate() : null,
    );
  }
}

/// Service bridging Firestore read-only social streams and Render REST APIs.
class FriendsService {
  static final FriendsService _instance = FriendsService._internal();
  factory FriendsService() => _instance;
  FriendsService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<Map<String, String>?> _authHeaders() async {
    final token = await FirebaseHelper().getIdToken();
    if (token == null || token.isEmpty) return null;
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  Uri _uri(String path) => Uri.parse('${ApiConfig.realtimeHttpBaseUrl}$path');

  // ---------- Firestore Streams (Read-Only) ----------

  Stream<List<FriendEntry>> streamFriends(String uid) {
    return _firestore
        .collection('connections')
        .doc(uid)
        .collection('friends')
        .orderBy('addedAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(FriendEntry.fromDoc).toList());
  }

  Stream<List<FriendRequestEntry>> streamIncomingRequests(String uid) {
    return _firestore
        .collection('friend_requests')
        .where('toUid', isEqualTo: uid)
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .map((snap) => snap.docs.map(FriendRequestEntry.fromDoc).toList());
  }

  Stream<List<FriendRequestEntry>> streamOutgoingRequests(String uid) {
    return _firestore
        .collection('friend_requests')
        .where('fromUid', isEqualTo: uid)
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .map((snap) => snap.docs.map(FriendRequestEntry.fromDoc).toList());
  }

  Stream<List<AppNotification>> streamNotifications(String uid) {
    return _firestore
        .collection('notifications')
        .doc(uid)
        .collection('items')
        .orderBy('createdAt', descending: true)
        .limit(30)
        .snapshots()
        .map((snap) => snap.docs.map(AppNotification.fromDoc).toList());
  }

  Future<void> markNotificationRead(String uid, String notifId) async {
    try {
      await _firestore
          .collection('notifications')
          .doc(uid)
          .collection('items')
          .doc(notifId)
          .update({'read': true});
    } catch (_) {}
  }

  // ---------- Render REST API Calls ----------

  Future<Map<String, dynamic>> fetchPresenceBatch(List<String> uids) async {
    if (uids.isEmpty) return const {};
    final headers = await _authHeaders();
    if (headers == null) return const {};
    try {
      final resp = await http
          .post(
            _uri(ApiConfig.presenceBatchEndpoint),
            headers: headers,
            body: jsonEncode({'uids': uids}),
          )
          .timeout(const Duration(seconds: 20));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final statuses = data['statuses'];
        return statuses is Map ? Map<String, dynamic>.from(statuses) : const {};
      }
    } catch (e) {
      debugPrint('[FriendsService] fetchPresenceBatch error: $e');
    }
    return const {};
  }

  Future<List<PlayerSearchResult>> searchPlayers(String query) async {
    final headers = await _authHeaders();
    if (headers == null) return const [];
    try {
      final uri = _uri(ApiConfig.searchPlayersEndpoint)
          .replace(queryParameters: {'q': query.trim(), 'limit': '25'});
      final resp = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 40));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final raw = data['results'];
        if (raw is List) {
          return raw
              .whereType<Map>()
              .map(
                (e) =>
                    PlayerSearchResult.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList();
        }
      }
    } catch (e) {
      debugPrint('[FriendsService] searchPlayers error: $e');
    }
    return const [];
  }

  Future<Map<String, dynamic>> sendFriendRequest(
    String toUid, {
    String source = 'search',
  }) async {
    final headers = await _authHeaders();
    if (headers == null) return {'error': 'Sign in required'};
    try {
      final resp = await http
          .post(
            _uri(ApiConfig.friendRequestEndpoint),
            headers: headers,
            body: jsonEncode({'toUid': toUid, 'source': source}),
          )
          .timeout(const Duration(seconds: 40));
      return Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
    } catch (e) {
      return {'error': 'Network error: $e'};
    }
  }

  Future<Map<String, dynamic>> respondFriendRequest(
    String requestId,
    String action, // 'accept' | 'reject' | 'cancel'
  ) async {
    final headers = await _authHeaders();
    if (headers == null) return {'error': 'Sign in required'};
    try {
      final resp = await http
          .post(
            _uri(ApiConfig.friendRespondEndpoint),
            headers: headers,
            body: jsonEncode({'requestId': requestId, 'action': action}),
          )
          .timeout(const Duration(seconds: 40));
      return Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
    } catch (e) {
      return {'error': 'Network error: $e'};
    }
  }

  Future<bool> removeFriend(String friendUid) async {
    final headers = await _authHeaders();
    if (headers == null) return false;
    try {
      final resp = await http
          .delete(
            _uri('${ApiConfig.friendRemovePrefix}$friendUid'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 30));
      return resp.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>> sendMatchInvite({
    required String toUid,
    required String timeControl,
    bool isRated = false,
    String? socketId,
  }) async {
    final headers = await _authHeaders();
    if (headers == null) return {'error': 'Sign in required'};
    try {
      final resp = await http
          .post(
            _uri(ApiConfig.inviteSendEndpoint),
            headers: headers,
            body: jsonEncode({
              'toUid': toUid,
              'timeControl': timeControl,
              'isRated': isRated,
              'socketId': ?socketId,
            }),
          )
          .timeout(const Duration(seconds: 45));
      return Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
    } catch (e) {
      return {'error': 'Network error: $e'};
    }
  }

  Future<Map<String, dynamic>> respondMatchInvite({
    required String inviteId,
    required String action, // 'accept' | 'decline' | 'cancel'
    String? socketId,
  }) async {
    final headers = await _authHeaders();
    if (headers == null) return {'error': 'Sign in required'};
    try {
      final resp = await http
          .post(
            _uri(ApiConfig.inviteRespondEndpoint),
            headers: headers,
            body: jsonEncode({
              'inviteId': inviteId,
              'action': action,
              'socketId': ?socketId,
            }),
          )
          .timeout(const Duration(seconds: 45));
      return Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
    } catch (e) {
      return {'error': 'Network error: $e'};
    }
  }

  Future<Map<String, dynamic>> createQrRoom({
    required String timeControl,
    String? displayName,
    bool isRated = false,
    String? socketId,
  }) async {
    final headers = await _authHeaders();
    if (headers == null) return {'error': 'Sign in required'};
    try {
      final resp = await http
          .post(
            _uri(ApiConfig.qrRoomEndpoint),
            headers: headers,
            body: jsonEncode({
              'timeControl': timeControl,
              'isRated': isRated,
              'displayName': ?displayName,
              'socketId': ?socketId,
            }),
          )
          .timeout(const Duration(seconds: 45));
      return Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
    } catch (e) {
      return {'error': 'Network error: $e'};
    }
  }

  Future<Map<String, dynamic>> pingMatchmaking({
    required String timeControl,
    required bool isRated,
    String? displayName,
    String? socketId,
  }) async {
    final headers = await _authHeaders();
    if (headers == null) return {'error': 'Sign in required'};
    try {
      final resp = await http
          .post(
            _uri(ApiConfig.matchmakingPingEndpoint),
            headers: headers,
            body: jsonEncode({
              'timeControl': timeControl,
              'isRated': isRated,
              'displayName': ?displayName,
              'socketId': ?socketId,
            }),
          )
          .timeout(const Duration(seconds: 45));
      return Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
    } catch (e) {
      return {'error': 'Network error: $e'};
    }
  }

  Future<void> cancelMatchmaking() async {
    final headers = await _authHeaders();
    if (headers == null) return;
    try {
      await http
          .post(_uri(ApiConfig.matchmakingCancelEndpoint), headers: headers)
          .timeout(const Duration(seconds: 15));
    } catch (_) {}
  }
}
