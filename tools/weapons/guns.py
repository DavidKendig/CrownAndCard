# SPDX-License-Identifier: AGPL-3.0-or-later
"""The numbers that render.py, sprites.py and the game share for each weapon. Runs inside and outside Blender."""
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ART, HD = ROOT / "art-source" / "weapons", ROOT / "bin" / "weapons"
LARGE = 3  # HD pixels per game pixel
WIDTH, HEIGHT = 640, 360  # the game's view at 16:9
# Game pixels added on the left, right, top and bottom of that view. The bottom shows when recoil lifts the weapon.
# A reload covers a 21:9 screen, so no sleeve ends in mid-air.
RELOAD = (110, 110, 0, 48)


@dataclass(frozen=True)
class Gun:
    name: str
    folder: Path  # the model, its mock-ups and the reload stills
    frames: int  # in the reload
    view: tuple = (-160, 100, 0, 48)  # the held frames' crop, in the same order as RELOAD
    held: str = ""  # sheet names, when they aren't the weapon's own
    reload: str = ""
    columns: int = 3  # of the held sheet
    empty: bool = True  # a held frame for an empty weapon follows the shot
    scoped: bool = False  # aims through a drawn optic; the others show the weapon itself behind its sights
    profile: int = 244  # width of the rack menu's picture

    @property
    def shots(self):
        return ("ready", "fire0", "fire1", "fire2", "fire3") + (("empty",) if self.empty else ())

    @property
    def center(self):
        """The crosshair's column in a held frame."""
        return WIDTH // 2 + self.view[0]


GUNS = {g.name: g for g in (
    Gun("m16a4", ART, 32, held="m16a4_v2", reload="m16a4_reload_v2", columns=5, empty=False, scoped=True),
    Gun("m60", ART / "m60", 40),
    Gun("m9", ART / "m9", 28, profile=128),
    Gun("p90", ART / "p90", 32, profile=190),
)}
