import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/engine/chess_board.dart';
import '../../core/engine/models/board_square.dart';
import '../../core/engine/models/game_status.dart';
import '../../core/engine/models/piece.dart';

class PuzzleZone {
  final int index;
  final String title;
  final String subtitle;
  final Color accentColor;
  final int startStage;
  final int endStage;
  final IconData icon;
  final bool isEndless;

  const PuzzleZone({
    required this.index,
    required this.title,
    required this.subtitle,
    required this.accentColor,
    required this.startStage,
    required this.endStage,
    required this.icon,
    this.isEndless = false,
  });

  int get stageCount => endStage - startStage + 1;
  int get maxStars => stageCount * 3;
}

class PuzzleStage {
  final int stageNumber;
  final String title;
  final String goal;
  final int zoneIndex;
  final String fen;
  final List<String> solutionUci;
  final String hintText;
  final bool isBlackToMove;
  final bool isEndless;

  const PuzzleStage({
    required this.stageNumber,
    required this.title,
    required this.goal,
    required this.zoneIndex,
    required this.fen,
    required this.solutionUci,
    required this.hintText,
    this.isBlackToMove = false,
    this.isEndless = false,
  });

  PuzzleZone get zone => getPuzzleZone(zoneIndex);

  bool get isMultiMove => solutionUci.length > 1;

  BoardSquare? sourceSquareAt(int step) {
    if (step < 0 || step >= solutionUci.length) return null;
    final uci = solutionUci[step];
    if (uci.length < 4) return null;
    final file = uci.codeUnitAt(0) - 'a'.codeUnitAt(0);
    final rankNum = int.tryParse(uci[1]);
    if (rankNum == null) return null;
    final sq = BoardSquare(8 - rankNum, file);
    return sq.isValid ? sq : null;
  }

  BoardSquare? targetSquareAt(int step) {
    if (step < 0 || step >= solutionUci.length) return null;
    final uci = solutionUci[step];
    if (uci.length < 4) return null;
    final file = uci.codeUnitAt(2) - 'a'.codeUnitAt(0);
    final rankNum = int.tryParse(uci[3]);
    if (rankNum == null) return null;
    final sq = BoardSquare(8 - rankNum, file);
    return sq.isValid ? sq : null;
  }
}

const int stagesPerZone = 6;

const List<PuzzleZone> puzzleZones = [
  PuzzleZone(
    index: 0,
    title: "PAWN'S AWAKENING",
    subtitle: 'Foundational mating nets & back rank attacks',
    accentColor: Color(0xFF10B981),
    startStage: 1,
    endStage: 6,
    icon: Icons.shield_outlined,
  ),
  PuzzleZone(
    index: 1,
    title: "KNIGHT'S LABYRINTH",
    subtitle: 'Smothered mates, forks & tactical traps',
    accentColor: Color(0xFFF59E0B),
    startStage: 7,
    endStage: 12,
    icon: Icons.psychology_outlined,
  ),
  PuzzleZone(
    index: 2,
    title: 'ROYAL CITADEL',
    subtitle: 'Multi-move combinations & endgame mastery',
    accentColor: Color(0xFFA855F7),
    startStage: 13,
    endStage: 18,
    icon: Icons.castle_outlined,
  ),
];

const List<Color> _endlessAccents = [
  Color(0xFFD4AF37),
  Color(0xFF06B6D4),
  Color(0xFF10B981),
  Color(0xFFF59E0B),
  Color(0xFFA855F7),
  Color(0xFFEF4444),
];

PuzzleZone getPuzzleZone(int zoneIndex) {
  if (zoneIndex >= 0 && zoneIndex < puzzleZones.length) {
    return puzzleZones[zoneIndex];
  }
  final endlessIdx = zoneIndex - puzzleZones.length + 1;
  final start = zoneIndex * stagesPerZone + 1;
  final end = start + stagesPerZone - 1;
  return PuzzleZone(
    index: zoneIndex,
    title: 'ENDLESS TIER $endlessIdx',
    subtitle: 'Mirrored & flipped tactical challenges',
    accentColor: _endlessAccents[(endlessIdx - 1) % _endlessAccents.length],
    startStage: start,
    endStage: end,
    icon: Icons.all_inclusive_rounded,
    isEndless: true,
  );
}

const List<PuzzleStage> puzzleStages = [
  // Zone 1 — Pawn's Awakening (Stages 1–6)
  PuzzleStage(
    stageNumber: 1,
    title: 'Back Rank Basics',
    goal: 'Mate in 1',
    zoneIndex: 0,
    fen: '6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1',
    solutionUci: ['d1d8'],
    hintText: 'Slide your rook to the 8th rank to trap the king.',
  ),
  PuzzleStage(
    stageNumber: 2,
    title: 'Queen Corridor',
    goal: 'Mate in 1',
    zoneIndex: 0,
    fen: '6k1/5ppp/8/8/8/8/4QPPP/6K1 w - - 0 1',
    solutionUci: ['e2e8'],
    hintText: 'Deliver check along the open e-file back rank.',
  ),
  PuzzleStage(
    stageNumber: 3,
    title: 'Scholar Finish',
    goal: 'Mate in 1',
    zoneIndex: 0,
    fen: 'r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4',
    solutionUci: ['h5f7'],
    hintText: 'Your bishop supports the queen against f7.',
  ),
  PuzzleStage(
    stageNumber: 4,
    title: 'Kiss of Death',
    goal: 'Mate in 1',
    zoneIndex: 0,
    fen: '7k/6pp/6N1/8/8/8/5QPP/6K1 w - - 0 1',
    solutionUci: ['f2f8'],
    hintText: 'The knight covers escape squares from g6.',
  ),
  PuzzleStage(
    stageNumber: 5,
    title: 'Corner Trap',
    goal: 'Mate in 1',
    zoneIndex: 0,
    fen: '7k/5Q2/6K1/8/8/8/8/8 w - - 0 1',
    solutionUci: ['f7g7'],
    hintText: 'Step your queen right beside the king, guarded by your king.',
  ),
  PuzzleStage(
    stageNumber: 6,
    title: 'Double Rook Ladder',
    goal: 'Mate in 1',
    zoneIndex: 0,
    fen: '6k1/R7/8/8/8/8/8/1R4K1 w - - 0 1',
    solutionUci: ['b1b8'],
    hintText: 'Your rook on the 7th cuts off the king—finish on the 8th.',
  ),

  // Zone 2 — Knight's Labyrinth (Stages 7–12)
  PuzzleStage(
    stageNumber: 7,
    title: 'Smothered Mate',
    goal: 'Mate in 1',
    zoneIndex: 1,
    fen: '6rk/6pp/8/6N1/8/8/8/6K1 w - - 0 1',
    solutionUci: ['g5f7'],
    hintText:
        'The black king is boxed in by its own pieces—leap in with the knight.',
  ),
  PuzzleStage(
    stageNumber: 8,
    title: 'Arabian Mate',
    goal: 'Mate in 1',
    zoneIndex: 1,
    fen: '7k/6R1/5N2/8/8/8/8/6K1 w - - 0 1',
    solutionUci: ['g7g8'],
    hintText: 'Knight and rook team up perfectly in the corner.',
  ),
  PuzzleStage(
    stageNumber: 9,
    title: 'Foolish King',
    goal: 'Black to move • Mate in 1',
    zoneIndex: 1,
    fen: 'rnbqkbnr/pppp1ppp/8/4p3/6P1/5P2/PPPPP2P/RNBQKBNR b KQkq - 0 2',
    solutionUci: ['d8h4'],
    hintText: 'Exploit the wide-open diagonal to White’s king.',
    isBlackToMove: true,
  ),
  PuzzleStage(
    stageNumber: 10,
    title: 'Knight Fork',
    goal: 'Win the Queen',
    zoneIndex: 1,
    fen: '4k3/8/8/3N4/4q3/8/8/K7 w - - 0 1',
    solutionUci: ['d5c7'],
    hintText: 'Find the knight jump that attacks both king and queen.',
  ),
  PuzzleStage(
    stageNumber: 11,
    title: 'Opposition Mate',
    goal: 'Mate in 1',
    zoneIndex: 1,
    fen: '4k3/8/4K3/8/8/8/8/R7 w - - 0 1',
    solutionUci: ['a1a8'],
    hintText: 'Direct king opposition cuts off the entire 7th rank.',
  ),
  PuzzleStage(
    stageNumber: 12,
    title: 'Queen & Bishop',
    goal: 'Mate in 1',
    zoneIndex: 1,
    fen: 'r1bqk2r/pppp1ppp/2n5/2b1p3/2B1P3/5Q2/PPPP1PPP/RNB1K1NR w KQkq - 4 4',
    solutionUci: ['f3f7'],
    hintText: 'Target the vulnerable f7 pawn with checkmate.',
  ),

  // Zone 3 — Royal Citadel (Stages 13–18)
  PuzzleStage(
    stageNumber: 13,
    title: 'Epaulette Mate',
    goal: 'Mate in 1',
    zoneIndex: 2,
    fen: '3rkr2/8/8/8/8/4Q3/4R3/6K1 w - - 0 1',
    solutionUci: ['e3e7'],
    hintText: 'Both rooks block the king’s side squares—march the queen in.',
  ),
  PuzzleStage(
    stageNumber: 14,
    title: 'Rook Pair Mate',
    goal: 'Mate in 2',
    zoneIndex: 2,
    fen: '5rk1/5ppp/8/8/8/8/4RPPP/4R1K1 w - - 0 1',
    solutionUci: ['e2e8', 'f8e8', 'e1e8'],
    hintText: 'Challenge the back rank with a rook sacrifice first.',
  ),
  PuzzleStage(
    stageNumber: 15,
    title: 'Back Rank Exchange',
    goal: 'Mate in 1',
    zoneIndex: 2,
    fen: '3r2k1/5ppp/8/8/8/8/3R1PPP/4R1K1 w - - 0 1',
    solutionUci: ['d2d8'],
    hintText: 'Capture the defending rook while your e-file rook backs you up.',
  ),
  PuzzleStage(
    stageNumber: 16,
    title: 'Queen Infiltration',
    goal: 'Mate in 1',
    zoneIndex: 2,
    fen: '6k1/5ppp/8/8/8/8/Q4PPP/3R2K1 w - - 0 1',
    solutionUci: ['a2a8'],
    hintText: 'Infiltrate the back rank along the a-file.',
  ),
  PuzzleStage(
    stageNumber: 17,
    title: 'Dovetail Mate',
    goal: 'Mate in 1',
    zoneIndex: 2,
    fen: '7k/6p1/6Kp/8/8/8/5Q2/8 w - - 0 1',
    solutionUci: ['f2f8'],
    hintText: 'Strike the back rank while your king seals the exit.',
  ),
  PuzzleStage(
    stageNumber: 18,
    title: 'Crown Finale',
    goal: 'Mate in 2',
    zoneIndex: 2,
    fen: '3r2k1/5ppp/8/8/8/8/4QPPP/4R1K1 w - - 0 1',
    solutionUci: ['e2e8', 'd8e8', 'e1e8'],
    hintText: 'Lure the rook away with a bold queen sacrifice on e8.',
  ),
];

String _transformFen(
  String fen, {
  required bool mirrorFiles,
  required bool flipColors,
}) {
  final parts = fen.split(' ');
  final rows = parts[0].split('/');

  final newRows = List<String>.filled(8, '');
  for (int r = 0; r < 8; r++) {
    final srcRow = flipColors ? rows[7 - r] : rows[r];
    final expanded = <String>[];
    for (int i = 0; i < srcRow.length; i++) {
      final ch = srcRow[i];
      final digit = int.tryParse(ch);
      if (digit != null) {
        expanded.addAll(List.filled(digit, '.'));
      } else {
        expanded.add(ch);
      }
    }
    if (mirrorFiles) {
      expanded.setAll(0, expanded.reversed.toList());
    }
    final buf = StringBuffer();
    int empty = 0;
    for (final cell in expanded) {
      if (cell == '.') {
        empty++;
      } else {
        if (empty > 0) {
          buf.write(empty);
          empty = 0;
        }
        if (flipColors) {
          final isUpper = cell == cell.toUpperCase();
          buf.write(isUpper ? cell.toLowerCase() : cell.toUpperCase());
        } else {
          buf.write(cell);
        }
      }
    }
    if (empty > 0) buf.write(empty);
    newRows[r] = buf.toString();
  }

  final turnPart = parts.length > 1 ? parts[1] : 'w';
  final newTurn = flipColors ? (turnPart == 'w' ? 'b' : 'w') : turnPart;
  return '${newRows.join('/')} $newTurn - - 0 1';
}

String _transformUci(
  String uci, {
  required bool mirrorFiles,
  required bool flipColors,
}) {
  final lower = uci.trim().toLowerCase();
  if (lower.length < 4) return lower;
  int fromFile = lower.codeUnitAt(0) - 'a'.codeUnitAt(0);
  int fromRank = int.parse(lower[1]);
  int toFile = lower.codeUnitAt(2) - 'a'.codeUnitAt(0);
  int toRank = int.parse(lower[3]);

  if (mirrorFiles) {
    fromFile = 7 - fromFile;
    toFile = 7 - toFile;
  }
  if (flipColors) {
    fromRank = 9 - fromRank;
    toRank = 9 - toRank;
  }

  final suffix = lower.length > 4 ? lower.substring(4) : '';
  return '${String.fromCharCode('a'.codeUnitAt(0) + fromFile)}$fromRank'
      '${String.fromCharCode('a'.codeUnitAt(0) + toFile)}$toRank$suffix';
}

bool _verifyPuzzleSolution({
  required String fen,
  required List<String> solutionUci,
  required bool expectCheckmate,
}) {
  try {
    final board = ChessBoard()..loadFen(fen);
    if (board.findKing(PieceColor.white) == null ||
        board.findKing(PieceColor.black) == null) {
      return false;
    }
    if (board.isInCheck(board.currentTurn)) return false;

    for (final uci in solutionUci) {
      if (!board.makeMoveFromUci(uci)) return false;
    }
    if (expectCheckmate) {
      return board.getGameStatus() == GameStatus.checkmate;
    }
    return true;
  } catch (_) {
    return false;
  }
}

/// Generates a deterministic, rules-verified endless puzzle for [stageNumber] >= 19
/// (or a randomized one when [seedOverride] is supplied).
PuzzleStage generateEndlessPuzzle(int stageNumber, {int? seedOverride}) {
  final rng = math.Random(seedOverride ?? (stageNumber * 7919 + 104729));
  final zoneIndex = (stageNumber - 1) ~/ stagesPerZone;

  // Exclude castling/en-passant opening positions? Wait: transforming keeps them legal
  // without castling rights. Pick from templates that remain 100% pure under symmetry!
  final candidates = List<PuzzleStage>.from(puzzleStages)..shuffle(rng);

  for (final template in candidates) {
    final mirrorFiles = rng.nextBool();
    final flipColors = rng.nextBool();

    // Ensure every endless puzzle feels fresh by picking at least one symmetry flip
    final effectiveMirror = (!mirrorFiles && !flipColors) ? true : mirrorFiles;
    final fen = _transformFen(
      template.fen,
      mirrorFiles: effectiveMirror,
      flipColors: flipColors,
    );
    final moves = template.solutionUci
        .map(
          (m) => _transformUci(
            m,
            mirrorFiles: effectiveMirror,
            flipColors: flipColors,
          ),
        )
        .toList();

    final isBlack = flipColors
        ? !template.isBlackToMove
        : template.isBlackToMove;
    final isMate = template.goal.toLowerCase().contains('mate');
    final verified = _verifyPuzzleSolution(
      fen: fen,
      solutionUci: moves,
      expectCheckmate: isMate,
    );

    if (verified) {
      final baseGoal = template.isMultiMove
          ? 'Mate in 2'
          : (isMate ? 'Mate in 1' : 'Win the Queen');
      final goalText = isBlack ? 'Black to move • $baseGoal' : baseGoal;
      return PuzzleStage(
        stageNumber: stageNumber,
        title: template.title,
        goal: goalText,
        zoneIndex: zoneIndex,
        fen: fen,
        solutionUci: moves,
        hintText: template.hintText,
        isBlackToMove: isBlack,
        isEndless: true,
      );
    }
  }

  // Guaranteed safe fallback (mirrored Back Rank Basics)
  final fallback = puzzleStages.first;
  return PuzzleStage(
    stageNumber: stageNumber,
    title: fallback.title,
    goal: fallback.goal,
    zoneIndex: zoneIndex,
    fen: _transformFen(fallback.fen, mirrorFiles: true, flipColors: false),
    solutionUci: fallback.solutionUci
        .map((m) => _transformUci(m, mirrorFiles: true, flipColors: false))
        .toList(),
    hintText: fallback.hintText,
    isBlackToMove: false,
    isEndless: true,
  );
}

PuzzleStage getPuzzleStage(int stageNumber) {
  if (stageNumber >= 1 && stageNumber <= puzzleStages.length) {
    return puzzleStages[stageNumber - 1];
  }
  return generateEndlessPuzzle(math.max(stageNumber, puzzleStages.length + 1));
}

List<PuzzleStage> getStagesForZone(int zoneIndex) {
  final zone = getPuzzleZone(zoneIndex);
  return [
    for (int s = zone.startStage; s <= zone.endStage; s++) getPuzzleStage(s),
  ];
}

class PuzzleXpStats {
  final int xp;
  final int streak;
  final int bestStreak;
  final int solvedCount;

  const PuzzleXpStats({
    this.xp = 0,
    this.streak = 0,
    this.bestStreak = 0,
    this.solvedCount = 0,
  });

  static const int xpPerLevel = 100;

  int get level => (xp ~/ xpPerLevel) + 1;
  int get xpInCurrentLevel => xp % xpPerLevel;
  double get levelProgress => xpInCurrentLevel / xpPerLevel;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is PuzzleXpStats &&
            other.xp == xp &&
            other.streak == streak &&
            other.bestStreak == bestStreak &&
            other.solvedCount == solvedCount;
  }

  @override
  int get hashCode => Object.hash(xp, streak, bestStreak, solvedCount);
}

class PuzzleRewardSummary {
  final int xpDelta;
  final int baseXp;
  final int streakBonus;
  final int speedBonus;
  final String speedTier;
  final int solveTimeMs;
  final int streakCount;
  final int totalXp;
  final int level;

  const PuzzleRewardSummary({
    required this.xpDelta,
    required this.baseXp,
    required this.streakBonus,
    required this.speedBonus,
    required this.speedTier,
    required this.solveTimeMs,
    required this.streakCount,
    this.totalXp = 0,
    this.level = 1,
  });

  factory PuzzleRewardSummary.compute({
    required int solveTimeMs,
    required int streakCount,
    required int mistakes,
    required bool usedHint,
  }) {
    final cleanSolve = mistakes == 0 && !usedHint;
    final inStreak = cleanSolve && streakCount >= 2;
    const baseXp = 1;
    final streakBonus = inStreak ? 1 : 0;

    int speedBonus = 0;
    String speedTier = 'normal';
    if (solveTimeMs >= 400 && solveTimeMs < 3000 && inStreak) {
      speedBonus = 10;
      speedTier = 'blitz_streak_3s';
    } else if (solveTimeMs >= 400 && solveTimeMs < 5000) {
      speedBonus = 5;
      speedTier = 'fast_5s';
    }

    return PuzzleRewardSummary(
      xpDelta: baseXp + streakBonus + speedBonus,
      baseXp: baseXp,
      streakBonus: streakBonus,
      speedBonus: speedBonus,
      speedTier: speedTier,
      solveTimeMs: solveTimeMs,
      streakCount: streakCount,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is PuzzleRewardSummary &&
            other.xpDelta == xpDelta &&
            other.baseXp == baseXp &&
            other.streakBonus == streakBonus &&
            other.speedBonus == speedBonus &&
            other.speedTier == speedTier &&
            other.solveTimeMs == solveTimeMs &&
            other.streakCount == streakCount &&
            other.totalXp == totalXp &&
            other.level == level;
  }

  @override
  int get hashCode => Object.hash(
    xpDelta,
    baseXp,
    streakBonus,
    speedBonus,
    speedTier,
    solveTimeMs,
    streakCount,
    totalXp,
    level,
  );
}

class PuzzleProgressStore {
  static const String _prefsKey = 'puzzle_stage_stars_v1';
  static const String _xpPrefsKey = 'puzzle_local_xp_v1';

  static Future<Map<int, int>> loadStars() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final result = <int, int>{};
      decoded.forEach((key, value) {
        final stage = int.tryParse(key);
        final stars = (value as num?)?.toInt();
        if (stage != null && stars != null && stars > 0) {
          result[stage] = stars.clamp(1, 3);
        }
      });
      return result;
    } catch (_) {
      return {};
    }
  }

  static Future<PuzzleXpStats> loadXpStats() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_xpPrefsKey);
    if (raw == null || raw.isEmpty) return const PuzzleXpStats();
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return PuzzleXpStats(
        xp: (decoded['xp'] as num?)?.toInt() ?? 0,
        streak: (decoded['streak'] as num?)?.toInt() ?? 0,
        bestStreak: (decoded['bestStreak'] as num?)?.toInt() ?? 0,
        solvedCount: (decoded['solvedCount'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return const PuzzleXpStats();
    }
  }

  /// Saves earned puzzle XP & streak locally via SharedPreferences (no cloud writes).
  static Future<PuzzleXpStats> addLocalXp({
    required int xpDelta,
    required bool cleanSolve,
  }) async {
    final current = await loadXpStats();
    final nextStreak = cleanSolve ? current.streak + 1 : 0;
    final nextBest = math.max(current.bestStreak, nextStreak);
    final updated = PuzzleXpStats(
      xp: math.max(0, current.xp + xpDelta),
      streak: nextStreak,
      bestStreak: nextBest,
      solvedCount: current.solvedCount + 1,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _xpPrefsKey,
      jsonEncode({
        'xp': updated.xp,
        'streak': updated.streak,
        'bestStreak': updated.bestStreak,
        'solvedCount': updated.solvedCount,
      }),
    );
    return updated;
  }

  static Future<void> resetLocalStreak() async {
    final current = await loadXpStats();
    if (current.streak == 0) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _xpPrefsKey,
      jsonEncode({
        'xp': current.xp,
        'streak': 0,
        'bestStreak': current.bestStreak,
        'solvedCount': current.solvedCount,
      }),
    );
  }

  static Future<Map<int, int>> saveStageStars(
    int stageNumber,
    int stars,
  ) async {
    final clamped = stars.clamp(1, 3);
    final current = await loadStars();
    final previous = current[stageNumber] ?? 0;
    if (clamped > previous) {
      current[stageNumber] = clamped;
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(
        current.map((k, v) => MapEntry(k.toString(), v)),
      );
      await prefs.setString(_prefsKey, encoded);
    }
    return current;
  }

  /// Endless unlock progression: returns the first uncleared stage (1, 2, ... ∞).
  static int highestUnlockedStage(Map<int, int> stars) {
    int stage = 1;
    while ((stars[stage] ?? 0) > 0) {
      stage++;
    }
    return stage;
  }

  static bool isStageUnlocked(int stageNumber, Map<int, int> stars) {
    if (stageNumber <= 1) return true;
    return stageNumber <= highestUnlockedStage(stars);
  }

  /// Always shows the 3 base zones plus all unlocked endless tiers and 1 horizon tier.
  static int visibleZoneCount(Map<int, int> stars) {
    final highest = highestUnlockedStage(stars);
    final highestZoneIndex = (highest - 1) ~/ stagesPerZone;
    return math.max(puzzleZones.length, highestZoneIndex + 2);
  }

  static int totalStars(Map<int, int> stars) {
    return stars.values.fold(0, (sum, value) => sum + value);
  }

  static int zoneStars(Map<int, int> stars, PuzzleZone zone) {
    int sum = 0;
    for (int s = zone.startStage; s <= zone.endStage; s++) {
      sum += stars[s] ?? 0;
    }
    return sum;
  }

  static Future<void> reset() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsKey);
    await prefs.remove(_xpPrefsKey);
  }
}
