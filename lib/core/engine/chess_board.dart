import 'models/board_square.dart';
import 'models/chess_move.dart';
import 'models/game_status.dart';
import 'models/piece.dart';

class ChessBoard {
  late List<List<Piece?>> grid;
  PieceColor currentTurn = PieceColor.white;
  BoardSquare? enPassantTarget;
  List<ChessMove> moveHistory = [];
  List<Piece> capturedWhitePieces = []; // Black pieces captured by White
  List<Piece> capturedBlackPieces = []; // White pieces captured by Black

  ChessBoard() {
    reset();
  }

  /// Creates an empty 8x8 board (used during pre-match unified color roll).
  ChessBoard.empty() {
    grid = List.generate(8, (_) => List.filled(8, null));
    currentTurn = PieceColor.white;
    enPassantTarget = null;
    moveHistory = [];
    capturedWhitePieces = [];
    capturedBlackPieces = [];
  }

  void reset() {
    grid = List.generate(8, (_) => List.filled(8, null));
    currentTurn = PieceColor.white;
    enPassantTarget = null;
    moveHistory = [];
    capturedWhitePieces = [];
    capturedBlackPieces = [];

    // Initialize Black pieces (ranks 0 & 1)
    grid[0][0] = const Piece(type: PieceType.rook, color: PieceColor.black);
    grid[0][1] = const Piece(type: PieceType.knight, color: PieceColor.black);
    grid[0][2] = const Piece(type: PieceType.bishop, color: PieceColor.black);
    grid[0][3] = const Piece(type: PieceType.queen, color: PieceColor.black);
    grid[0][4] = const Piece(type: PieceType.king, color: PieceColor.black);
    grid[0][5] = const Piece(type: PieceType.bishop, color: PieceColor.black);
    grid[0][6] = const Piece(type: PieceType.knight, color: PieceColor.black);
    grid[0][7] = const Piece(type: PieceType.rook, color: PieceColor.black);
    for (int col = 0; col < 8; col++) {
      grid[1][col] = const Piece(type: PieceType.pawn, color: PieceColor.black);
    }

    // Initialize White pieces (ranks 6 & 7)
    for (int col = 0; col < 8; col++) {
      grid[6][col] = const Piece(type: PieceType.pawn, color: PieceColor.white);
    }
    grid[7][0] = const Piece(type: PieceType.rook, color: PieceColor.white);
    grid[7][1] = const Piece(type: PieceType.knight, color: PieceColor.white);
    grid[7][2] = const Piece(type: PieceType.bishop, color: PieceColor.white);
    grid[7][3] = const Piece(type: PieceType.queen, color: PieceColor.white);
    grid[7][4] = const Piece(type: PieceType.king, color: PieceColor.white);
    grid[7][5] = const Piece(type: PieceType.bishop, color: PieceColor.white);
    grid[7][6] = const Piece(type: PieceType.knight, color: PieceColor.white);
    grid[7][7] = const Piece(type: PieceType.rook, color: PieceColor.white);
  }

  Piece? getPiece(BoardSquare square) {
    if (!square.isValid) return null;
    return grid[square.rank][square.file];
  }

  void setPiece(BoardSquare square, Piece? piece) {
    if (square.isValid) {
      grid[square.rank][square.file] = piece;
    }
  }

  BoardSquare? findKing(PieceColor color) {
    for (int r = 0; r < 8; r++) {
      for (int c = 0; c < 8; c++) {
        final p = grid[r][c];
        if (p != null && p.type == PieceType.king && p.color == color) {
          return BoardSquare(r, c);
        }
      }
    }
    return null;
  }

  bool isSquareAttacked(BoardSquare square, PieceColor attackerColor) {
    for (int r = 0; r < 8; r++) {
      for (int c = 0; c < 8; c++) {
        final piece = grid[r][c];
        if (piece != null && piece.color == attackerColor) {
          final from = BoardSquare(r, c);
          final pseudoMoves = getPseudoLegalMoves(from, ignoreCastling: true);
          if (pseudoMoves.any((m) => m.to == square)) {
            return true;
          }
        }
      }
    }
    return false;
  }

  bool isInCheck(PieceColor color) {
    final kingSquare = findKing(color);
    if (kingSquare == null) return false;
    final opponentColor = color == PieceColor.white
        ? PieceColor.black
        : PieceColor.white;
    return isSquareAttacked(kingSquare, opponentColor);
  }

  List<ChessMove> getLegalMoves(BoardSquare square) {
    final piece = getPiece(square);
    if (piece == null || piece.color != currentTurn) return [];

    final pseudoMoves = getPseudoLegalMoves(square);
    final legalMoves = <ChessMove>[];

    for (final move in pseudoMoves) {
      // Simulate move
      final backupGrid = _cloneGrid();
      final backupEnPassant = enPassantTarget;

      _applyMoveInternal(move);

      if (!isInCheck(piece.color)) {
        legalMoves.add(move);
      }

      // Undo move
      grid = backupGrid;
      enPassantTarget = backupEnPassant;
    }

    return legalMoves;
  }

  List<ChessMove> getAllLegalMoves(PieceColor color) {
    final moves = <ChessMove>[];
    for (int r = 0; r < 8; r++) {
      for (int c = 0; c < 8; c++) {
        final piece = grid[r][c];
        if (piece != null && piece.color == color) {
          moves.addAll(getLegalMoves(BoardSquare(r, c)));
        }
      }
    }
    return moves;
  }

  GameStatus getGameStatus() {
    final legalMoves = getAllLegalMoves(currentTurn);
    final inCheck = isInCheck(currentTurn);

    if (legalMoves.isEmpty) {
      return inCheck ? GameStatus.checkmate : GameStatus.stalemate;
    }
    return GameStatus.active;
  }

  bool makeMove(ChessMove move) {
    final legalMoves = getLegalMoves(move.from);
    final matches = legalMoves.where((m) => m.to == move.to).toList();

    if (matches.isEmpty) {
      return false;
    }

    final legalMatch = move.promotion != null
        ? matches.firstWhere(
            (m) => m.promotion == move.promotion,
            orElse: () => matches.first,
          )
        : matches.first;
    final validMove = move.san.isNotEmpty && move.san != legalMatch.san
        ? ChessMove(
            from: legalMatch.from,
            to: legalMatch.to,
            piece: legalMatch.piece,
            capturedPiece: legalMatch.capturedPiece,
            promotion: legalMatch.promotion,
            isEnPassant: legalMatch.isEnPassant,
            isCastling: legalMatch.isCastling,
            san: move.san,
          )
        : legalMatch;

    _applyMoveInternal(validMove);

    // Record captures
    if (validMove.capturedPiece != null) {
      if (currentTurn == PieceColor.white) {
        capturedWhitePieces.add(validMove.capturedPiece!);
      } else {
        capturedBlackPieces.add(validMove.capturedPiece!);
      }
    }

    moveHistory.add(validMove);

    // Update turn
    currentTurn = currentTurn == PieceColor.white
        ? PieceColor.black
        : PieceColor.white;
    return true;
  }

  void _applyMoveInternal(ChessMove move) {
    final piece = move.piece.copyWith(hasMoved: true);

    // Clear old square
    setPiece(move.from, null);

    // En Passant capture
    if (move.isEnPassant) {
      final captureRank = move.from.rank;
      setPiece(BoardSquare(captureRank, move.to.file), null);
    }

    // Castling rook move
    if (move.isCastling) {
      if (move.to.file == 6) {
        // Kingside
        final rook = getPiece(BoardSquare(move.from.rank, 7));
        setPiece(BoardSquare(move.from.rank, 7), null);
        setPiece(
          BoardSquare(move.from.rank, 5),
          rook?.copyWith(hasMoved: true),
        );
      } else if (move.to.file == 2) {
        // Queenside
        final rook = getPiece(BoardSquare(move.from.rank, 0));
        setPiece(BoardSquare(move.from.rank, 0), null);
        setPiece(
          BoardSquare(move.from.rank, 3),
          rook?.copyWith(hasMoved: true),
        );
      }
    }

    // Pawn Promotion
    if (move.promotion != null) {
      setPiece(
        move.to,
        Piece(type: move.promotion!, color: piece.color, hasMoved: true),
      );
    } else {
      setPiece(move.to, piece);
    }

    // Update En Passant target
    if (piece.type == PieceType.pawn &&
        (move.from.rank - move.to.rank).abs() == 2) {
      enPassantTarget = BoardSquare(
        (move.from.rank + move.to.rank) ~/ 2,
        move.from.file,
      );
    } else {
      enPassantTarget = null;
    }
  }

  List<ChessMove> getPseudoLegalMoves(
    BoardSquare from, {
    bool ignoreCastling = false,
  }) {
    final piece = getPiece(from);
    if (piece == null) return [];

    final moves = <ChessMove>[];
    final color = piece.color;
    final enemyColor = color == PieceColor.white
        ? PieceColor.black
        : PieceColor.white;

    switch (piece.type) {
      case PieceType.pawn:
        final direction = color == PieceColor.white ? -1 : 1;
        final startRank = color == PieceColor.white ? 6 : 1;

        // One step forward
        final oneForward = BoardSquare(from.rank + direction, from.file);
        if (oneForward.isValid && getPiece(oneForward) == null) {
          _addPawnMove(moves, from, oneForward, piece, null);

          // Two steps forward
          final twoForward = BoardSquare(from.rank + 2 * direction, from.file);
          if (from.rank == startRank && getPiece(twoForward) == null) {
            _addPawnMove(moves, from, twoForward, piece, null);
          }
        }

        // Standard & En Passant Captures / Attacks
        for (final dc in [-1, 1]) {
          final target = BoardSquare(from.rank + direction, from.file + dc);
          if (target.isValid) {
            if (ignoreCastling) {
              // When evaluating attacked squares for king safety / checkmate, pawns control both diagonals
              moves.add(
                ChessMove(from: from, to: target, piece: piece, san: ''),
              );
            } else {
              final targetPiece = getPiece(target);
              if (targetPiece != null && targetPiece.color == enemyColor) {
                _addPawnMove(moves, from, target, piece, targetPiece);
              } else if (enPassantTarget != null && target == enPassantTarget) {
                final epCaptured = Piece(
                  type: PieceType.pawn,
                  color: enemyColor,
                );
                moves.add(
                  ChessMove(
                    from: from,
                    to: target,
                    piece: piece,
                    capturedPiece: epCaptured,
                    isEnPassant: true,
                    san: '${from.algebraic[0]}x${target.algebraic}',
                  ),
                );
              }
            }
          }
        }
        break;

      case PieceType.knight:
        const offsets = [
          [-2, -1],
          [-2, 1],
          [-1, -2],
          [-1, 2],
          [1, -2],
          [1, 2],
          [2, -1],
          [2, 1],
        ];
        for (final o in offsets) {
          final target = BoardSquare(from.rank + o[0], from.file + o[1]);
          if (target.isValid) {
            final destPiece = getPiece(target);
            if (destPiece == null || destPiece.color == enemyColor) {
              moves.add(
                ChessMove(
                  from: from,
                  to: target,
                  piece: piece,
                  capturedPiece: destPiece,
                  san: 'N${destPiece != null ? "x" : ""}${target.algebraic}',
                ),
              );
            }
          }
        }
        break;

      case PieceType.bishop:
        _addSlidingMoves(moves, from, piece, enemyColor, [
          [-1, -1],
          [-1, 1],
          [1, -1],
          [1, 1],
        ]);
        break;

      case PieceType.rook:
        _addSlidingMoves(moves, from, piece, enemyColor, [
          [-1, 0],
          [1, 0],
          [0, -1],
          [0, 1],
        ]);
        break;

      case PieceType.queen:
        _addSlidingMoves(moves, from, piece, enemyColor, [
          [-1, -1],
          [-1, 1],
          [1, -1],
          [1, 1],
          [-1, 0],
          [1, 0],
          [0, -1],
          [0, 1],
        ]);
        break;

      case PieceType.king:
        const offsets = [
          [-1, -1],
          [-1, 0],
          [-1, 1],
          [0, -1],
          [0, 1],
          [1, -1],
          [1, 0],
          [1, 1],
        ];
        for (final o in offsets) {
          final target = BoardSquare(from.rank + o[0], from.file + o[1]);
          if (target.isValid) {
            final destPiece = getPiece(target);
            if (destPiece == null || destPiece.color == enemyColor) {
              moves.add(
                ChessMove(
                  from: from,
                  to: target,
                  piece: piece,
                  capturedPiece: destPiece,
                  san: 'K${destPiece != null ? "x" : ""}${target.algebraic}',
                ),
              );
            }
          }
        }

        // Castling
        if (!ignoreCastling && !piece.hasMoved && !isInCheck(color)) {
          // Kingside (h-rook)
          final rookH = getPiece(BoardSquare(from.rank, 7));
          if (rookH != null &&
              rookH.type == PieceType.rook &&
              !rookH.hasMoved) {
            if (getPiece(BoardSquare(from.rank, 5)) == null &&
                getPiece(BoardSquare(from.rank, 6)) == null &&
                !isSquareAttacked(BoardSquare(from.rank, 5), enemyColor) &&
                !isSquareAttacked(BoardSquare(from.rank, 6), enemyColor)) {
              moves.add(
                ChessMove(
                  from: from,
                  to: BoardSquare(from.rank, 6),
                  piece: piece,
                  isCastling: true,
                  san: 'O-O',
                ),
              );
            }
          }

          // Queenside (a-rook)
          final rookA = getPiece(BoardSquare(from.rank, 0));
          if (rookA != null &&
              rookA.type == PieceType.rook &&
              !rookA.hasMoved) {
            if (getPiece(BoardSquare(from.rank, 1)) == null &&
                getPiece(BoardSquare(from.rank, 2)) == null &&
                getPiece(BoardSquare(from.rank, 3)) == null &&
                !isSquareAttacked(BoardSquare(from.rank, 2), enemyColor) &&
                !isSquareAttacked(BoardSquare(from.rank, 3), enemyColor)) {
              moves.add(
                ChessMove(
                  from: from,
                  to: BoardSquare(from.rank, 2),
                  piece: piece,
                  isCastling: true,
                  san: 'O-O-O',
                ),
              );
            }
          }
        }
        break;
    }

    return moves;
  }

  void _addPawnMove(
    List<ChessMove> moves,
    BoardSquare from,
    BoardSquare to,
    Piece piece,
    Piece? captured,
  ) {
    final promotionRank = piece.color == PieceColor.white ? 0 : 7;
    final isCapture = captured != null;
    final capPrefix = isCapture ? '${from.algebraic[0]}x' : '';

    if (to.rank == promotionRank) {
      for (final type in [
        PieceType.queen,
        PieceType.rook,
        PieceType.bishop,
        PieceType.knight,
      ]) {
        final pSymbol = Piece(type: type, color: piece.color).letter;
        moves.add(
          ChessMove(
            from: from,
            to: to,
            piece: piece,
            capturedPiece: captured,
            promotion: type,
            san: '$capPrefix${to.algebraic}=$pSymbol',
          ),
        );
      }
    } else {
      moves.add(
        ChessMove(
          from: from,
          to: to,
          piece: piece,
          capturedPiece: captured,
          san: '$capPrefix${to.algebraic}',
        ),
      );
    }
  }

  void _addSlidingMoves(
    List<ChessMove> moves,
    BoardSquare from,
    Piece piece,
    PieceColor enemyColor,
    List<List<int>> directions,
  ) {
    for (final dir in directions) {
      int r = from.rank + dir[0];
      int c = from.file + dir[1];

      while (r >= 0 && r < 8 && c >= 0 && c < 8) {
        final target = BoardSquare(r, c);
        final destPiece = getPiece(target);

        if (destPiece == null) {
          moves.add(
            ChessMove(
              from: from,
              to: target,
              piece: piece,
              san: '${piece.letter}${target.algebraic}',
            ),
          );
        } else {
          if (destPiece.color == enemyColor) {
            moves.add(
              ChessMove(
                from: from,
                to: target,
                piece: piece,
                capturedPiece: destPiece,
                san: '${piece.letter}x${target.algebraic}',
              ),
            );
          }
          break; // Line blocked
        }
        r += dir[0];
        c += dir[1];
      }
    }
  }

  List<List<Piece?>> _cloneGrid() {
    return List.generate(8, (r) => List.generate(8, (c) => grid[r][c]));
  }

  /// Exports current position to FEN
  String toFen() {
    final buffer = StringBuffer();
    for (int r = 0; r < 8; r++) {
      int empty = 0;
      for (int c = 0; c < 8; c++) {
        final piece = grid[r][c];
        if (piece == null) {
          empty++;
        } else {
          if (empty > 0) {
            buffer.write(empty);
            empty = 0;
          }
          final char = piece.letter.isEmpty ? 'p' : piece.letter.toLowerCase();
          buffer.write(
            piece.color == PieceColor.white
                ? char.toUpperCase()
                : char.toLowerCase(),
          );
        }
      }
      if (empty > 0) buffer.write(empty);
      if (r < 7) buffer.write('/');
    }
    buffer.write(currentTurn == PieceColor.white ? ' w ' : ' b ');
    return buffer.toString();
  }

  /// Parses FEN string and loads board position
  void loadFen(String fen) {
    grid = List.generate(8, (_) => List.filled(8, null));
    final parts = fen.split(' ');
    final rows = parts[0].split('/');

    for (int r = 0; r < 8 && r < rows.length; r++) {
      int col = 0;
      for (int i = 0; i < rows[r].length; i++) {
        final char = rows[r][i];
        if (RegExp(r'[1-8]').hasMatch(char)) {
          col += int.parse(char);
        } else {
          final isWhite = char == char.toUpperCase();
          final lower = char.toLowerCase();
          PieceType type;
          switch (lower) {
            case 'p':
              type = PieceType.pawn;
              break;
            case 'n':
              type = PieceType.knight;
              break;
            case 'b':
              type = PieceType.bishop;
              break;
            case 'r':
              type = PieceType.rook;
              break;
            case 'q':
              type = PieceType.queen;
              break;
            case 'k':
              type = PieceType.king;
              break;
            default:
              type = PieceType.pawn;
          }
          if (col < 8) {
            grid[r][col] = Piece(
              type: type,
              color: isWhite ? PieceColor.white : PieceColor.black,
            );
            col++;
          }
        }
      }
    }

    if (parts.length > 1) {
      currentTurn = (parts[1] == 'w') ? PieceColor.white : PieceColor.black;
    }
  }

  /// Applies a move given in UCI notation (e.g. "e2e4", "e7e8q") and records it in [moveHistory].
  bool makeMoveFromUci(String uci, {String? sanOverride}) {
    final trimmed = uci.trim().toLowerCase();
    if (trimmed.length < 4) return false;

    final fromFile = trimmed.codeUnitAt(0) - 'a'.codeUnitAt(0);
    final fromRankNum = int.tryParse(trimmed[1]);
    final toFile = trimmed.codeUnitAt(2) - 'a'.codeUnitAt(0);
    final toRankNum = int.tryParse(trimmed[3]);
    if (fromRankNum == null || toRankNum == null) return false;

    final from = BoardSquare(8 - fromRankNum, fromFile);
    final to = BoardSquare(8 - toRankNum, toFile);
    if (!from.isValid || !to.isValid) return false;

    PieceType? promotion;
    if (trimmed.length >= 5) {
      switch (trimmed[4]) {
        case 'q':
          promotion = PieceType.queen;
          break;
        case 'r':
          promotion = PieceType.rook;
          break;
        case 'b':
          promotion = PieceType.bishop;
          break;
        case 'n':
          promotion = PieceType.knight;
          break;
      }
    }

    final legalMoves = getLegalMoves(from);
    final matches = legalMoves
        .where(
          (m) => m.to == to && (promotion == null || m.promotion == promotion),
        )
        .toList();
    if (matches.isEmpty) return false;

    final match = matches.first;
    final moveToApply = (sanOverride != null && sanOverride.isNotEmpty)
        ? ChessMove(
            from: match.from,
            to: match.to,
            piece: match.piece,
            capturedPiece: match.capturedPiece,
            promotion: match.promotion,
            isEnPassant: match.isEnPassant,
            isCastling: match.isCastling,
            san: sanOverride,
          )
        : match;

    return makeMove(moveToApply);
  }

  /// Returns a new ChessBoard instance reconstructed at a specific move index in history
  ChessBoard getBoardAtMoveIndex(int moveIndex) {
    final copy = ChessBoard();
    if (moveIndex < 0 || moveIndex >= moveHistory.length) {
      return copy;
    }
    for (int i = 0; i <= moveIndex; i++) {
      copy.makeMove(moveHistory[i]);
    }
    return copy;
  }
}
