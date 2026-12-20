import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../engine/chess_board.dart';
import '../engine/models/game_status.dart';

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

  /// Calculates a local Dart engine move if the remote server is offline or returns 404
  Map<String, dynamic> _calculateLocalFallbackMove(String fen) {
    try {
      final board = ChessBoard()..loadFen(fen);
      final legalMoves = board.getAllLegalMoves(board.currentTurn);
      if (legalMoves.isNotEmpty) {
        final capturesAndChecks = legalMoves.where((m) {
          final targetPiece = board.getPiece(m.to);
          return targetPiece != null || board.isInCheck(board.currentTurn);
        }).toList();

        final chosenMove =
            capturesAndChecks.isNotEmpty && Random().nextDouble() > 0.35
            ? (capturesAndChecks..shuffle()).first
            : (legalMoves..shuffle()).first;

        board.makeMove(chosenMove);
        return {
          'bestMove': chosenMove.toUci(),
          'san': chosenMove.san,
          'fen': board.toFen(),
          'isCheckmate': board.getGameStatus() == GameStatus.checkmate,
          'isDraw': board.getGameStatus() == GameStatus.stalemate,
          'fallback': true,
        };
      }
    } catch (e) {
      debugPrint('[ChessApiService] Local fallback error: $e');
    }
    return {'error': 'NO_LEGAL_MOVES', 'message': 'No legal moves available'};
  }

  /// Requests Stockfish Bot Move from Flask backend with automatic local fallback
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
        debugPrint(
          '[API ERROR] Server returned HTTP ${response.statusCode}. Executing resilient local fallback move.',
        );
        return _calculateLocalFallbackMove(fen);
      }
    } catch (e) {
      debugPrint(
        '[API ERROR] POST $url -> $e. Executing resilient local fallback move.',
      );
      return _calculateLocalFallbackMove(fen);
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
