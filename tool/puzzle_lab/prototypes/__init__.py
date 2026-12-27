"""Registered procedural puzzle prototypes."""

from ..framework import PuzzlePrototype
from .counterstep import CounterstepPrototype
from .seam import SeamPrototype
from .sunfall import SunfallPrototype

REGISTRY: dict[str, PuzzlePrototype] = {
    "sunfall": SunfallPrototype(),
    "counterstep": CounterstepPrototype(),
    "seam": SeamPrototype(),
}

__all__ = [
    "REGISTRY",
    "CounterstepPrototype",
    "SeamPrototype",
    "SunfallPrototype",
]
