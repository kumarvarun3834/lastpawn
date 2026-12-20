import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/engine/chess_board.dart';
import '../../../../core/engine/models/board_square.dart';
import '../../../../core/engine/models/chess_move.dart';
import '../../../../core/engine/models/piece.dart';
import '../../../../core/theme/app_colors.dart';

class ChessBoardWidget extends StatelessWidget {
  final ChessBoard board;
  final BoardSquare? selectedSquare;
  final List<ChessMove> legalMovesForSelected;
  final bool isFlipped;
  final bool inCheck;
  final BoardSquare? wrongFromSquare;
  final BoardSquare? wrongToSquare;
  final BoardSquare? premoveFromSquare;
  final BoardSquare? premoveToSquare;
  final PieceColor? draggableColor;
  final PieceColor? playerColor;
  final bool allowPremove;
  final bool showLastMoves;
  final Function(BoardSquare) onSquareTapped;

  const ChessBoardWidget({
    super.key,
    required this.board,
    required this.selectedSquare,
    required this.legalMovesForSelected,
    required this.isFlipped,
    required this.inCheck,
    this.wrongFromSquare,
    this.wrongToSquare,
    this.premoveFromSquare,
    this.premoveToSquare,
    this.draggableColor,
    this.playerColor,
    this.allowPremove = false,
    this.showLastMoves = true,
    required this.onSquareTapped,
  });

  static const Color _opponentMoveTint = Color(0xFF38BDF8);
  static const Color _premoveTint = Color(0xFFFB7185);

  @override
  Widget build(BuildContext context) {
    final history = board.moveHistory;
    final ChessMove? lastMove = showLastMoves && history.isNotEmpty
        ? history.last
        : null;
    final ChessMove? prevMove = showLastMoves && history.length >= 2
        ? history[history.length - 2]
        : null;

    final bool lastMoveIsWhite =
        history.isNotEmpty && (history.length - 1).isEven;
    final Color lastMoveBaseColor = playerColor == null
        ? AppColors.gold
        : (((playerColor == PieceColor.white) == lastMoveIsWhite)
              ? AppColors.gold
              : _opponentMoveTint);
    final Color prevMoveBaseColor = playerColor == null
        ? _opponentMoveTint
        : (((playerColor == PieceColor.white) == lastMoveIsWhite)
              ? _opponentMoveTint
              : AppColors.gold);

    final PieceColor activeDragColor = draggableColor ?? board.currentTurn;

    return AspectRatio(
      aspectRatio: 1.0,
      child: Container(
        decoration: const BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: Colors.black54,
              blurRadius: 12,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 64,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 8,
          ),
          itemBuilder: (context, index) {
            final gridRank = index ~/ 8;
            final gridFile = index % 8;

            final rank = isFlipped ? 7 - gridRank : gridRank;
            final file = isFlipped ? 7 - gridFile : gridFile;
            final square = BoardSquare(rank, file);

            final isLightSquare = (rank + file) % 2 == 0;
            final isSelected = selectedSquare == square;
            final isLegalTarget = legalMovesForSelected.any(
              (m) => m.to == square,
            );
            final piece = board.getPiece(square);

            final isKingInCheck =
                inCheck &&
                piece != null &&
                piece.type == PieceType.king &&
                piece.color == board.currentTurn;

            final isWrongFrom = wrongFromSquare == square;
            final isWrongTo = wrongToSquare == square;
            final isPremoveFrom = premoveFromSquare == square;
            final isPremoveTo = premoveToSquare == square;
            final isLastFrom = lastMove?.from == square;
            final isLastTo = lastMove?.to == square;
            final isPrevFrom = prevMove?.from == square;
            final isPrevTo = prevMove?.to == square;

            Color squareColor = isLightSquare
                ? AppColors.squareLight
                : AppColors.squareDark;

            if (isWrongTo) {
              squareColor = Color.alphaBlend(
                AppColors.error.withAlpha(145),
                squareColor,
              );
            } else if (isWrongFrom) {
              squareColor = Color.alphaBlend(
                AppColors.error.withAlpha(85),
                squareColor,
              );
            } else if (isPremoveTo) {
              squareColor = Color.alphaBlend(
                _premoveTint.withAlpha(135),
                squareColor,
              );
            } else if (isPremoveFrom) {
              squareColor = Color.alphaBlend(
                _premoveTint.withAlpha(85),
                squareColor,
              );
            } else if (isSelected) {
              squareColor = AppColors.squareSelected;
            } else if (isKingInCheck) {
              squareColor = AppColors.checkGlow;
            } else if (isLastTo) {
              squareColor = Color.alphaBlend(
                lastMoveBaseColor.withAlpha(108),
                squareColor,
              );
            } else if (isLastFrom) {
              squareColor = Color.alphaBlend(
                lastMoveBaseColor.withAlpha(65),
                squareColor,
              );
            } else if (isPrevTo) {
              squareColor = Color.alphaBlend(
                prevMoveBaseColor.withAlpha(78),
                squareColor,
              );
            } else if (isPrevFrom) {
              squareColor = Color.alphaBlend(
                prevMoveBaseColor.withAlpha(46),
                squareColor,
              );
            }

            final bool canDragThisPiece =
                piece != null &&
                (piece.color == board.currentTurn ||
                    (allowPremove && piece.color == activeDragColor));

            return DragTarget<BoardSquare>(
              onWillAcceptWithDetails: (details) {
                final fromSquare = details.data;
                if (fromSquare == square) return false;
                if (allowPremove && board.currentTurn != activeDragColor) {
                  final dragged = board.getPiece(fromSquare);
                  return dragged != null && dragged.color == activeDragColor;
                }
                final legalMoves = board.getLegalMoves(fromSquare);
                return legalMoves.any((m) => m.to == square);
              },
              onAcceptWithDetails: (details) {
                final fromSquare = details.data;
                onSquareTapped(fromSquare);
                onSquareTapped(square);
              },
              builder: (context, candidateData, rejectedData) {
                return GestureDetector(
                  onTap: () => onSquareTapped(square),
                  child: Container(
                    decoration: BoxDecoration(
                      color: squareColor,
                      border: (isPremoveFrom || isPremoveTo)
                          ? Border.all(
                              color: _premoveTint.withAlpha(220),
                              width: 1.5,
                            )
                          : null,
                    ),
                    child: Stack(
                      children: [
                        if (gridFile == 0)
                          Positioned(
                            top: 2,
                            left: 2,
                            child: Text(
                              '${8 - rank}',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: isLightSquare
                                    ? AppColors.squareDark
                                    : AppColors.squareLight,
                              ),
                            ),
                          ),
                        if (gridRank == 7)
                          Positioned(
                            bottom: 2,
                            right: 2,
                            child: Text(
                              String.fromCharCode('a'.codeUnitAt(0) + file),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: isLightSquare
                                    ? AppColors.squareDark
                                    : AppColors.squareLight,
                              ),
                            ),
                          ),
                        if (piece != null)
                          Positioned.fill(
                            child: Padding(
                              padding: const EdgeInsets.all(3),
                              child: canDragThisPiece
                                  ? Draggable<BoardSquare>(
                                      data: square,
                                      feedback: Material(
                                        color: Colors.transparent,
                                        child: SizedBox(
                                          width: 58,
                                          height: 58,
                                          child: SvgPicture.asset(
                                            piece.assetPath,
                                            fit: BoxFit.contain,
                                          ),
                                        ),
                                      ),
                                      childWhenDragging: Opacity(
                                        opacity: 0.3,
                                        child: SvgPicture.asset(
                                          piece.assetPath,
                                          fit: BoxFit.contain,
                                        ),
                                      ),
                                      child: SvgPicture.asset(
                                        piece.assetPath,
                                        fit: BoxFit.contain,
                                      ),
                                    )
                                  : SvgPicture.asset(
                                      piece.assetPath,
                                      fit: BoxFit.contain,
                                    ),
                            ),
                          ),
                        if (isWrongTo)
                          Positioned(
                            top: 2,
                            right: 2,
                            child: Container(
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                color: AppColors.error,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.ivory,
                                  width: 1.2,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black54,
                                    blurRadius: 3,
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.close_rounded,
                                size: 12,
                                color: AppColors.ivory,
                              ),
                            ),
                          ),
                        if (isPremoveTo)
                          const Positioned(
                            top: 2,
                            right: 2,
                            child: Icon(
                              Icons.bolt_rounded,
                              size: 13,
                              color: Colors.white,
                            ),
                          ),
                        if (isLegalTarget)
                          Center(
                            child: Container(
                              width: piece != null ? 32 : 14,
                              height: piece != null ? 32 : 14,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: piece != null
                                    ? Colors.transparent
                                    : AppColors.squareLegalDot,
                                border: piece != null
                                    ? Border.all(
                                        color: AppColors.gold,
                                        width: 3,
                                      )
                                    : null,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
