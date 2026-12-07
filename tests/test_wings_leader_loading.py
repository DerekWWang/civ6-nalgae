"""Regression checks for Firaxis' clipped loading panel and its Begin Game control."""
from pathlib import Path
import re
import sqlite3
import struct
import unittest
import xml.etree.ElementTree as ET


MOD = Path(__file__).resolve().parents[1] / "WingsOfTheCity"
WINGS = set("GHKLNRSTUW")


def loading_rows():
    db = sqlite3.connect(":memory:")
    try:
        db.execute("""CREATE TABLE LoadingInfo (
            LeaderType TEXT PRIMARY KEY, ForegroundImage TEXT, BackgroundImage TEXT,
            PlayDawnOfManAudio INTEGER, LeaderText TEXT, EraText TEXT)""")
        # Use the shipped registration statements, including updates after the initial rows.
        statement = ""
        for line in (MOD / "Data/Civilizations.sql").read_text(encoding="utf-8-sig").splitlines():
            if not line.strip() or line.lstrip().startswith("--"):
                continue
            statement += line + "\n"
            if sqlite3.complete_statement(statement):
                if re.match(r"\s*(INSERT(?: OR \w+)? INTO|UPDATE)\s+LoadingInfo\b", statement, re.I):
                    db.execute(statement)
                statement = ""
        return db.execute("SELECT LeaderType, BackgroundImage, ForegroundImage FROM LoadingInfo").fetchall()
    finally:
        db.close()


def dimensions(filename):
    with (MOD / "Art" / filename).open("rb") as stream:
        header = stream.read(128)
    if header[:4] != b"DDS ":
        raise ValueError(f"Expected a DDS texture in {filename}")
    height, width = struct.unpack_from("<II", header, 12)
    return width, height


class LeaderLoadingTests(unittest.TestCase):
    def test_loading_art_reaches_both_sides_of_the_reported_display(self):
        rows = loading_rows()
        self.assertEqual({r[0] for r in rows}, {"LEADER_WINGS_" + letter for letter in WINGS})
        for leader, background, foreground in rows:
            with self.subTest(leader=leader):
                width, height = dimensions(background)
                self.assertGreaterEqual(width, 1920)
                self.assertGreaterEqual(height, 1080)
                self.assertNotEqual(background, foreground)
                portrait_w, portrait_h = dimensions(foreground)
                self.assertGreaterEqual(portrait_w, 328)
                self.assertGreaterEqual(portrait_h, 670)

    def test_begin_game_and_continue_game_fit_the_clipped_background(self):
        # LoadScreen.xml centers the banner at (-220, 0). Its 300x130 button
        # container sits 110px above the banner's bottom. BackgroundImage
        # clips its children and Auto gives it the texture's native dimensions.
        for leader, background, _ in loading_rows():
            width, height = dimensions(background)
            for display_w, display_h in [(1280, 720), (1920, 1080), (2560, 1440)]:
                with self.subTest(leader=leader, resolution=(display_w, display_h)):
                    banner_h = 920 if display_h < 768 else 987
                    bottom = banner_h / 2 - 110
                    self.assertLessEqual(bottom, min(height, display_h) / 2)
                    self.assertGreaterEqual(bottom - 130, -min(height, display_h) / 2)
                    self.assertGreaterEqual(-220 - 150, -min(width, display_w) / 2)

    def test_loading_textures_exist_in_both_asset_contexts(self):
        manifest = ET.parse(MOD / "WingsOfTheCity.modinfo")
        needed = {"Art/" + filename for _, bg, fg in loading_rows() for filename in (bg, fg)}
        for context in ("FrontEndActions", "InGameActions"):
            assets = {f.text for f in manifest.findall(context + "/ImportFiles/File")}
            self.assertFalse(needed - assets, (context, needed - assets))

    def test_alfonso_and_kromer_have_transparent_coat_margins(self):
        # Firaxis draws these textures over the City background. An opaque
        # pixel on the texture's side cuts a visible straight line into the coat.
        for leader, _, foreground in loading_rows():
            if leader not in {"LEADER_WINGS_K", "LEADER_WINGS_N"}:
                continue
            with self.subTest(leader=leader):
                data = (MOD / "Art" / foreground).read_bytes()
                height, width = struct.unpack_from("<II", data, 12)
                alpha_mask, = struct.unpack_from("<I", data, 104)
                self.assertEqual(alpha_mask, 0xff000000)
                for x in (0, width - 1):
                    alpha = data[128 + 4*x + 3::4*width]
                    self.assertEqual(alpha, bytes(height))

    def test_leader_art_uses_the_working_single_level_rgba_format(self):
        assets = {MOD / "Art" / filename for _, bg, fg in loading_rows() for filename in (bg, fg)}
        for pattern in ("WingsDiplomacy*.dds", "WingsPORTRAITS*.dds", "WingsEMBLEMS*.dds"):
            assets.update((MOD / "Art").glob(pattern))
        for asset in assets:
            with self.subTest(asset=asset.name), asset.open("rb") as stream:
                header = stream.read(128)
                h, w = struct.unpack_from("<II", header, 12)
                flags, fourcc, bits = struct.unpack_from("<III", header, 80)
                self.assertEqual((flags & 0x41, fourcc, bits), (0x41, 0, 32))
                self.assertEqual(asset.stat().st_size, 128 + w*h*4)


if __name__ == "__main__":
    unittest.main()
