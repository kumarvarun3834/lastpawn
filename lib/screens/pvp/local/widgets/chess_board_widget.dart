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
    required this.onSquareTapped,
  });

  @override
  Widget build(BuildContext context) {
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
            } else if (isSelected) {
              squareColor = AppColors.squareSelected;
            } else if (isKingInCheck) {
              squareColor = AppColors.checkGlow;
            }

            return DragTarget<BoardSquare>(
              onWillAcceptWithDetails: (details) {
                final fromSquare = details.data;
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
                    color: squareColor,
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
                          Center(
                            child: piece.color == board.currentTurn
                                ? Draggable<BoardSquare>(
                                    data: square,
                                    feedback: Material(
                                      color: Colors.transparent,
                                      child: Text(
                                        piece.symbol,
                                        style: TextStyle(
                                          fontSize: 48,
                                          color: piece.color == PieceColor.white
                                              ? AppColors.ivory
                                              : Colors.black,
                                          shadows: const [
                                            Shadow(
                                              blurRadius: 6.0,
                                              color: Colors.black54,
                                              offset: Offset(2, 3),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    childWhenDragging: Opacity(
                                      opacity: 0.3,
                                      child: Text(
                                        piece.symbol,
                                        style: TextStyle(
                                          fontSize: 36,
                                          height: 1.0,
                                          color: piece.color == PieceColor.white
                                              ? AppColors.ivory
                                              : Colors.black,
                                        ),
                                      ),
                                    ),
                                    child: Text(
                                      piece.symbol,
                                      style: TextStyle(
                                        fontSize: 36,
                                        height: 1.0,
                                        color: piece.color == PieceColor.white
                                            ? AppColors.ivory
                                            : Colors.black,
                                        shadows: const [
                                          Shadow(
                                            blurRadius: 3.0,
                                            color: Colors.black45,
                                            offset: Offset(1, 2),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                : Text(
                                    piece.symbol,
                                    style: TextStyle(
                                      fontSize: 36,
                                      height: 1.0,
                                      color: piece.color == PieceColor.white
                                          ? AppColors.ivory
                                          : Colors.black,
                                      shadows: const [
                                        Shadow(
                                          blurRadius: 3.0,
                                          color: Colors.black45,
                                          offset: Offset(1, 2),
                                        ),
                                      ],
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
