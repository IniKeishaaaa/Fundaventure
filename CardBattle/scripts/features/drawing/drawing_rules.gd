class_name DrawingRules
extends RefCounted
## Pure gameplay rules for drawing accuracy. Kept outside BookUI so battle logic
## never depends on a presentation script for scoring or effect multipliers.

const TIERS := [
    {"min": 0.90, "label": "Perfect!", "mult": 1.0},
    {"min": 0.80, "label": "Keep it up!", "mult": 0.9},
    {"min": 0.60, "label": "Good!", "mult": 0.8},
    {"min": 0.35, "label": "Nice!", "mult": 0.7},
    {"min": 0.00, "label": "Yah...", "mult": 0.6},
]
const BUFF_MISS_BELOW := 0.35

static func tier_for(score: float) -> Dictionary:
    var normalized := clampf(score, 0.0, 1.0)
    for tier in TIERS:
        if normalized >= float(tier["min"]):
            return tier
    return TIERS[TIERS.size() - 1]

static func effect_multiplier(score: float) -> float:
    return float(tier_for(score)["mult"])

static func buff_misses(score: float) -> bool:
    return score < BUFF_MISS_BELOW
