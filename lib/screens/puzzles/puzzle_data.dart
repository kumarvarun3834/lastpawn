import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/engine/models/board_square.dart';

class PuzzleZone {
  final int index;
  final String title;
  final String subtitle;
  final Color accentColor;
  final int startStage;
  final int endStage;
  final IconData icon;

  const PuzzleZone({
    required this.index,
    required this.title,
    required this.subtitle,
    required this.accentColor,
    required this.startStage,
    required this.endStage,
    required this.icon,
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

  const PuzzleStage({
    required this.stageNumber,
    required this.title,
    required this.goal,
    required this.zoneIndex,
    required this.fen,
    required this.solutionUci,
    required this.hintText,
    this.isBlackToMove = false,
  });

  PuzzleZone get zone => puzzleZones[zoneIndex];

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

PuzzleStage getPuzzleStage(int stageNumber) {
  return puzzleStages.firstWhere(
    (s) => s.stageNumber == stageNumber,
    orElse: () => puzzleStages.first,
  );
}

class PuzzleProgressStore {
  static const String _prefsKey = 'puzzle_stage_stars_v1';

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

  static int highestUnlockedStage(Map<int, int> stars) {
    for (final stage in puzzleStages) {
      if ((stars[stage.stageNumber] ?? 0) == 0) {
        return stage.stageNumber;
      }
    }
    return puzzleStages.length;
  }

  static bool isStageUnlocked(int stageNumber, Map<int, int> stars) {
    if (stageNumber <= 1) return true;
    return stageNumber <= highestUnlockedStage(stars);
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

  static int maxTotalStars() => puzzleStages.length * 3;

  static Future<void> reset() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsKey);
  }
}
