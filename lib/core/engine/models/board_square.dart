class BoardSquare {
  final int rank; // 0..7 (0 = rank 8, 7 = rank 1)
  final int file; // 0..7 (0 = file a, 7 = file h)

  const BoardSquare(this.rank, this.file);

  bool get isValid => rank >= 0 && rank < 8 && file >= 0 && file < 8;

  String get algebraic {
    final fileChar = String.fromCharCode('a'.codeUnitAt(0) + file);
    final rankNum = 8 - rank;
    return '$fileChar$rankNum';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BoardSquare &&
          runtimeType == other.runtimeType &&
          rank == other.rank &&
          file == other.file;

  @override
  int get hashCode => rank.hashCode ^ file.hashCode;

  @override
  String toString() => algebraic;
}
