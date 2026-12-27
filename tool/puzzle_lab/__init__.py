"""Procedural Puzzle Lab for Puzzlestack.

Build, validate, and export playable playtest artifacts for original procedural
puzzles before committing to Flutter implementation.
"""

from .framework import (
    Choice,
    DeductionModel,
    DeductionOutcome,
    DeductionRule,
    PuzzleKind,
    PuzzleMeta,
    PuzzlePrototype,
    PuzzleRating,
    PuzzleVerdict,
    SolutionCount,
    StateSpaceAnalysis,
    StateSpacePuzzle,
    analyze_state_space,
    count_solutions,
    deduce,
    rate,
    solving_level,
)
from .validator import GateStatus, ValidationReport, validate_prototype

__all__ = [
    "Choice",
    "DeductionModel",
    "DeductionOutcome",
    "DeductionRule",
    "GateStatus",
    "PuzzleKind",
    "PuzzleMeta",
    "PuzzlePrototype",
    "PuzzleRating",
    "PuzzleVerdict",
    "SolutionCount",
    "StateSpaceAnalysis",
    "StateSpacePuzzle",
    "ValidationReport",
    "analyze_state_space",
    "count_solutions",
    "deduce",
    "rate",
    "solving_level",
    "validate_prototype",
]
