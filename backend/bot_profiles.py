"""
LastPawn 28-Character Bot Roster Registry & PaceNaut Personality Data.
Stored in List format with fixed-Elo personality randomization support.
"""

import random

# Reusable Personality Archetypes for fixed Elo randomization
PERSONALITY_TEMPLATES = {
    "aggressive": {
        "type": "aggressive",
        "title": "Attacker",
        "signature": "Fast King-Side Attack",
        "attributes": {
            "aggression": 90, "defensiveness": 35, "tactical_instinct": 80,
            "positional_awareness": 45, "risk_appetite": 85, "sacrifice_tendency": 65,
            "opening_creativity": 75, "endgame_skill": 50, "consistency": 60, "adaptability": 65
        }
    },
    "defensive": {
        "type": "defensive",
        "title": "Guardian",
        "signature": "Solid Pawn Fortress",
        "attributes": {
            "aggression": 35, "defensiveness": 90, "tactical_instinct": 55,
            "positional_awareness": 85, "risk_appetite": 20, "sacrifice_tendency": 10,
            "opening_creativity": 35, "endgame_skill": 75, "consistency": 85, "adaptability": 55
        }
    },
    "tactical": {
        "type": "tactical",
        "title": "Tactician",
        "signature": "Forks & Combinations",
        "attributes": {
            "aggression": 75, "defensiveness": 55, "tactical_instinct": 90,
            "positional_awareness": 55, "risk_appetite": 70, "sacrifice_tendency": 45,
            "opening_creativity": 70, "endgame_skill": 60, "consistency": 70, "adaptability": 70
        }
    },
    "positional": {
        "type": "positional",
        "title": "Strategist",
        "signature": "Positional Coordination",
        "attributes": {
            "aggression": 50, "defensiveness": 75, "tactical_instinct": 65,
            "positional_awareness": 90, "risk_appetite": 35, "sacrifice_tendency": 20,
            "opening_creativity": 45, "endgame_skill": 85, "consistency": 85, "adaptability": 70
        }
    },
    "unpredictable": {
        "type": "unpredictable",
        "title": "Wildcard",
        "signature": "Gambits & Surprises",
        "attributes": {
            "aggression": 80, "defensiveness": 40, "tactical_instinct": 75,
            "positional_awareness": 50, "risk_appetite": 90, "sacrifice_tendency": 75,
            "opening_creativity": 95, "endgame_skill": 55, "consistency": 50, "adaptability": 80
        }
    }
}

# 28-Character Bot Roster stored in LIST format
BOT_PROFILES = [
    # -------------------------------------------------------------------
    # LEAGUE 0: ULTRA-BEGINNER LEAGUE (10–750 Elo)
    # -------------------------------------------------------------------
    {
        "id": "pawnster",
        "name": "Pawnster",
        "elo": 10,
        "league": "ultra_beginner",
        "avatar": "child_care",
        "personality_type": "unpredictable",
        "signature": "Random Move Generator",
        "weakness": "Completely random play",
        "blunder_rate": 0.85,
        "radar": {"attack": 10, "defense": 10, "tactics": 5, "position": 5, "creativity": 90, "endgame": 5},
        "attributes": {
            "aggression": 20, "defensiveness": 10, "tactical_instinct": 5,
            "positional_awareness": 5, "risk_appetite": 90, "sacrifice_tendency": 80,
            "opening_creativity": 95, "endgame_skill": 5, "consistency": 10, "adaptability": 10
        }
    },
    {
        "id": "toddler",
        "name": "Toddler",
        "elo": 100,
        "league": "ultra_beginner",
        "avatar": "face_5",
        "personality_type": "aggressive",
        "signature": "One-Move Capture Vision",
        "weakness": "Scholar's Mate vulnerability",
        "blunder_rate": 0.70,
        "radar": {"attack": 25, "defense": 15, "tactics": 15, "position": 10, "creativity": 60, "endgame": 10},
        "attributes": {
            "aggression": 40, "defensiveness": 15, "tactical_instinct": 15,
            "positional_awareness": 10, "risk_appetite": 70, "sacrifice_tendency": 60,
            "opening_creativity": 80, "endgame_skill": 10, "consistency": 20, "adaptability": 15
        }
    },
    {
        "id": "snoozer",
        "name": "Snoozer",
        "elo": 250,
        "league": "ultra_beginner",
        "avatar": "bedtime",
        "personality_type": "defensive",
        "signature": "Sleepy Back-Rank Defense",
        "weakness": "Exposed back-rank checkmates",
        "blunder_rate": 0.55,
        "radar": {"attack": 20, "defense": 30, "tactics": 20, "position": 20, "creativity": 30, "endgame": 15},
        "attributes": {
            "aggression": 25, "defensiveness": 40, "tactical_instinct": 20,
            "positional_awareness": 20, "risk_appetite": 25, "sacrifice_tendency": 20,
            "opening_creativity": 30, "endgame_skill": 15, "consistency": 30, "adaptability": 20
        }
    },
    {
        "id": "sprout",
        "name": "Sprout",
        "elo": 400,
        "league": "ultra_beginner",
        "avatar": "eco",
        "personality_type": "unpredictable",
        "signature": "Wild Pawn Storm",
        "weakness": "Weak square complexes",
        "blunder_rate": 0.45,
        "radar": {"attack": 50, "defense": 20, "tactics": 30, "position": 25, "creativity": 70, "endgame": 20},
        "attributes": {
            "aggression": 65, "defensiveness": 20, "tactical_instinct": 30,
            "positional_awareness": 25, "risk_appetite": 75, "sacrifice_tendency": 40,
            "opening_creativity": 85, "endgame_skill": 20, "consistency": 35, "adaptability": 30
        }
    },
    {
        "id": "gizmo",
        "name": "Gizmo",
        "elo": 600,
        "league": "ultra_beginner",
        "avatar": "memory",
        "personality_type": "tactical",
        "signature": "Minor Piece Skirmishes",
        "weakness": "Over-committing minor pieces",
        "blunder_rate": 0.35,
        "radar": {"attack": 45, "defense": 35, "tactics": 40, "position": 35, "creativity": 55, "endgame": 30},
        "attributes": {
            "aggression": 50, "defensiveness": 35, "tactical_instinct": 40,
            "positional_awareness": 35, "risk_appetite": 55, "sacrifice_tendency": 35,
            "opening_creativity": 60, "endgame_skill": 30, "consistency": 45, "adaptability": 40
        }
    },
    {
        "id": "mite",
        "name": "Mite",
        "elo": 750,
        "league": "ultra_beginner",
        "avatar": "pest_control",
        "personality_type": "aggressive",
        "signature": "Greedy High-Value Hunts",
        "weakness": "Absolute pins",
        "blunder_rate": 0.28,
        "radar": {"attack": 55, "defense": 30, "tactics": 45, "position": 40, "creativity": 40, "endgame": 35},
        "attributes": {
            "aggression": 60, "defensiveness": 30, "tactical_instinct": 45,
            "positional_awareness": 40, "risk_appetite": 50, "sacrifice_tendency": 25,
            "opening_creativity": 45, "endgame_skill": 35, "consistency": 50, "adaptability": 45
        }
    },

    # -------------------------------------------------------------------
    # LEAGUE 1: BEGINNER LEAGUE (800–1100 Elo)
    # -------------------------------------------------------------------
    {
        "id": "pip",
        "name": "Pip",
        "elo": 800,
        "league": "beginner",
        "avatar": "child_friendly",
        "personality_type": "positional",
        "signature": "Simple Piece Development",
        "weakness": "Hanging pieces",
        "blunder_rate": 0.22,
        "radar": {"attack": 40, "defense": 40, "tactics": 35, "position": 40, "creativity": 40, "endgame": 40},
        "attributes": {
            "aggression": 40, "defensiveness": 40, "tactical_instinct": 35,
            "positional_awareness": 40, "risk_appetite": 35, "sacrifice_tendency": 20,
            "opening_creativity": 40, "endgame_skill": 40, "consistency": 55, "adaptability": 45
        }
    },
    {
        "id": "bouncer",
        "name": "Bouncer",
        "elo": 900,
        "league": "beginner",
        "avatar": "sports_basketball",
        "personality_type": "aggressive",
        "signature": "Knight-Heavy Outposts",
        "weakness": "Poor opening development",
        "blunder_rate": 0.18,
        "radar": {"attack": 60, "defense": 35, "tactics": 50, "position": 40, "creativity": 65, "endgame": 40},
        "attributes": {
            "aggression": 65, "defensiveness": 35, "tactical_instinct": 50,
            "positional_awareness": 40, "risk_appetite": 60, "sacrifice_tendency": 30,
            "opening_creativity": 70, "endgame_skill": 40, "consistency": 50, "adaptability": 50
        }
    },
    {
        "id": "brick",
        "name": "Brick",
        "elo": 1000,
        "league": "beginner",
        "avatar": "foundation",
        "personality_type": "defensive",
        "signature": "Early Piece Exchanges",
        "weakness": "Predictable plans",
        "blunder_rate": 0.14,
        "radar": {"attack": 45, "defense": 55, "tactics": 45, "position": 50, "creativity": 30, "endgame": 45},
        "attributes": {
            "aggression": 45, "defensiveness": 55, "tactical_instinct": 45,
            "positional_awareness": 50, "risk_appetite": 30, "sacrifice_tendency": 15,
            "opening_creativity": 30, "endgame_skill": 45, "consistency": 65, "adaptability": 40
        }
    },
    {
        "id": "wanderer",
        "name": "Wanderer",
        "elo": 1100,
        "league": "beginner",
        "avatar": "explore",
        "personality_type": "tactical",
        "signature": "Long Diagonal Attacks",
        "weakness": "Ignores central control",
        "blunder_rate": 0.10,
        "radar": {"attack": 55, "defense": 45, "tactics": 55, "position": 45, "creativity": 65, "endgame": 50},
        "attributes": {
            "aggression": 55, "defensiveness": 45, "tactical_instinct": 55,
            "positional_awareness": 45, "risk_appetite": 55, "sacrifice_tendency": 25,
            "opening_creativity": 65, "endgame_skill": 50, "consistency": 60, "adaptability": 55
        }
    },

    # -------------------------------------------------------------------
    # LEAGUE 2: COMPETITIVE LEAGUE (1200–1600 Elo)
    # -------------------------------------------------------------------
    {
        "id": "blitz",
        "name": "Blitz",
        "elo": 1200,
        "league": "competitive",
        "avatar": "bolt",
        "personality_type": "aggressive",
        "signature": "Fast Open Attacking",
        "weakness": "Overextension",
        "blunder_rate": 0.07,
        "radar": {"attack": 85, "defense": 30, "tactics": 75, "position": 40, "creativity": 70, "endgame": 45},
        "attributes": {
            "aggression": 90, "defensiveness": 30, "tactical_instinct": 80,
            "positional_awareness": 40, "risk_appetite": 85, "sacrifice_tendency": 65,
            "opening_creativity": 70, "endgame_skill": 45, "consistency": 55, "adaptability": 60
        }
    },
    {
        "id": "guardian",
        "name": "Guardian",
        "elo": 1300,
        "league": "competitive",
        "avatar": "shield",
        "personality_type": "defensive",
        "signature": "Defensive Pawn Structures",
        "weakness": "Passive play",
        "blunder_rate": 0.05,
        "radar": {"attack": 35, "defense": 85, "tactics": 55, "position": 75, "creativity": 35, "endgame": 60},
        "attributes": {
            "aggression": 30, "defensiveness": 90, "tactical_instinct": 55,
            "positional_awareness": 75, "risk_appetite": 20, "sacrifice_tendency": 10,
            "opening_creativity": 35, "endgame_skill": 60, "consistency": 75, "adaptability": 50
        }
    },
    {
        "id": "hex",
        "name": "Hex",
        "elo": 1400,
        "league": "competitive",
        "avatar": "auto_awesome",
        "personality_type": "tactical",
        "signature": "Forks & Discovered Attacks",
        "weakness": "Positional patience",
        "blunder_rate": 0.04,
        "radar": {"attack": 75, "defense": 50, "tactics": 85, "position": 55, "creativity": 75, "endgame": 55},
        "attributes": {
            "aggression": 75, "defensiveness": 50, "tactical_instinct": 85,
            "positional_awareness": 55, "risk_appetite": 70, "sacrifice_tendency": 45,
            "opening_creativity": 75, "endgame_skill": 55, "consistency": 65, "adaptability": 65
        }
    },
    {
        "id": "professor",
        "name": "Professor",
        "elo": 1500,
        "league": "competitive",
        "avatar": "menu_book",
        "personality_type": "positional",
        "signature": "Positional Coordination",
        "weakness": "Speculative attacks",
        "blunder_rate": 0.03,
        "radar": {"attack": 55, "defense": 75, "tactics": 65, "position": 85, "creativity": 45, "endgame": 75},
        "attributes": {
            "aggression": 50, "defensiveness": 75, "tactical_instinct": 65,
            "positional_awareness": 85, "risk_appetite": 35, "sacrifice_tendency": 20,
            "opening_creativity": 45, "endgame_skill": 75, "consistency": 80, "adaptability": 65
        }
    },
    {
        "id": "rogue",
        "name": "Rogue",
        "elo": 1550,
        "league": "competitive",
        "avatar": "psychology",
        "personality_type": "unpredictable",
        "signature": "Gambit Openings",
        "weakness": "Material sacrifices",
        "blunder_rate": 0.03,
        "radar": {"attack": 80, "defense": 45, "tactics": 75, "position": 55, "creativity": 90, "endgame": 60},
        "attributes": {
            "aggression": 85, "defensiveness": 45, "tactical_instinct": 75,
            "positional_awareness": 55, "risk_appetite": 85, "sacrifice_tendency": 75,
            "opening_creativity": 90, "endgame_skill": 60, "consistency": 60, "adaptability": 70
        }
    },
    {
        "id": "vixen",
        "name": "Vixen",
        "elo": 1600,
        "league": "competitive",
        "avatar": "sports_kabaddi",
        "personality_type": "tactical",
        "signature": "Tactical Traps & Counters",
        "weakness": "Predictable defensive transitions",
        "blunder_rate": 0.02,
        "radar": {"attack": 75, "defense": 65, "tactics": 80, "position": 65, "creativity": 75, "endgame": 65},
        "attributes": {
            "aggression": 75, "defensiveness": 65, "tactical_instinct": 80,
            "positional_awareness": 65, "risk_appetite": 65, "sacrifice_tendency": 40,
            "opening_creativity": 75, "endgame_skill": 65, "consistency": 70, "adaptability": 75
        }
    },

    # -------------------------------------------------------------------
    # LEAGUE 3: ELITE LEAGUE (1700–2200 Elo)
    # -------------------------------------------------------------------
    {
        "id": "phantom",
        "name": "Phantom",
        "elo": 1700,
        "league": "elite",
        "avatar": "visibility_off",
        "personality_type": "positional",
        "signature": "Quiet Buildup into Attacks",
        "weakness": "Slow pressure build",
        "blunder_rate": 0.01,
        "radar": {"attack": 75, "defense": 75, "tactics": 75, "position": 80, "creativity": 70, "endgame": 70},
        "attributes": {
            "aggression": 70, "defensiveness": 75, "tactical_instinct": 75,
            "positional_awareness": 80, "risk_appetite": 50, "sacrifice_tendency": 30,
            "opening_creativity": 70, "endgame_skill": 70, "consistency": 80, "adaptability": 75
        }
    },
    {
        "id": "titan",
        "name": "Titan",
        "elo": 1800,
        "league": "elite",
        "avatar": "account_balance",
        "personality_type": "positional",
        "signature": "Central Domination",
        "weakness": "Less adventurous",
        "blunder_rate": 0.005,
        "radar": {"attack": 70, "defense": 85, "tactics": 75, "position": 90, "creativity": 50, "endgame": 80},
        "attributes": {
            "aggression": 65, "defensiveness": 85, "tactical_instinct": 75,
            "positional_awareness": 90, "risk_appetite": 40, "sacrifice_tendency": 20,
            "opening_creativity": 50, "endgame_skill": 80, "consistency": 85, "adaptability": 75
        }
    },
    {
        "id": "overdrive",
        "name": "Overdrive",
        "elo": 1900,
        "league": "elite",
        "avatar": "speed",
        "personality_type": "aggressive",
        "signature": "King-Side Pressure",
        "weakness": "Dynamic risk-taking",
        "blunder_rate": 0.003,
        "radar": {"attack": 95, "defense": 60, "tactics": 90, "position": 70, "creativity": 80, "endgame": 70},
        "attributes": {
            "aggression": 95, "defensiveness": 60, "tactical_instinct": 90,
            "positional_awareness": 70, "risk_appetite": 85, "sacrifice_tendency": 60,
            "opening_creativity": 80, "endgame_skill": 70, "consistency": 75, "adaptability": 80
        }
    },
    {
        "id": "oracle",
        "name": "Oracle",
        "elo": 2000,
        "league": "elite",
        "avatar": "lightbulb",
        "personality_type": "defensive",
        "signature": "Endgame Mastery",
        "weakness": "Limited tactical surprise",
        "blunder_rate": 0.001,
        "radar": {"attack": 65, "defense": 85, "tactics": 80, "position": 90, "creativity": 60, "endgame": 95},
        "attributes": {
            "aggression": 60, "defensiveness": 85, "tactical_instinct": 80,
            "positional_awareness": 90, "risk_appetite": 35, "sacrifice_tendency": 20,
            "opening_creativity": 60, "endgame_skill": 95, "consistency": 90, "adaptability": 85
        }
    },
    {
        "id": "reaper",
        "name": "Reaper",
        "elo": 2100,
        "league": "elite",
        "avatar": "gavel",
        "personality_type": "tactical",
        "signature": "Punishing Inaccuracies",
        "weakness": "Prefers sharp positions",
        "blunder_rate": 0.0,
        "radar": {"attack": 90, "defense": 75, "tactics": 95, "position": 85, "creativity": 75, "endgame": 85},
        "attributes": {
            "aggression": 90, "defensiveness": 75, "tactical_instinct": 95,
            "positional_awareness": 85, "risk_appetite": 75, "sacrifice_tendency": 50,
            "opening_creativity": 75, "endgame_skill": 85, "consistency": 90, "adaptability": 85
        }
    },
    {
        "id": "monarch",
        "name": "Monarch",
        "elo": 2200,
        "league": "elite",
        "avatar": "military_tech",
        "personality_type": "positional",
        "signature": "Balanced Conversion",
        "weakness": "Few unusual openings",
        "blunder_rate": 0.0,
        "radar": {"attack": 85, "defense": 90, "tactics": 90, "position": 95, "creativity": 65, "endgame": 90},
        "attributes": {
            "aggression": 80, "defensiveness": 90, "tactical_instinct": 90,
            "positional_awareness": 95, "risk_appetite": 45, "sacrifice_tendency": 25,
            "opening_creativity": 65, "endgame_skill": 90, "consistency": 95, "adaptability": 90
        }
    },

    # -------------------------------------------------------------------
    # LEAGUE 4: LEGENDARY LEAGUE (2300–2800+ Elo)
    # -------------------------------------------------------------------
    {
        "id": "nemesis",
        "name": "Nemesis",
        "elo": 2300,
        "league": "legendary",
        "avatar": "dangerous",
        "personality_type": "tactical",
        "signature": "Exploiting Repeated Weaknesses",
        "weakness": "Deep positional locks",
        "blunder_rate": 0.0,
        "radar": {"attack": 92, "defense": 88, "tactics": 94, "position": 90, "creativity": 80, "endgame": 90},
        "attributes": {
            "aggression": 90, "defensiveness": 88, "tactical_instinct": 94,
            "positional_awareness": 90, "risk_appetite": 65, "sacrifice_tendency": 40,
            "opening_creativity": 80, "endgame_skill": 90, "consistency": 95, "adaptability": 95
        }
    },
    {
        "id": "frost",
        "name": "Frost",
        "elo": 2400,
        "league": "legendary",
        "avatar": "ac_unit",
        "personality_type": "defensive",
        "signature": "Defensive Precision & Simplification",
        "weakness": "Extremely stubborn defense",
        "blunder_rate": 0.0,
        "radar": {"attack": 75, "defense": 98, "tactics": 90, "position": 95, "creativity": 60, "endgame": 95},
        "attributes": {
            "aggression": 65, "defensiveness": 98, "tactical_instinct": 90,
            "positional_awareness": 95, "risk_appetite": 25, "sacrifice_tendency": 10,
            "opening_creativity": 60, "endgame_skill": 95, "consistency": 98, "adaptability": 90
        }
    },
    {
        "id": "singularity",
        "name": "Singularity",
        "elo": 2500,
        "league": "legendary",
        "avatar": "all_inclusive",
        "personality_type": "unpredictable",
        "signature": "Unusual Tactical Resources",
        "weakness": "None",
        "blunder_rate": 0.0,
        "radar": {"attack": 95, "defense": 92, "tactics": 98, "position": 94, "creativity": 95, "endgame": 92},
        "attributes": {
            "aggression": 92, "defensiveness": 92, "tactical_instinct": 98,
            "positional_awareness": 94, "risk_appetite": 85, "sacrifice_tendency": 70,
            "opening_creativity": 95, "endgame_skill": 92, "consistency": 95, "adaptability": 95
        }
    },
    {
        "id": "overlord",
        "name": "Overlord",
        "elo": 2600,
        "league": "legendary",
        "avatar": "workspace_premium",
        "personality_type": "positional",
        "signature": "Relentless Positional Pressure",
        "weakness": "None",
        "blunder_rate": 0.0,
        "radar": {"attack": 96, "defense": 96, "tactics": 96, "position": 98, "creativity": 85, "endgame": 96},
        "attributes": {
            "aggression": 94, "defensiveness": 96, "tactical_instinct": 96,
            "positional_awareness": 98, "risk_appetite": 70, "sacrifice_tendency": 50,
            "opening_creativity": 85, "endgame_skill": 96, "consistency": 98, "adaptability": 95
        }
    },
    {
        "id": "axiom",
        "name": "Axiom",
        "elo": 2700,
        "league": "legendary",
        "avatar": "precision_manufacturing",
        "personality_type": "positional",
        "signature": "Engine Precision & Calculation",
        "weakness": "None",
        "blunder_rate": 0.0,
        "radar": {"attack": 98, "defense": 98, "tactics": 99, "position": 98, "creativity": 85, "endgame": 98},
        "attributes": {
            "aggression": 95, "defensiveness": 98, "tactical_instinct": 99,
            "positional_awareness": 98, "risk_appetite": 60, "sacrifice_tendency": 40,
            "opening_creativity": 85, "endgame_skill": 98, "consistency": 99, "adaptability": 98
        }
    },
    {
        "id": "the_last_pawn",
        "name": "The Last Pawn",
        "elo": 2850,
        "league": "legendary",
        "avatar": "shield",
        "personality_type": "unpredictable",
        "signature": "Ultimate Stockfish Challenge",
        "weakness": "None",
        "blunder_rate": 0.0,
        "radar": {"attack": 100, "defense": 100, "tactics": 100, "position": 100, "creativity": 100, "endgame": 100},
        "attributes": {
            "aggression": 100, "defensiveness": 100, "tactical_instinct": 100,
            "positional_awareness": 100, "risk_appetite": 100, "sacrifice_tendency": 80,
            "opening_creativity": 100, "endgame_skill": 100, "consistency": 100, "adaptability": 100
        }
    }
]


# Maps generic difficulty strings to target Elo custom archetypes when no specific botId is given
DIFFICULTY_TO_ELO = {
    "beginner": 400,
    "easy": 800,
    "medium": 1400,
    "hard": 2000,
    "expert": 2400,
    "grandmaster": 2850,
}


def get_bot_profile(bot_id: str) -> dict:
    """Retrieves a bot profile dictionary by ID or generic difficulty from BOT_PROFILES."""
    bot_id_clean = (bot_id or "hex").strip().lower()
    for bot in BOT_PROFILES:
        if bot["id"] == bot_id_clean:
            return bot

    if bot_id_clean in DIFFICULTY_TO_ELO:
        target_elo = DIFFICULTY_TO_ELO[bot_id_clean]
        if target_elo >= 2850:
            return BOT_PROFILES[-1]  # The Last Pawn (2850 Elo)
        closest = min(BOT_PROFILES, key=lambda b: abs(b["elo"] - target_elo))
        return closest

    return BOT_PROFILES[12]  # Fallback to Hex (1400 Elo)


def get_random_personality_at_elo(target_elo: int, personality_type: str = None) -> dict:
    """
    Generates a dynamic bot profile with a randomized or specified personality archetype
    at a fixed Elo rating.
    """
    available_types = list(PERSONALITY_TEMPLATES.keys())
    p_type = (
        personality_type.lower()
        if (personality_type and personality_type.lower() in available_types)
        else random.choice(available_types)
    )
    template = PERSONALITY_TEMPLATES[p_type]

    return {
        "id": f"custom_{p_type}_{target_elo}",
        "name": f"{template['title']} ({target_elo})",
        "elo": target_elo,
        "league": "custom",
        "avatar": "psychology",
        "personality_type": p_type,
        "signature": template["signature"],
        "weakness": "Fixed Elo challenge",
        "blunder_rate": 0.0 if target_elo >= 1800 else (0.25 if target_elo < 1000 else 0.05),
        "radar": {
            "attack": template["attributes"]["aggression"],
            "defense": template["attributes"]["defensiveness"],
            "tactics": template["attributes"]["tactical_instinct"],
            "position": template["attributes"]["positional_awareness"],
            "creativity": template["attributes"]["opening_creativity"],
            "endgame": template["attributes"]["endgame_skill"],
        },
        "attributes": template["attributes"],
    }
