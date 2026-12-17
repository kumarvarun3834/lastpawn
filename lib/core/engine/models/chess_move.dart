import 'board_square.dart';
import 'piece.dart';

class ChessMove {
  final BoardSquare from;
  final BoardSquare to;
  final Piece piece;
  final Piece? capturedPiece;
  final PieceType? promotion;
  final bool isEnPassant;
  final bool isCastling;
  final String san;

  const ChessMove({
    required this.from,
    required this.to,
    required this.piece,
    this.capturedPiece,
    this.promotion,
    this.isEnPassant = false,
    this.isCastling = false,
    required this.san,
  });

  String toUci() {
    String promoChar = '';
    if (promotion != null) {
      switch (promotion!) {
        case PieceType.queen:
          promoChar = 'q';
          break;
        case PieceType.rook:
          promoChar = 'r';
          break;
        case PieceType.bishop:
          promoChar = 'b';
          break;
        case PieceType.knight:
          promoChar = 'n';
          break;
        default:
          promoChar = 'q';
      }
    }
    return '${from.algebraic}${to.algebraic}$promoChar';
  }
}
