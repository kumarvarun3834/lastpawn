import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';

class ChessApiService {
  final http.Client _client;

  ChessApiService({http.Client? client}) : _client = client ?? http.Client();

  /// Checks server health status
  Future<bool> checkHealth() async {
    try {
      final response = await _client
          .get(Uri.parse('${ApiConfig.httpBaseUrl}${ApiConfig.healthEndpoint}'))
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['status'] == 'UP';
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  /// Requests Stockfish Bot Move from Flask backend
  Future<Map<String, dynamic>> getBotMove({
    required String fen,
    String difficulty = 'medium',
    int timeLimitMs = 500,
  }) async {
    try {
      final response = await _client
          .post(
            Uri.parse('${ApiConfig.httpBaseUrl}${ApiConfig.botMoveEndpoint}'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'fen': fen,
              'difficulty': difficulty,
              'timeLimitMs': timeLimitMs,
            }),
          )
          .timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } else {
        return {
          'error': 'SERVER_ERROR',
          'message': 'HTTP ${response.statusCode}: ${response.body}',
        };
      }
    } catch (e) {
      return {'error': 'NETWORK_ERROR', 'message': e.toString()};
    }
  }

  /// Requests Post-Match PGN Analysis from Stockfish backend
  Future<Map<String, dynamic>> analyzeGame({
    required String pgn,
    String? userId,
    int depth = 12,
  }) async {
    try {
      final bodyMap = <String, dynamic>{'pgn': pgn, 'depth': depth};
      if (userId != null) {
        bodyMap['userId'] = userId;
      }

      final response = await _client
          .post(
            Uri.parse('${ApiConfig.httpBaseUrl}${ApiConfig.analyzeEndpoint}'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(bodyMap),
          )
          .timeout(const Duration(seconds: 30));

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
      return {'error': 'NETWORK_ERROR', 'message': e.toString()};
    }
  }
}
