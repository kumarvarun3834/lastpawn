import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../engine/chess_board.dart';
import '../engine/models/game_status.dart';
import 'firebase_helper.dart';

enum BotCheckState { pending, checking, ok, warn, failed }

class BotPreflightState {
  final BotCheckState boardEngine;
  final BotCheckState serverHealth;
  final BotCheckState botWarmup;
  final BotCheckState matchSync;
  final String? activeHost;
  final bool stockfishAvailable;
  final bool usingLocalFallback;
  final int? latencyMs;
  final String statusNote;
  final Map<String, dynamic>? warmedOpeningMove;

  const BotPreflightState({
    this.boardEngine = BotCheckState.pending,
    this.serverHealth = BotCheckState.pending,
    this.botWarmup = BotCheckState.pending,
    this.matchSync = BotCheckState.pending,
    this.activeHost,
    this.stockfishAvailable = false,
    this.usingLocalFallback = false,
    this.latencyMs,
    this.statusNote = 'Preparing system checks...',
    this.warmedOpeningMove,
  });

  bool get isComplete =>
      boardEngine != BotCheckState.pending &&
      boardEngine != BotCheckState.checking &&
      serverHealth != BotCheckState.pending &&
      serverHealth != BotCheckState.checking &&
      botWarmup != BotCheckState.pending &&
      botWarmup != BotCheckState.checking &&
      matchSync != BotCheckState.pending &&
      matchSync != BotCheckState.checking;

  bool get hasHardFailure => boardEngine == BotCheckState.failed;

  String get shortHostLabel {
    if (usingLocalFallback || activeHost == null) return 'Local Dart Engine';
    final uri = Uri.tryParse(activeHost!);
    return uri?.host ?? activeHost!;
  }

  BotPreflightState copyWith({
    BotCheckState? boardEngine,
    BotCheckState? serverHealth,
    BotCheckState? botWarmup,
    BotCheckState? matchSync,
    String? activeHost,
    bool? stockfishAvailable,
    bool? usingLocalFallback,
    int? latencyMs,
    String? statusNote,
    Map<String, dynamic>? warmedOpeningMove,
  }) {
    return BotPreflightState(
      boardEngine: boardEngine ?? this.boardEngine,
      serverHealth: serverHealth ?? this.serverHealth,
      botWarmup: botWarmup ?? this.botWarmup,
      matchSync: matchSync ?? this.matchSync,
      activeHost: activeHost ?? this.activeHost,
      stockfishAvailable: stockfishAvailable ?? this.stockfishAvailable,
      usingLocalFallback: usingLocalFallback ?? this.usingLocalFallback,
      latencyMs: latencyMs ?? this.latencyMs,
      statusNote: statusNote ?? this.statusNote,
      warmedOpeningMove: warmedOpeningMove ?? this.warmedOpeningMove,
    );
  }
}

class ChessApiService {
  final http.Client _client;

  ChessApiService({http.Client? client}) : _client = client ?? http.Client();

  /// Orders candidate hosts starting with the currently active host, then remaining hosts.
  List<String> _candidateBaseUrls() {
    final all = ApiConfig.backendBaseUrls;
    final active = ApiConfig.httpBaseUrl;
    return [active, ...all.where((u) => u != active)];
  }

  /// True when an HTTP status code suggests the host is down / out of credits / unreachable.
  bool _shouldFailoverStatus(int statusCode) {
    return statusCode == 402 || statusCode == 404 || statusCode >= 500;
  }

  /// Runs pre-game system checks and warms up the selected bot before the clock starts.
  /// Never blocks play indefinitely: falls back to local Dart engine if all remote hosts fail.
  Future<BotPreflightState> runBotPreflight({
    String difficulty = 'medium',
    String? botId,
    required void Function(BotPreflightState state) onProgress,
  }) async {
    var state = const BotPreflightState(
      boardEngine: BotCheckState.checking,
      statusNote: 'Verifying board rules engine...',
    );
    onProgress(state);

    // 1. Local board rules & move generation check
    bool boardOk = false;
    try {
      final probe = ChessBoard();
      boardOk = probe.getAllLegalMoves(probe.currentTurn).length == 20;
    } catch (e) {
      debugPrint('[Preflight] Board engine check failed: $e');
    }

    state = state.copyWith(
      boardEngine: boardOk ? BotCheckState.ok : BotCheckState.failed,
      serverHealth: BotCheckState.checking,
      statusNote: boardOk
          ? 'Checking Stockfish backend health...'
          : 'Board rules engine failed sanity check.',
    );
    onProgress(state);

    if (!boardOk) {
      return state.copyWith(
        serverHealth: BotCheckState.failed,
        botWarmup: BotCheckState.failed,
        matchSync: BotCheckState.warn,
      );
    }

    // 2. Backend health & Stockfish availability check across failover tiers
    String? healthyHost;
    bool stockfishAvailable = false;
    int? healthLatencyMs;

    for (final baseUrl in _candidateBaseUrls()) {
      final url = '$baseUrl${ApiConfig.healthEndpoint}';
      final sw = Stopwatch()..start();
      try {
        final response = await _client
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 6));
        sw.stop();
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          final healthy =
              data['status'] == 'UP' ||
              data['status'] == 'ok' ||
              data['status'] == 'ONLINE';
          if (healthy) {
            ApiConfig.setActiveBackend(baseUrl);
            healthyHost = baseUrl;
            stockfishAvailable = data['stockfishAvailable'] != false;
            healthLatencyMs = sw.elapsedMilliseconds;
            break;
          }
        }
      } catch (e) {
        sw.stop();
        debugPrint('[Preflight] GET $url failed: $e');
      }
    }

    final bool remoteHealthy = healthyHost != null;
    state = state.copyWith(
      serverHealth: remoteHealthy
          ? (stockfishAvailable ? BotCheckState.ok : BotCheckState.warn)
          : BotCheckState.warn,
      activeHost: healthyHost,
      stockfishAvailable: stockfishAvailable,
      latencyMs: healthLatencyMs,
      botWarmup: BotCheckState.checking,
      statusNote: remoteHealthy
          ? 'Waking up ${botId != null && botId.isNotEmpty ? botId.toUpperCase() : difficulty.toUpperCase()} bot...'
          : 'Server unreachable — warming local fallback engine...',
    );
    onProgress(state);

    // 3. Bot engine warm-up on the starting FEN (also doubles as opening move when player is Black!)
    Map<String, dynamic>? warmupMove;
    bool usingLocalFallback = false;
    final startingFen = ChessBoard().toFen();
    final warmupSw = Stopwatch()..start();
    try {
      final res = await getBotMove(
        fen: startingFen,
        difficulty: difficulty,
        botId: botId,
        timeLimitMs: 400,
      );
      warmupSw.stop();
      if (res.containsKey('san') && res['bestMove'] != null) {
        warmupMove = res;
        usingLocalFallback = res['fallback'] == true;
      } else {
        usingLocalFallback = true;
      }
    } catch (e) {
      warmupSw.stop();
      debugPrint('[Preflight] Bot warm-up error: $e');
      usingLocalFallback = true;
    }

    state = state.copyWith(
      botWarmup: usingLocalFallback ? BotCheckState.warn : BotCheckState.ok,
      usingLocalFallback: usingLocalFallback,
      activeHost: usingLocalFallback ? null : ApiConfig.httpBaseUrl,
      latencyMs: warmupSw.elapsedMilliseconds,
      warmedOpeningMove: warmupMove,
      matchSync: BotCheckState.checking,
      statusNote: 'Checking match history sync...',
    );
    onProgress(state);

    // 4. Match sync / auth check (non-blocking)
    bool syncReady = false;
    try {
      final token = await FirebaseHelper().getIdToken();
      syncReady = token != null && token.isNotEmpty;
    } catch (e) {
      debugPrint('[Preflight] Auth check skipped: $e');
    }

    final finalStatusNote = usingLocalFallback
        ? 'Offline mode active — ready with Local Engine'
        : 'All systems ready (${warmupSw.elapsedMilliseconds}ms)';

    state = state.copyWith(
      matchSync: syncReady ? BotCheckState.ok : BotCheckState.warn,
      statusNote: finalStatusNote,
    );
    onProgress(state);
    return state;
  }

  /// Checks server health status across primary (Fly.io), secondary (Railway), and backup (Render).
  Future<bool> checkHealth() async {
    for (final baseUrl in _candidateBaseUrls()) {
      final url = '$baseUrl${ApiConfig.healthEndpoint}';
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
          final healthy =
              data['status'] == 'UP' ||
              data['status'] == 'ok' ||
              data['status'] == 'ONLINE';
          if (healthy) {
            ApiConfig.setActiveBackend(baseUrl);
            return true;
          }
        }
      } catch (e) {
        debugPrint('[API ERROR] GET $url -> $e');
      }
    }
    return false;
  }

  /// Calculates a local Dart engine move if all remote servers are offline.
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

  /// Requests Stockfish Bot Move with Fly.io -> Railway -> Render -> local Dart failover.
  Future<Map<String, dynamic>> getBotMove({
    required String fen,
    String difficulty = 'medium',
    String? botId,
    int timeLimitMs = 500,
  }) async {
    final payload = <String, dynamic>{
      'fen': fen,
      'difficulty': difficulty,
      'timeLimitMs': timeLimitMs,
    };
    if (botId != null && botId.isNotEmpty) {
      payload['botId'] = botId;
    }

    for (final baseUrl in _candidateBaseUrls()) {
      final url = '$baseUrl${ApiConfig.botMoveEndpoint}';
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
          ApiConfig.setActiveBackend(baseUrl);
          return jsonDecode(response.body) as Map<String, dynamic>;
        } else if (!_shouldFailoverStatus(response.statusCode)) {
          return jsonDecode(response.body) as Map<String, dynamic>;
        } else {
          debugPrint(
            '[API FAILOVER] $baseUrl returned HTTP ${response.statusCode}. Trying next host.',
          );
        }
      } catch (e) {
        debugPrint('[API FAILOVER] POST $url -> $e. Trying next host.');
      }
    }

    debugPrint(
      '[API ERROR] All remote hosts unavailable. Executing resilient local fallback move.',
    );
    return _calculateLocalFallbackMove(fen);
  }

  /// Requests Post-Match PGN Analysis with Fly.io -> Railway -> Render failover.
  Future<Map<String, dynamic>> analyzeGame({
    required String pgn,
    String? userId,
    int depth = 12,
  }) async {
    final bodyMap = <String, dynamic>{'pgn': pgn, 'depth': depth};
    if (userId != null) {
      bodyMap['userId'] = userId;
    }

    Object? lastError;

    for (final baseUrl in _candidateBaseUrls()) {
      final url = '$baseUrl${ApiConfig.analyzeEndpoint}';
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
          ApiConfig.setActiveBackend(baseUrl);
          return jsonDecode(response.body) as Map<String, dynamic>;
        } else if (response.statusCode == 429) {
          return {
            'error': 'QUOTA_EXCEEDED',
            'message': 'Daily free analysis quota reached (3/3). Upgrade to unlock unlimited.',
          };
        } else if (!_shouldFailoverStatus(response.statusCode)) {
          return {
            'error': 'SERVER_ERROR',
            'message': 'HTTP ${response.statusCode}: ${response.body}',
          };
        } else {
          lastError = 'HTTP ${response.statusCode}: ${response.body}';
          debugPrint(
            '[API FAILOVER] $baseUrl returned HTTP ${response.statusCode}. Trying next host.',
          );
        }
      } catch (e) {
        lastError = e;
        debugPrint('[API FAILOVER] POST $url -> $e. Trying next host.');
      }
    }

    return {
      'error': 'NETWORK_ERROR',
      'message': (lastError ?? 'All backend hosts unreachable').toString(),
    };
  }

  /// Records a completed match and updates isolated `stats/{uid}` via backend Admin SDK.
  /// Backend keeps full move details for the newest 10 matches and auto-cleans older moves.
  Future<Map<String, dynamic>> recordMatch({
    required String idToken,
    required String playerColor, // 'white' or 'black'
    required String winner, // 'white', 'black', or 'draw'
    required String reason,
    required String timeControl,
    required String finalFen,
    required String pgn,
    required List<Map<String, dynamic>> moves,
    required String playerName,
    required String opponentName,
    int? opponentElo,
    bool updateStats = true,
  }) async {
    final payload = <String, dynamic>{
      'playerColor': playerColor,
      'winner': winner,
      'reason': reason,
      'timeControl': timeControl,
      'finalFen': finalFen,
      'pgn': pgn,
      'moves': moves,
      'playerName': playerName,
      'opponentName': opponentName,
      'updateStats': updateStats,
    };
    if (opponentElo != null) {
      payload['opponentElo'] = opponentElo;
    }

    Object? lastError;

    for (final baseUrl in _candidateBaseUrls()) {
      final url = '$baseUrl${ApiConfig.recordMatchEndpoint}';
      debugPrint('[API REQUEST] POST $url (match record)');

      try {
        final response = await _client
            .post(
              Uri.parse(url),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $idToken',
              },
              body: jsonEncode(payload),
            )
            .timeout(const Duration(seconds: 15));

        debugPrint(
          '[API RESPONSE] POST $url -> HTTP ${response.statusCode}: ${response.body}',
        );

        if (response.statusCode == 200 || response.statusCode == 201) {
          ApiConfig.setActiveBackend(baseUrl);
          return jsonDecode(response.body) as Map<String, dynamic>;
        } else if (!_shouldFailoverStatus(response.statusCode)) {
          return {
            'error': 'SERVER_ERROR',
            'statusCode': response.statusCode,
            'message': response.body,
          };
        } else {
          lastError = 'HTTP ${response.statusCode}: ${response.body}';
          debugPrint(
            '[API FAILOVER] $baseUrl returned HTTP ${response.statusCode}. Trying next host.',
          );
        }
      } catch (e) {
        lastError = e;
        debugPrint('[API FAILOVER] POST $url -> $e. Trying next host.');
      }
    }

    return {
      'error': 'NETWORK_ERROR',
      'message': (lastError ?? 'All backend hosts unreachable').toString(),
    };
  }
}
