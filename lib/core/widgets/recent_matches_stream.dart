import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../services/firebase_helper.dart';
import '../theme/app_colors.dart';

/// Formatted view model for a single `matches/{matchId}` summary document.
class FormattedMatchSummary {
  final String matchId;
  final String opponent;
  final String matchType; // 'Bot' or 'Online'
  final String timeControl;
  final String shortResult; // 'Won' | 'Lost' | 'Draw'
  final String badgeResult; // 'VICTORY' | 'DEFEAT' | 'DRAW'
  final Color resultColor;
  final String relativeTime;
  final String pgn;
  final String pgnSnippet;
  final int totalMoves;
  final bool movesCleaned;

  const FormattedMatchSummary({
    required this.matchId,
    required this.opponent,
    required this.matchType,
    required this.timeControl,
    required this.shortResult,
    required this.badgeResult,
    required this.resultColor,
    required this.relativeTime,
    required this.pgn,
    required this.pgnSnippet,
    required this.totalMoves,
    required this.movesCleaned,
  });

  factory FormattedMatchSummary.fromMap(
    Map<String, dynamic> data, {
    required String currentUid,
  }) {
    final whiteUid = (data['whiteUid'] as String?) ?? '';
    final blackUid = (data['blackUid'] as String?) ?? '';
    final whitePlayer = (data['whitePlayer'] as String?)?.trim();
    final blackPlayer = (data['blackPlayer'] as String?)?.trim();
    final winner = ((data['winner'] as String?) ?? 'draw').toLowerCase();
    final rawTimeControl = ((data['timeControl'] as String?) ?? '10+0').trim();
    final isWhite =
        whiteUid == currentUid ||
        (blackUid != currentUid && whiteUid.isNotEmpty);

    final opponent = isWhite
        ? (blackPlayer?.isNotEmpty == true ? blackPlayer! : 'Opponent')
        : (whitePlayer?.isNotEmpty == true ? whitePlayer! : 'Opponent');

    final isBot =
        whiteUid.isEmpty ||
        blackUid.isEmpty ||
        rawTimeControl.toLowerCase().contains('bot');
    final matchType = isBot ? 'Bot' : 'Online';

    final String shortResult;
    final String badgeResult;
    final Color resultColor;
    if (winner == 'draw') {
      shortResult = 'Draw';
      badgeResult = 'DRAW';
      resultColor = AppColors.warning;
    } else {
      final playerWon =
          (winner == 'white' && isWhite) || (winner == 'black' && !isWhite);
      if (playerWon) {
        shortResult = 'Won';
        badgeResult = 'VICTORY';
        resultColor = AppColors.success;
      } else {
        shortResult = 'Lost';
        badgeResult = 'DEFEAT';
        resultColor = AppColors.error;
      }
    }

    final totalMoves = (data['totalMoves'] as num?)?.toInt() ?? 0;
    final pgn = ((data['pgn'] as String?) ?? '').trim();
    final pgnSnippet = _buildPgnSnippet(pgn, totalMoves);
    final movesCleaned = (data['movesCleaned'] as bool?) ?? false;
    final relativeTime = _formatTimestamp(data['timestamp']);

    return FormattedMatchSummary(
      matchId: (data['matchId'] as String?) ?? '',
      opponent: opponent,
      matchType: matchType,
      timeControl: rawTimeControl,
      shortResult: shortResult,
      badgeResult: badgeResult,
      resultColor: resultColor,
      relativeTime: relativeTime,
      pgn: pgn,
      pgnSnippet: pgnSnippet,
      totalMoves: totalMoves,
      movesCleaned: movesCleaned,
    );
  }

  static String _buildPgnSnippet(String pgn, int totalMoves) {
    if (pgn.isNotEmpty) {
      if (pgn.length <= 56) return pgn;
      return '${pgn.substring(0, 56).trimRight()}…';
    }
    if (totalMoves > 0) return '$totalMoves moves played';
    return 'Match summary saved';
  }

  static String _formatTimestamp(dynamic raw) {
    DateTime? dt;
    if (raw is Timestamp) {
      dt = raw.toDate();
    } else if (raw is DateTime) {
      dt = raw;
    }
    if (dt == null) return 'Just now';

    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return '${diff.inDays}d ago';

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[dt.month - 1]} ${dt.day}, ${dt.year}';
  }
}

/// Streams and resolves up to the user's last 10 played matches from Firestore.
class RecentMatchesStream extends StatefulWidget {
  final int limit;
  final Widget Function(
    BuildContext context,
    List<FormattedMatchSummary> matches,
  )
  builder;
  final Widget Function(BuildContext context, String message)? emptyBuilder;

  const RecentMatchesStream({
    super.key,
    this.limit = FirebaseHelper.maxRecentMatches,
    required this.builder,
    this.emptyBuilder,
  });

  @override
  State<RecentMatchesStream> createState() => _RecentMatchesStreamState();
}

class _RecentMatchesStreamState extends State<RecentMatchesStream> {
  String _cachedKey = '';
  Future<List<Map<String, dynamic>>>? _cachedSummariesFuture;

  Future<List<Map<String, dynamic>>> _getSummaries(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    final key = docs.map((d) => d.id).join(',');
    if (_cachedSummariesFuture == null || _cachedKey != key) {
      _cachedKey = key;
      _cachedSummariesFuture = FirebaseHelper().fetchMatchSummariesFromRefs(
        docs,
        limit: widget.limit,
      );
    }
    return _cachedSummariesFuture!;
  }

  Widget _buildMessage(BuildContext context, String message) {
    if (widget.emptyBuilder != null) {
      return widget.emptyBuilder!(context, message);
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        message,
        style: const TextStyle(color: AppColors.ivoryMuted, fontSize: 13),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final firebase = FirebaseHelper();

    return StreamBuilder<User?>(
      stream: firebase.authStateChanges,
      initialData: firebase.currentUser,
      builder: (context, authSnap) {
        final user = authSnap.data;
        if (user == null || user.isAnonymous) {
          return _buildMessage(
            context,
            'Sign in to track your last ${widget.limit} matches.',
          );
        }

        final uid = user.uid;
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: firebase.streamUserMatchRefs(uid, limit: widget.limit),
          builder: (context, refSnap) {
            if (refSnap.hasError) {
              return _buildMessage(context, 'Unable to load recent matches.');
            }
            if (refSnap.connectionState == ConnectionState.waiting &&
                !refSnap.hasData) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.gold,
                    ),
                  ),
                ),
              );
            }

            final refDocs = refSnap.data?.docs ?? const [];
            if (refDocs.isEmpty) {
              return _buildMessage(
                context,
                'No matches played yet. Finish a bot or online game to see it here.',
              );
            }

            return FutureBuilder<List<Map<String, dynamic>>>(
              future: _getSummaries(refDocs),
              builder: (context, sumSnap) {
                if (sumSnap.connectionState == ConnectionState.waiting &&
                    !sumSnap.hasData) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.gold,
                        ),
                      ),
                    ),
                  );
                }

                final rawSummaries = sumSnap.data ?? const [];
                if (rawSummaries.isEmpty) {
                  return _buildMessage(context, 'No match summaries found.');
                }

                final formatted = rawSummaries
                    .take(widget.limit)
                    .map(
                      (m) => FormattedMatchSummary.fromMap(m, currentUid: uid),
                    )
                    .toList();
                return widget.builder(context, formatted);
              },
            );
          },
        );
      },
    );
  }
}
