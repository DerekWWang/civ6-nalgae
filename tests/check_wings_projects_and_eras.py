"""Run with Python, lupa.lua53 and the path to a clean Gathering Storm gameplay database."""
from pathlib import Path
import sqlite3
import sys
import xml.etree.ElementTree as ET
import zlib

from lupa.lua53 import LuaRuntime


ROOT = Path(__file__).resolve().parents[1]
MOD = ROOT / "WingsOfTheCity"
owners = {
    "LORD_OF_FLIES": "G", "MOTH_PRINCESS": "G", "REFINE_SUFFERING": "K",
    "CLONE_MATERIAL": "R", "TT2": "T", "TT4": "T", "STATION": "W", "PROCESS_SEALIFE": "U",
}
db = sqlite3.connect(":memory:")
with sqlite3.connect(Path(sys.argv[1]).resolve().as_uri() + "?mode=ro", uri=True) as source:
    source.backup(db)
db.create_function("Make_Hash", 1, lambda s: zlib.crc32(str(s).encode()))
db.execute("PRAGMA foreign_keys=ON")
manifest = ET.parse(MOD / "WingsOfTheCity.modinfo")
actions = manifest.findall("InGameActions/UpdateDatabase")
for action in sorted(actions, key=lambda row: int(row.findtext("Properties/LoadOrder", "0"))):
    for file in action.findall("File"):
        db.executescript((MOD / file.text).read_text(encoding="utf-8-sig"))
assert not list(db.execute("pragma foreign_key_check"))
projects = {"PROJECT_WINGS_" + suffix: wing for suffix, wing in owners.items()}
assert set(projects) == {p for p, in db.execute("select ProjectType from Projects where ProjectType glob 'PROJECT_WINGS_*'")}
grants = list(db.execute("""
    select a.Value, ct.CivilizationType from ModifierArguments a join Modifiers m using (ModifierId)
    join DynamicModifiers d on m.ModifierType=d.ModifierType join TraitModifiers t using (ModifierId)
    join CivilizationTraits ct using (TraitType) where a.Name='ProjectType'
    and d.EffectType='EFFECT_ADD_PLAYER_PROJECT_AVAILABILITY' and d.CollectionType='COLLECTION_OWNER'
    and a.Value glob 'PROJECT_WINGS_*'"""))
assert len(grants) == len(projects)
for project, wing in projects.items():
    for table in ("Projects", "Projects_XP1", "Projects_XP2"):
        assert db.execute(f"select UnlocksFromEffect from {table} where ProjectType=?", (project,)).fetchone() == (1,)
    for civ in [*("CIVILIZATION_WINGS_" + c for c in "GHKLNRSTUW"), "CIVILIZATION_ROME"]:
        assert ((project, civ) in grants) == (civ == "CIVILIZATION_WINGS_" + wing)
assert db.execute("select RequiredBuilding from Projects_XP2 where ProjectType='PROJECT_WINGS_CLONE_MATERIAL'").fetchone() == ("BUILDING_WINGS_HATCHERY",)
assert db.execute("select r.Inverse,a.Name,a.Value from Requirements r join RequirementArguments a using (RequirementId) where RequirementId='WINGS_GH_OTHER_CIV'").fetchone() == (1, "TraitType", "TRAIT_WINGS_G")

lua = LuaRuntime()
def rows(query):
    cursor = db.execute(query)
    names = [col[0] for col in cursor.description]
    return lua.table_from([lua.table_from(dict(zip(names, row))) for row in cursor])

lua.globals().rules = rows("select * from WingsProjectOwners")
lua.globals().unitRows = rows("select UnitType, Combat from Units where UnitType glob 'UNIT_WINGS_*' or UnitType='UNIT_WARRIOR'")
lua.globals().tagRows = rows("select * from TypeTags where Tag='CLASS_WINGS_ERA_EQUIPMENT'")
lua.execute("""
function each(t)
    local i=0
    return function() i=i+1; return t[i] end
end
GameInfo={WingsProjectOwners=function() return each(rules) end}
CanEverUnlock=function(traits,item) return not item.Blocked end
""")
lua.execute((MOD / "UI/TechAndCivicUnlockables_Wings.lua").read_text())
for project, wing in projects.items():
    for civ in "GHKLNRSTUWX":
        traits = lua.table_from({"TRAIT_WINGS_" + civ: True})
        assert lua.globals().CanEverUnlock(traits, lua.table_from({"ProjectType": project})) == (wing == civ)
for project in ("PROJECT_MANHATTAN_PROJECT", "PROJECT_OPERATION_IVY"):
    for civ in "GHKLNRSTUWX":
        assert lua.globals().CanEverUnlock(lua.table_from({"TRAIT_WINGS_" + civ: True}), lua.table_from({"ProjectType": project})) == (civ != "G")
assert not lua.globals().CanEverUnlock(None, lua.table_from({"Blocked": True}))
assert lua.globals().CanEverUnlock(None, lua.table_from({"ProjectType": "PROJECT_WINGS_TT4"}))

bonuses = dict(db.execute("""
    select ua.UnitAbilityType, cast(a.Value as integer) from UnitAbilityModifiers ua
    join Modifiers m using (ModifierId) join DynamicModifiers d on m.ModifierType=d.ModifierType
    join ModifierArguments a using (ModifierId) where a.Name='Amount' and ua.UnitAbilityType glob 'ABILITY_WINGS_ERA_*'
    and d.EffectType='EFFECT_ADJUST_UNIT_COMBAT_STRENGTH' and d.CollectionType='COLLECTION_OWNER'"""))
assert len(bonuses) == 8
assert db.execute("select count(*) from UnitAbilities where UnitAbilityType glob 'ABILITY_WINGS_ERA_*' and Inactive=1 and Permanent=0").fetchone() == (8,)
assert db.execute("select count(*) from Units where UnitType glob 'UNIT_WINGS_*' and CostProgressionModel='COST_PROGRESSION_GAME_PROGRESS' and CostProgressionParam1=400").fetchone() == (9,)
assert not list(db.execute("select ModifierId from UnitAbilityModifiers where UnitAbilityType glob 'ABILITY_WINGS_GH_ERA_*'"))
assert db.execute("select Value from ModifierArguments join UnitAbilityModifiers using (ModifierId) where UnitAbilityType='ABILITY_WINGS_WARTIME' and Name='Amount'").fetchone() == ("7",)
lua.globals().bonuses = lua.table_from(bonuses)
lua.globals().equipmentSource = (MOD / "Scripts/WingsEraEquipment.lua").read_text()
lua.execute((ROOT / "tests/wings_era_lifecycle.lua").read_text())
lua.globals().ghSource = (MOD / "Scripts/GH.lua").read_text()
lua.globals().rwSource = (MOD / "Scripts/RW.lua").read_text()
lua.globals().knSource = (MOD / "Scripts/KN.lua").read_text()
lua.execute((ROOT / "tests/wings_project_completion.lua").read_text())
print("Passed native grants and tech unlocks for eight projects across ten Wings and Rome.")

# Validate city rules against identifiers actually installed by the manifest.
nest = LuaRuntime()
info = nest.table()
for table, column in (("Buildings", "BuildingType"), ("Districts", "DistrictType"), ("Units", "UnitType"),
                      ("Projects", "ProjectType"), ("Technologies", "TechnologyType")):
    info[table] = nest.table_from({name: nest.table_from({"Index": i}) for i, (name,) in
                                  enumerate(db.execute(f"select {column} from {table}"))})
nest.globals().GameInfo = info
nest.execute((MOD / "Scripts/WingsNestRules.lua").read_text(encoding="utf-8"))
nest.execute((ROOT / "tests/wings_nest_tiers.lua").read_text(encoding="utf-8-sig"))
