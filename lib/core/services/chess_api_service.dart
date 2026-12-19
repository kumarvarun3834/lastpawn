import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';

class ChessApiService {
  final http.Client _client;

  ChessApiService({http.Client? client}) : _client = client ?? http.Client();

  /// Checks server health status
  Future<bool> checkHealth() async {
    final url = '${ApiConfig.httpBaseUrl}${ApiConfig.healthEndpoint}';
    debugPrint('[API REQUEST] GET $url');
    try {
      final response = await _client
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 5));

      debugPrint(
        '[API RESPONSE] GET $url -> HTTP ${response.statusCode}: ${response.body}',
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['status'] == 'UP' ||
            data['status'] == 'ok' ||
            data['status'] == 'ONLINE';
      }
      return false;
    } catch (e) {
      debugPrint('[API ERROR] GET $url -> $e');
      return false;
    }
  }

  /// Requests Stockfish Bot Move from Flask backend
  Future<Map<String, dynamic>> getBotMove({
    required String fen,
    String difficulty = 'medium',
    String? botId,
    int timeLimitMs = 500,
  }) async {
    final url = '${ApiConfig.httpBaseUrl}${ApiConfig.botMoveEndpoint}';
    final payload = <String, dynamic>{
      'fen': fen,
      'difficulty': difficulty,
      'timeLimitMs': timeLimitMs,
    };
    if (botId != null && botId.isNotEmpty) {
      payload['botId'] = botId;
    }
    debugPrint('[API REQUEST] POST $url -> ${jsonEncode(payload)}');

    try {
      final response = await _client
          .post(
            Uri.parse(url),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 8));

      debugPrint(
        '[API RESPONSE] POST $url -> HTTP ${response.statusCode}: ${response.body}',
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } else {
        return {
          'error': 'SERVER_ERROR',
          'message': 'HTTP ${response.statusCode}: ${response.body}',
        };
      }
    } catch (e) {
      debugPrint('[API ERROR] POST $url -> $e');
      return {'error': 'NETWORK_ERROR', 'message': e.toString()};
    }
  }

  /// Requests Post-Match PGN Analysis from Stockfish backend
  Future<Map<String, dynamic>> analyzeGame({
    required String pgn,
    String? userId,
    int depth = 12,
  }) async {
    final url = '${ApiConfig.httpBaseUrl}${ApiConfig.analyzeEndpoint}';
    final bodyMap = <String, dynamic>{'pgn': pgn, 'depth': depth};
    if (userId != null) {
      bodyMap['userId'] = userId;
    }

    debugPrint('[API REQUEST] POST $url -> ${jsonEncode(bodyMap)}');

    try {
      final response = await _client
          .post(
            Uri.parse(url),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(bodyMap),
          )
          .timeout(const Duration(seconds: 30));

      debugPrint(
        '[API RESPONSE] POST $url -> HTTP ${response.statusCode}: ${response.body}',
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } else if (response.statusCode == 429) {
        return {
          'error': 'QUOTA_EXCEEDED',
          'message': 'Daily free analysis quota reached (3/3). Upgrade to unlock unlimited.',
        };
      } else {
        return {
          'error': 'SERVER_ERROR',
          'message': 'HTTP ${response.statusCode}: ${response.body}',
        };
      }
    } catch (e) {
      debugPrint('[API ERROR] POST $url -> $e');
      return {'error': 'NETWORK_ERROR', 'message': e.toString()};
    }
  }
}
