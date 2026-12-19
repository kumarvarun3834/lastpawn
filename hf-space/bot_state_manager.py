"""
LastPawn Bot State Manager.
Calculates dynamic bot match state (Focused, Hunting, Under Pressure, Dominating, Desperate, Calculating, Recovering)
based on board position evaluation, king safety, and material balance.
"""

import chess


def get_material_eval(board: chess.Board, bot_color: chess.Color) -> int:
    """Calculates centipawn material advantage from bot's perspective."""
    piece_values = {
        chess.PAWN: 100,
        chess.KNIGHT: 300,
        chess.BISHOP: 325,
        chess.ROOK: 500,
        chess.QUEEN: 900,
    }
    score = 0
    for square in chess.SQUARES:
        piece = board.piece_at(square)
        if piece and piece.piece_type != chess.KING:
            val = piece_values.get(piece.piece_type, 0)
            if piece.color == bot_color:
                score += val
            else:
                score -= val
    return score


def calculate_bot_state(board: chess.Board, bot_profile: dict) -> str:
    """
    Determines dynamic bot match state based on board conditions and personality traits.
    States: Focused, Hunting, Under Pressure, Dominating, Desperate, Calculating, Recovering
    """
    bot_color = board.turn
    opponent_color = not bot_color

    is_bot_in_check = board.is_check()
    material_diff = get_material_eval(board, bot_color)
    aggression = bot_profile.get("attributes", {}).get("aggression", 50)

    # 1. Immediate danger / check
    if is_bot_in_check:
        return "Under Pressure"

    # 2. Opponent King exposed or high aggression + material advantage
    opponent_king_sq = board.king(opponent_color)
    if opponent_king_sq is not None:
        attackers = board.attackers(bot_color, opponent_king_sq)
        if len(attackers) >= 2 or (aggression >= 75 and material_diff >= 200):
            return "Hunting"

    # 3. Winning significantly
    if material_diff >= 400:
        return "Dominating"

    # 4. Losing significantly
    if material_diff <= -400:
        if aggression >= 65:
            return "Desperate"
        return "Recovering"

    # 5. Deep calculation or tactical complexity
    if board.is_fivefold_repetition() or len(list(board.legal_moves)) >= 35:
        return "Calculating"

    return "Focused"
