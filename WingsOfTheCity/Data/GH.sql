-- The source units supply formation, AI roles, attacks, targeting and class tags.
CREATE TEMP TABLE WingsGHUnit (id TEXT, source TEXT, trait TEXT, strength INTEGER, moves INTEGER, train INTEGER, cost INTEGER);
INSERT INTO WingsGHUnit VALUES
 ('UNIT_WINGS_GENETIC_SOLDIER','UNIT_WARRIOR','TRAIT_WINGS_G',18,2,1,28),
 ('UNIT_WINGS_LORD_OF_FLIES','UNIT_INFANTRY','TRAIT_WINGS_G',104,4,0,1000),
 ('UNIT_WINGS_MAGGOT_PRINCE','UNIT_NATURALIST','TRAIT_WINGS_G',0,1,0,1),
 ('UNIT_WINGS_MOTH_PRINCESS','UNIT_JET_BOMBER','TRAIT_WINGS_G',90,15,0,1000),
 ('UNIT_WINGS_HEISHOU_MAO','UNIT_WARRIOR','TRAIT_WINGS_H',27,4,1,80),
 ('UNIT_WINGS_HEISHOU_SI','UNIT_WARRIOR','TRAIT_WINGS_H',26,2,1,80),
 ('UNIT_WINGS_HEISHOU_WU','UNIT_CAVALRY','TRAIT_WINGS_H',30,4,1,80),
 ('UNIT_WINGS_HEISHOU_YOU','UNIT_WARRIOR','TRAIT_WINGS_H',28,2,1,80),
 ('UNIT_WINGS_HEISHOU_WEI','UNIT_WARRIOR','TRAIT_WINGS_H',29,2,1,80);
INSERT INTO Types (Type,Kind) SELECT id,'KIND_UNIT' FROM WingsGHUnit;
INSERT INTO Units (UnitType,Name,Description,TraitType,BaseSightRange,BaseMoves,Combat,Range,Bombard,RangedCombat,Domain,FormationClass,Cost,CanCapture,PromotionClass,CanTrain,PurchaseYield,Maintenance,Stackable,CanTargetAir,PseudoYieldType,ZoneOfControl,AdvisorType,TeamVisibility,AllowBarbarians)
 SELECT t.id,'LOC_'||t.id||'_NAME','LOC_'||t.id||'_DESCRIPTION',t.trait,u.BaseSightRange,t.moves,t.strength,u.Range,u.Bombard,u.RangedCombat,u.Domain,u.FormationClass,t.cost,u.CanCapture,u.PromotionClass,t.train,CASE WHEN t.trait <> 'TRAIT_WINGS_H' THEN 'YIELD_GOLD' END,CASE WHEN t.id='UNIT_WINGS_GENETIC_SOLDIER' THEN 0 ELSE u.Maintenance END,u.Stackable,u.CanTargetAir,u.PseudoYieldType,u.ZoneOfControl,u.AdvisorType,u.TeamVisibility,0 FROM WingsGHUnit t JOIN Units u ON u.UnitType=t.source;
INSERT INTO TypeTags (Type,Tag) SELECT t.id,u.Tag FROM WingsGHUnit t JOIN TypeTags u ON u.Type=t.source;
INSERT INTO UnitAiInfos (UnitType,AiType) SELECT t.id,u.AiType FROM WingsGHUnit t JOIN UnitAiInfos u ON u.UnitType=t.source WHERE u.AiType<>'UNITTYPE_NUCLEAR';
INSERT INTO UnitReplaces VALUES ('UNIT_WINGS_GENETIC_SOLDIER','UNIT_WARRIOR');
-- A native replacement would also turn a fielded Courser into a Wu pack via a paid upgrade.
-- H Corp gives its cavalry production slot to the Wu branch while other players keep theirs.
INSERT INTO Modifiers (ModifierId,ModifierType) VALUES ('WINGS_H_WU_CAVALRY_SLOT','MODIFIER_PLAYER_UNIT_BUILD_DISABLED');
INSERT INTO ModifierArguments (ModifierId,Name,Value) VALUES ('WINGS_H_WU_CAVALRY_SLOT','UnitType','UNIT_CAVALRY');
INSERT INTO TraitModifiers VALUES ('TRAIT_WINGS_H','WINGS_H_WU_CAVALRY_SLOT');
-- The soldier stays in the recruitment list throughout the game. Existing soldiers
-- gain their era strength directly, so no conventional upgrade supersedes this line.
-- Native unit training uses the same local support mechanism as archaeologists.
-- The branch marker doubles as the gate for packs inherited from older saves.
INSERT INTO Types (Type,Kind)
 SELECT 'BUILDING_'||substr(id,6)||'_SCHOOL','KIND_BUILDING' FROM WingsGHUnit WHERE trait='TRAIT_WINGS_H';
INSERT INTO Buildings (BuildingType,Name,PrereqDistrict,Cost,InternalOnly)
 SELECT 'BUILDING_'||substr(id,6)||'_SCHOOL','LOC_'||id||'_NAME','DISTRICT_CITY_CENTER',1,1 FROM WingsGHUnit WHERE trait='TRAIT_WINGS_H';
INSERT INTO Unit_BuildingPrereqs (Unit,PrereqBuilding,NumSupported)
 SELECT id,'BUILDING_'||substr(id,6)||'_SCHOOL',2 FROM WingsGHUnit WHERE trait='TRAIT_WINGS_H';
DROP TABLE WingsGHUnit;

CREATE TEMP TABLE WingsGHLab (id TEXT, trait TEXT, resource TEXT);
INSERT INTO WingsGHLab VALUES
 ('BUILDING_WINGS_GENETIC_RESEARCH_LAB','TRAIT_WINGS_G','RESOURCE_WINGS_AUGMENTATIONS'),
 ('BUILDING_WINGS_BOLUS_LAB','TRAIT_WINGS_H','RESOURCE_WINGS_BOLUS');
INSERT INTO Types (Type,Kind) SELECT id,'KIND_BUILDING' FROM WingsGHLab;
INSERT INTO Types (Type,Kind) SELECT resource,'KIND_RESOURCE' FROM WingsGHLab;
INSERT INTO Resources (ResourceType,Name,ResourceClassType,Happiness,Frequency,Clumped,NoRiver,RequiresRiver)
 SELECT resource,'LOC_'||resource||'_NAME','RESOURCECLASS_LUXURY',CASE WHEN resource='RESOURCE_WINGS_BOLUS' THEN 0 ELSE 4 END,0,0,0,0 FROM WingsGHLab;
INSERT INTO Buildings (BuildingType,Name,Description,TraitType,PrereqTech,PrereqDistrict,PurchaseYield,Cost,Maintenance,CitizenSlots,AdvisorType)
 SELECT id,'LOC_'||id||'_NAME','LOC_'||id||'_DESCRIPTION',trait,PrereqTech,PrereqDistrict,PurchaseYield,Cost,Maintenance,CitizenSlots,AdvisorType FROM WingsGHLab CROSS JOIN Buildings WHERE BuildingType='BUILDING_RESEARCH_LAB';
INSERT INTO BuildingReplaces SELECT id,'BUILDING_RESEARCH_LAB' FROM WingsGHLab;
INSERT INTO BuildingPrereqs SELECT id,PrereqBuilding FROM WingsGHLab CROSS JOIN BuildingPrereqs WHERE Building='BUILDING_RESEARCH_LAB';
INSERT INTO Building_GreatPersonPoints SELECT id,GreatPersonClassType,PointsPerTurn FROM WingsGHLab CROSS JOIN Building_GreatPersonPoints WHERE BuildingType='BUILDING_RESEARCH_LAB';
INSERT INTO Building_YieldChanges SELECT id,YieldType,YieldChange FROM WingsGHLab CROSS JOIN Building_YieldChanges WHERE BuildingType='BUILDING_RESEARCH_LAB';
INSERT INTO Buildings_XP2 (BuildingType,RequiredPower) SELECT id,RequiredPower FROM WingsGHLab CROSS JOIN Buildings_XP2 WHERE BuildingType='BUILDING_RESEARCH_LAB';
INSERT INTO Building_YieldChangesBonusWithPower SELECT id,YieldType,YieldChange FROM WingsGHLab CROSS JOIN Building_YieldChangesBonusWithPower WHERE BuildingType='BUILDING_RESEARCH_LAB';
INSERT INTO Building_CitizenYieldChanges SELECT id,YieldType,YieldChange FROM WingsGHLab CROSS JOIN Building_CitizenYieldChanges WHERE BuildingType='BUILDING_RESEARCH_LAB';
INSERT INTO Modifiers (ModifierId,ModifierType) SELECT id||'_SUPPLY','MODIFIER_SINGLE_CITY_GRANT_RESOURCE_IN_CITY' FROM WingsGHLab;
INSERT INTO ModifierArguments (ModifierId,Name,Value) SELECT id||'_SUPPLY','ResourceType',resource FROM WingsGHLab UNION ALL SELECT id||'_SUPPLY','Amount',1 FROM WingsGHLab;
INSERT INTO BuildingModifiers SELECT id,id||'_SUPPLY' FROM WingsGHLab;
DROP TABLE WingsGHLab;

-- Gate the two base-game projects with the same native player project-availability effect
-- used by Court Festival. Every other major leader keeps the original projects.
CREATE TEMP TABLE WingsGHProject (id TEXT, original TEXT);
INSERT INTO WingsGHProject VALUES ('PROJECT_WINGS_LORD_OF_FLIES','PROJECT_MANHATTAN_PROJECT'),('PROJECT_WINGS_MOTH_PRINCESS','PROJECT_OPERATION_IVY');
INSERT INTO Types (Type,Kind) SELECT id,'KIND_PROJECT' FROM WingsGHProject;
INSERT INTO Projects (ProjectType,Name,ShortName,Description,Cost,PrereqTech,MaxPlayerInstances,AdvisorType,UnlocksFromEffect)
 SELECT id,'LOC_'||id||'_NAME','LOC_'||id||'_NAME','LOC_'||id||'_DESCRIPTION',Cost,PrereqTech,MaxPlayerInstances,AdvisorType,1 FROM WingsGHProject JOIN Projects ON ProjectType=original;
INSERT INTO ProjectPrereqs (ProjectType,PrereqProjectType,MinimumPlayerInstances) VALUES ('PROJECT_WINGS_MOTH_PRINCESS','PROJECT_WINGS_LORD_OF_FLIES',1);
UPDATE Projects SET UnlocksFromEffect=1 WHERE ProjectType IN (SELECT original FROM WingsGHProject);
INSERT OR IGNORE INTO Projects_XP2 (ProjectType,UnlocksFromEffect) SELECT original,1 FROM WingsGHProject UNION ALL SELECT id,1 FROM WingsGHProject;
UPDATE Projects_XP2 SET UnlocksFromEffect=1 WHERE ProjectType IN (SELECT original FROM WingsGHProject);
INSERT INTO Types (Type,Kind) VALUES ('MODIFIER_WINGS_GH_ALLOW_PROJECT','KIND_MODIFIER');
INSERT INTO DynamicModifiers VALUES ('MODIFIER_WINGS_GH_ALLOW_PROJECT','COLLECTION_OWNER','EFFECT_ADD_PLAYER_PROJECT_AVAILABILITY');
INSERT INTO Requirements (RequirementId,RequirementType,Inverse) VALUES ('WINGS_GH_OTHER_CIV','REQUIREMENT_PLAYER_HAS_CIVILIZATION_OR_LEADER_TRAIT',1);
INSERT INTO RequirementArguments (RequirementId,Name,Value) VALUES ('WINGS_GH_OTHER_CIV','TraitType','TRAIT_WINGS_G');
INSERT INTO RequirementSets (RequirementSetId,RequirementSetType) VALUES ('WINGS_GH_OTHER_CIV_SET','REQUIREMENTSET_TEST_ALL');
INSERT INTO RequirementSetRequirements VALUES ('WINGS_GH_OTHER_CIV_SET','WINGS_GH_OTHER_CIV');
INSERT INTO Modifiers (ModifierId,ModifierType,OwnerRequirementSetId)
 SELECT id||'_ALLOW','MODIFIER_WINGS_GH_ALLOW_PROJECT',NULL FROM WingsGHProject UNION ALL SELECT original||'_WINGS_ALLOW','MODIFIER_WINGS_GH_ALLOW_PROJECT','WINGS_GH_OTHER_CIV_SET' FROM WingsGHProject;
INSERT INTO ModifierArguments (ModifierId,Name,Value)
 SELECT id||'_ALLOW','ProjectType',id FROM WingsGHProject UNION ALL SELECT original||'_WINGS_ALLOW','ProjectType',original FROM WingsGHProject;
INSERT INTO TraitModifiers SELECT 'TRAIT_WINGS_G',id||'_ALLOW' FROM WingsGHProject UNION ALL SELECT 'TRAIT_LEADER_MAJOR_CIV',original||'_WINGS_ALLOW' FROM WingsGHProject;
DROP TABLE WingsGHProject;
INSERT INTO Modifiers (ModifierId,ModifierType) VALUES ('WINGS_G_UPGRADE_GOLD','MODIFIER_PLAYER_ADJUST_UNIT_UPGRADE_DISCOUNT_PERCENT'),('WINGS_G_UPGRADE_RESOURCE','MODIFIER_PLAYER_ADJUST_UNIT_UPGRADE_RESOURCE_COST_MODIFIER');
INSERT INTO ModifierArguments (ModifierId,Name,Value) VALUES ('WINGS_G_UPGRADE_GOLD','Amount',35),('WINGS_G_UPGRADE_RESOURCE','Amount',35);
INSERT INTO TraitModifiers VALUES ('TRAIT_WINGS_G','WINGS_G_UPGRADE_GOLD'),('TRAIT_WINGS_G','WINGS_G_UPGRADE_RESOURCE');

-- Inactive abilities let the simulation update a unit when its era, territory, or cloak changes.
CREATE TEMP TABLE WingsGHAbility (id TEXT, modifier TEXT, argument TEXT, amount INTEGER);
INSERT INTO WingsGHAbility VALUES
 ('WINGS_DOUBLE','MODIFIER_UNIT_ADJUST_NUM_ATTACKS','Amount',1),
 ('WINGS_CLOAK','MODIFIER_PLAYER_UNIT_ADJUST_HIDDEN_VISIBILITY','Hidden',1),
 ('WINGS_WALL','MODIFIER_PLAYER_UNIT_ADJUST_ENABLE_WALL_ATTACK','Enable',1),
 ('WINGS_HOME_1','MODIFIER_PLAYER_UNIT_ADJUST_MOVEMENT','Amount',1),
 ('WINGS_HOME_2','MODIFIER_PLAYER_UNIT_ADJUST_MOVEMENT','Amount',2),
 ('WINGS_CARAPACE','MODIFIER_UNIT_ADJUST_COMBAT_STRENGTH','Amount',5);
CREATE TEMP TABLE WingsGHBit (n INTEGER);
INSERT INTO WingsGHBit VALUES (1),(2),(4),(8),(16),(32),(64),(128),(256),(512);
INSERT INTO WingsGHAbility SELECT 'WINGS_GH_ERA_'||n,'MODIFIER_UNIT_ADJUST_COMBAT_STRENGTH','Amount',n*8 FROM WingsGHBit WHERE n<=8;
INSERT INTO Types (Type,Kind) SELECT 'ABILITY_'||id,'KIND_ABILITY' FROM WingsGHAbility;
INSERT INTO UnitAbilities (UnitAbilityType,Name,Description,Inactive) SELECT 'ABILITY_'||id,'LOC_ABILITY_'||id||'_NAME','LOC_ABILITY_'||id||'_NAME',1 FROM WingsGHAbility;
INSERT INTO Tags (Tag,Vocabulary) VALUES ('CLASS_WINGS_GH_AUGMENTABLE','ABILITY_CLASS');
INSERT INTO TypeTags (Type,Tag) SELECT 'ABILITY_'||id,'CLASS_WINGS_GH_AUGMENTABLE' FROM WingsGHAbility;
INSERT INTO TypeTags (Type,Tag) SELECT UnitType,'CLASS_WINGS_GH_AUGMENTABLE' FROM Units WHERE UnitType IN ('UNIT_WINGS_LORD_OF_FLIES','UNIT_WINGS_MOTH_PRINCESS','UNIT_WINGS_GENETIC_SOLDIER') OR UnitType LIKE 'UNIT_WINGS_HEISHOU_%';
INSERT INTO Modifiers (ModifierId,ModifierType) SELECT id,modifier FROM WingsGHAbility;
INSERT INTO ModifierArguments (ModifierId,Name,Value) SELECT id,argument,amount FROM WingsGHAbility;
INSERT INTO UnitAbilityModifiers SELECT 'ABILITY_'||id,id FROM WingsGHAbility WHERE id NOT GLOB 'WINGS_GH_ERA_*';
INSERT INTO UnitAbilityModifiers VALUES ('ABILITY_WINGS_DOUBLE','MOD_MOVE_AFTER_ATTACKING');
INSERT INTO ModifierStrings (ModifierId,Context,Text) SELECT id,'Preview','LOC_ABILITY_'||id||'_NAME' FROM WingsGHAbility WHERE modifier='MODIFIER_UNIT_ADJUST_COMBAT_STRENGTH';
DROP TABLE WingsGHAbility;

-- Markers are internal City Center buildings so trades and conquests can add AND remove
-- cumulative city modifiers. Ten binary places cover the map's practical city count.
CREATE TEMP TABLE WingsGHMarker (family TEXT, measure TEXT, scale INTEGER);
INSERT INTO WingsGHMarker VALUES ('AUG','YIELD_PRODUCTION',2),('PLANT','YIELD_SCIENCE',2),('BOLUS','AMENITY',1),('PRODUCT','RESOURCE_WINGS_BOLUS',1);
INSERT INTO Types (Type,Kind) SELECT 'BUILDING_WINGS_GH_'||family||'_'||n,'KIND_BUILDING' FROM WingsGHMarker CROSS JOIN WingsGHBit;
INSERT INTO Buildings (BuildingType,Name,PrereqDistrict,Cost,InternalOnly,Entertainment)
 SELECT 'BUILDING_WINGS_GH_'||family||'_'||n,'LOC_WINGS_GH_INTERNAL','DISTRICT_CITY_CENTER',1,1,CASE WHEN measure='AMENITY' THEN n ELSE 0 END FROM WingsGHMarker CROSS JOIN WingsGHBit;
INSERT INTO Modifiers (ModifierId,ModifierType)
 SELECT 'WINGS_GH_'||family||'_'||n,CASE WHEN family='PRODUCT' THEN 'MODIFIER_SINGLE_CITY_GRANT_RESOURCE_IN_CITY' ELSE 'MODIFIER_SINGLE_CITY_ADJUST_CITY_YIELD_MODIFIER' END FROM WingsGHMarker CROSS JOIN WingsGHBit WHERE family<>'BOLUS';
INSERT INTO ModifierArguments (ModifierId,Name,Value)
 SELECT 'WINGS_GH_'||family||'_'||n,'Amount',scale*n FROM WingsGHMarker CROSS JOIN WingsGHBit WHERE family<>'BOLUS'
 UNION ALL SELECT 'WINGS_GH_'||family||'_'||n,CASE WHEN family='PRODUCT' THEN 'ResourceType' ELSE 'YieldType' END,measure FROM WingsGHMarker CROSS JOIN WingsGHBit WHERE family<>'BOLUS';
INSERT INTO BuildingModifiers SELECT 'BUILDING_WINGS_GH_'||family||'_'||n,'WINGS_GH_'||family||'_'||n FROM WingsGHMarker CROSS JOIN WingsGHBit WHERE family<>'BOLUS';
DROP TABLE WingsGHMarker;

-- Firaxis exposes flat integer plot adjustments. Bits hold the 150% bonus above
-- the worked plantation's unmodified yields, including terrain and technologies.
CREATE TEMP TABLE WingsGHPlot AS SELECT YieldType,n,'WINGS_H_'||YieldType||'_'||n AS id FROM Yields CROSS JOIN WingsGHBit WHERE n<=128;
INSERT INTO Requirements (RequirementId,RequirementType) SELECT id,'REQUIREMENT_PLOT_PROPERTY_MATCHES' FROM WingsGHPlot;
INSERT INTO RequirementArguments (RequirementId,Name,Value) SELECT id,'PropertyName',id FROM WingsGHPlot UNION ALL SELECT id,'PropertyMinimum',1 FROM WingsGHPlot;
INSERT INTO Requirements (RequirementId,RequirementType) VALUES ('WINGS_H_LIVE_PLANTATION','REQUIREMENT_PLOT_IMPROVEMENT_TYPE_MATCHES');
INSERT INTO RequirementArguments (RequirementId,Name,Value) VALUES ('WINGS_H_LIVE_PLANTATION','ImprovementType','IMPROVEMENT_PLANTATION');
INSERT INTO RequirementSets (RequirementSetId,RequirementSetType) SELECT id,'REQUIREMENTSET_TEST_ALL' FROM WingsGHPlot;
INSERT INTO RequirementSetRequirements SELECT id,id FROM WingsGHPlot UNION ALL SELECT id,'WINGS_H_LIVE_PLANTATION' FROM WingsGHPlot;
INSERT INTO Modifiers (ModifierId,ModifierType,SubjectRequirementSetId) SELECT id,'MODIFIER_PLAYER_ADJUST_PLOT_YIELD',id FROM WingsGHPlot;
INSERT INTO ModifierArguments (ModifierId,Name,Value) SELECT id,'YieldType',YieldType FROM WingsGHPlot UNION ALL SELECT id,'Amount',n FROM WingsGHPlot;
INSERT INTO TraitModifiers SELECT 'TRAIT_WINGS_H',id FROM WingsGHPlot;
DROP TABLE WingsGHPlot;
DROP TABLE WingsGHBit;
UPDATE Units SET Range=(SELECT Range FROM Units WHERE UnitType='UNIT_JET_FIGHTER'), BaseMoves=(SELECT BaseMoves FROM Units WHERE UnitType='UNIT_JET_FIGHTER') WHERE UnitType='UNIT_WINGS_MOTH_PRINCESS';
