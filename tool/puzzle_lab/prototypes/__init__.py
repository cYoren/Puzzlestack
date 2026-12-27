"""Registered original procedural puzzle prototypes.

Every prototype here must pass the Novelty Gate against Puzzlestack's full
catalog and external classic canons. Derivative concepts (such as Witness-style
edge-partition puzzles) belong in `docs/SOURCES.md` ports, not original prototypes.
"""

from ..framework import PuzzlePrototype
from .counterstep import CounterstepPrototype
from .sunfall import SunfallPrototype

REGISTRY: dict[str, PuzzlePrototype] = {
    "sunfall": SunfallPrototype(),
    "counterstep": CounterstepPrototype(),
}

__all__ = [
    "REGISTRY",
    "CounterstepPrototype",
    "SunfallPrototype",
]
