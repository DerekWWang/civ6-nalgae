-- Copy the active ruleset's costs, strengths, role tags and resource requirements.
CREATE TEMP TABLE WingsRWReplacements (NewUnit TEXT PRIMARY KEY, BaseUnit TEXT, Wing TEXT);
INSERT INTO WingsRWReplacements VALUES
 ('UNIT_WINGS_RABBIT_RECRUIT','UNIT_WARRIOR','R'),
 ('UNIT_WINGS_RABBIT_SWORD','UNIT_SWORDSMAN','R'),
 ('UNIT_WINGS_RABBIT_ARMS','UNIT_MAN_AT_ARMS','R'),
 ('UNIT_WINGS_RABBIT','UNIT_MUSKETMAN','R'),
 ('UNIT_WINGS_RABBIT_LINE','UNIT_LINE_INFANTRY','R'),
 ('UNIT_WINGS_RABBIT_INFANTRY','UNIT_INFANTRY','R'),
 ('UNIT_WINGS_RABBIT_MECHANIZED','UNIT_MECHANIZED_INFANTRY','R'),
 ('UNIT_WINGS_SPACE_RIPPER','UNIT_FIGHTER','W'),
 ('UNIT_WINGS_SPACE_RIPPER_JET','UNIT_JET_FIGHTER','W');
INSERT INTO Types(Type,Kind) SELECT NewUnit,'KIND_UNIT' FROM WingsRWReplacements;
INSERT INTO Units(UnitType,Name,Description,TraitType,Domain,FormationClass,PromotionClass,BaseSightRange,
 BaseMoves,Combat,RangedCombat,Range,Bombard,Cost,CanCapture,ZoneOfControl,CanTargetAir,AntiAirCombat,
 StrategicResource,Maintenance,PurchaseYield,PrereqTech,PrereqCivic,PrereqDistrict,MandatoryObsoleteTech,
 AdvisorType,PseudoYieldType)
SELECT NewUnit,'LOC_'||NewUnit||'_NAME','LOC_WINGS_'||Wing||'_UNIT_DESCRIPTION','TRAIT_WINGS_'||Wing,
 Domain,FormationClass,PromotionClass,BaseSightRange,BaseMoves,Combat,RangedCombat,Range,Bombard,Cost,
 CanCapture,ZoneOfControl,CanTargetAir,AntiAirCombat,StrategicResource,
 CASE WHEN Wing='R' THEN Maintenance*2 ELSE Maintenance END,PurchaseYield,PrereqTech,PrereqCivic,
 PrereqDistrict,MandatoryObsoleteTech,AdvisorType,PseudoYieldType FROM Units JOIN WingsRWReplacements ON BaseUnit=UnitType;
INSERT INTO UnitReplaces SELECT NewUnit,BaseUnit FROM WingsRWReplacements;
INSERT INTO TypeTags SELECT NewUnit,Tag FROM TypeTags JOIN WingsRWReplacements ON BaseUnit=Type;
INSERT INTO UnitAiInfos SELECT NewUnit,AiType FROM UnitAiInfos JOIN WingsRWReplacements ON BaseUnit=UnitType;
INSERT INTO UnitUpgrades SELECT NewUnit,UpgradeUnit FROM UnitUpgrades JOIN WingsRWReplacements ON BaseUnit=Unit WHERE Wing='W';
-- Each slot replaces one native unit. All fielded squads use the same base
-- attack and research-driven armour, regardless of when they were recruited.
UPDATE Units SET Name='LOC_UNIT_WINGS_RABBIT_NAME', Combat=(SELECT Combat+5 FROM Units WHERE UnitType='UNIT_WARRIOR'),
 BaseMoves=(SELECT BaseMoves FROM Units WHERE UnitType='UNIT_WARRIOR'),
 MandatoryObsoleteTech=(SELECT successor.PrereqTech FROM WingsRWReplacements r
 JOIN UnitUpgrades step ON step.Unit=r.BaseUnit JOIN Units successor ON successor.UnitType=step.UpgradeUnit
 WHERE r.NewUnit=Units.UnitType)
 WHERE UnitType IN (SELECT NewUnit FROM WingsRWReplacements WHERE Wing='R');
INSERT INTO Units_XP2(UnitType,ResourceCost,ResourceMaintenanceType,ResourceMaintenanceAmount)
 SELECT NewUnit,ResourceCost,ResourceMaintenanceType,ResourceMaintenanceAmount FROM Units_XP2 JOIN WingsRWReplacements ON BaseUnit=UnitType;

-- Rabbits use the Wings two-unit corps command. Native formation commands would also allow armies.
INSERT OR IGNORE INTO Units_XP2(UnitType) SELECT NewUnit FROM WingsRWReplacements WHERE Wing='R';
UPDATE Units_XP2 SET CanFormMilitaryFormation=0 WHERE UnitType IN (SELECT NewUnit FROM WingsRWReplacements WHERE Wing='R');

INSERT INTO Types(Type,Kind) VALUES
 ('BUILDING_WINGS_HATCHERY','KIND_BUILDING'),('BUILDING_WINGS_WARP_STATION','KIND_BUILDING'),
 ('PROJECT_WINGS_CLONE_MATERIAL','KIND_PROJECT'),('PROJECT_WINGS_STATION','KIND_PROJECT'),
 ('MODIFIER_WINGS_ALLOW_PROJECT','KIND_MODIFIER');
INSERT INTO Buildings(BuildingType,Name,Description,TraitType,Cost,PrereqTech,PrereqDistrict,Housing,Maintenance,
 CitizenSlots,PurchaseYield,AdvisorType) SELECT 'BUILDING_WINGS_HATCHERY','LOC_BUILDING_WINGS_HATCHERY_NAME',
 'LOC_BUILDING_WINGS_HATCHERY_DESCRIPTION','TRAIT_WINGS_R',Cost,'TECH_GUNPOWDER',PrereqDistrict,Housing,Maintenance,
 CitizenSlots,PurchaseYield,AdvisorType FROM Buildings WHERE BuildingType='BUILDING_MILITARY_ACADEMY';
INSERT INTO BuildingReplaces VALUES ('BUILDING_WINGS_HATCHERY','BUILDING_MILITARY_ACADEMY');
INSERT INTO BuildingPrereqs SELECT 'BUILDING_WINGS_HATCHERY',PrereqBuilding FROM BuildingPrereqs WHERE Building='BUILDING_MILITARY_ACADEMY';
INSERT INTO Building_YieldChanges SELECT 'BUILDING_WINGS_HATCHERY',YieldType,YieldChange FROM Building_YieldChanges WHERE BuildingType='BUILDING_MILITARY_ACADEMY';
INSERT INTO Building_GreatPersonPoints SELECT 'BUILDING_WINGS_HATCHERY',GreatPersonClassType,PointsPerTurn FROM Building_GreatPersonPoints WHERE BuildingType='BUILDING_MILITARY_ACADEMY';
INSERT INTO BuildingModifiers SELECT 'BUILDING_WINGS_HATCHERY',ModifierId FROM BuildingModifiers WHERE BuildingType='BUILDING_MILITARY_ACADEMY';
INSERT INTO Buildings_XP2(BuildingType,RequiredPower) VALUES ('BUILDING_WINGS_HATCHERY',6);
INSERT INTO Unit_BuildingPrereqs(Unit,PrereqBuilding) SELECT NewUnit,'BUILDING_WINGS_HATCHERY' FROM WingsRWReplacements WHERE Wing='R';
INSERT INTO Buildings(BuildingType,Name,Description,Cost,PrereqDistrict,InternalOnly) VALUES
 ('BUILDING_WINGS_WARP_STATION','LOC_BUILDING_WINGS_WARP_STATION_NAME','LOC_BUILDING_WINGS_WARP_STATION_DESCRIPTION',1,'DISTRICT_CITY_CENTER',1);
INSERT INTO Building_YieldChanges VALUES ('BUILDING_WINGS_WARP_STATION','YIELD_GOLD',5);
INSERT INTO Modifiers(ModifierId,ModifierType) VALUES ('WINGS_STATION_AIR_SLOTS','MODIFIER_PLAYER_DISTRICT_GRANT_AIR_SLOTS');
INSERT INTO ModifierArguments(ModifierId,Name,Value) VALUES ('WINGS_STATION_AIR_SLOTS','Amount',3);
INSERT INTO BuildingModifiers VALUES ('BUILDING_WINGS_WARP_STATION','WINGS_STATION_AIR_SLOTS');

INSERT INTO Projects(ProjectType,Name,ShortName,Description,Cost,PrereqDistrict,RequiredBuilding,UnlocksFromEffect) VALUES
 ('PROJECT_WINGS_CLONE_MATERIAL','LOC_PROJECT_WINGS_CLONE_MATERIAL_NAME','LOC_PROJECT_WINGS_CLONE_MATERIAL_NAME','LOC_PROJECT_WINGS_CLONE_MATERIAL_DESCRIPTION',60,'DISTRICT_ENCAMPMENT','BUILDING_WINGS_HATCHERY',1);
INSERT INTO Projects(ProjectType,Name,ShortName,Description,Cost,PrereqDistrict,UnlocksFromEffect) VALUES
 ('PROJECT_WINGS_STATION','LOC_PROJECT_WINGS_STATION_NAME','LOC_PROJECT_WINGS_STATION_NAME','LOC_PROJECT_WINGS_STATION_DESCRIPTION',180,'DISTRICT_CITY_CENTER',1);
INSERT INTO Projects_XP2(ProjectType,UnlocksFromEffect,RequiredBuilding) VALUES
 ('PROJECT_WINGS_STATION',1,NULL), ('PROJECT_WINGS_CLONE_MATERIAL',1,'BUILDING_WINGS_HATCHERY');
INSERT INTO DynamicModifiers VALUES ('MODIFIER_WINGS_ALLOW_PROJECT','COLLECTION_OWNER','EFFECT_ADD_PLAYER_PROJECT_AVAILABILITY');
INSERT INTO Modifiers(ModifierId,ModifierType) VALUES ('WINGS_STATION_PROJECT','MODIFIER_WINGS_ALLOW_PROJECT'),('WINGS_CLONE_PROJECT','MODIFIER_WINGS_ALLOW_PROJECT');
INSERT INTO ModifierArguments(ModifierId,Name,Value) VALUES ('WINGS_STATION_PROJECT','ProjectType','PROJECT_WINGS_STATION'),('WINGS_CLONE_PROJECT','ProjectType','PROJECT_WINGS_CLONE_MATERIAL');
INSERT INTO TraitModifiers VALUES ('TRAIT_WINGS_W','WINGS_STATION_PROJECT'),('TRAIT_WINGS_R','WINGS_CLONE_PROJECT');

CREATE TEMP TABLE WingsRWAbilities (Suffix TEXT PRIMARY KEY, Passive INTEGER, Strength INTEGER);
INSERT INTO WingsRWAbilities VALUES
 ('SERUM',0,0),('RUTHLESS',0,0),('OUTSKIRTS',0,0),('HATCHERY_TRAINING',0,0),('CORPS',0,7),
 ('POWER_1',0,1),('POWER_2',0,2),('POWER_4',0,4),('POWER_8',0,8),('POWER_16',0,16);
INSERT INTO Types(Type,Kind) SELECT 'ABILITY_WINGS_'||Suffix,'KIND_ABILITY' FROM WingsRWAbilities;
INSERT INTO Tags VALUES ('CLASS_WINGS_RABBIT','ABILITY_CLASS');
INSERT INTO TypeTags SELECT NewUnit,'CLASS_WINGS_RABBIT' FROM WingsRWReplacements WHERE Wing='R';
INSERT INTO UnitAbilities(UnitAbilityType,Name,Description,Inactive,Permanent)
 SELECT 'ABILITY_WINGS_'||Suffix,'LOC_WINGS_ABILITY_'||CASE WHEN Strength>0 AND Suffix<>'CORPS' THEN 'STRENGTH' ELSE Suffix END||'_NAME',
 'LOC_WINGS_ABILITY_'||CASE WHEN Strength>0 AND Suffix<>'CORPS' THEN 'STRENGTH' ELSE Suffix END||'_DESCRIPTION',1-Passive,0 FROM WingsRWAbilities;
INSERT INTO TypeTags SELECT 'ABILITY_WINGS_'||Suffix,'CLASS_WINGS_RABBIT' FROM WingsRWAbilities WHERE Passive=1;
INSERT INTO TypeTags SELECT 'ABILITY_WINGS_'||Suffix,t.Tag FROM WingsRWAbilities a,Tags t
 WHERE a.Passive=0 AND t.Vocabulary='ABILITY_CLASS'
 AND EXISTS (SELECT 1 FROM TypeTags v JOIN Units u ON u.UnitType=v.Type WHERE v.Tag=t.Tag);
INSERT INTO Modifiers(ModifierId,ModifierType) SELECT 'WINGS_RW_'||Suffix,'MODIFIER_UNIT_ADJUST_COMBAT_STRENGTH' FROM WingsRWAbilities WHERE Strength>0;
INSERT INTO ModifierArguments(ModifierId,Name,Value) SELECT 'WINGS_RW_'||Suffix,'Amount',Strength FROM WingsRWAbilities WHERE Strength>0;
INSERT INTO UnitAbilityModifiers SELECT 'ABILITY_WINGS_'||Suffix,'WINGS_RW_'||Suffix FROM WingsRWAbilities WHERE Strength>0;
INSERT INTO ModifierStrings(ModifierId,Context,Text) SELECT 'WINGS_RW_'||Suffix,'Preview','LOC_WINGS_ABILITY_'||CASE WHEN Suffix='CORPS' THEN 'CORPS' ELSE 'STRENGTH' END||'_NAME' FROM WingsRWAbilities WHERE Strength>0;
INSERT INTO UnitAbilityModifiers VALUES ('ABILITY_WINGS_SERUM','SAMURAI_NO_REDUCTION_DAMAGE');
INSERT INTO Modifiers(ModifierId,ModifierType) VALUES ('WINGS_OUTSKIRTS_TERRAIN','MODIFIER_PLAYER_UNIT_ADJUST_IGNORE_TERRAIN_COST'),('WINGS_OUTSKIRTS_RIVERS','MODIFIER_PLAYER_UNIT_ADJUST_IGNORE_RIVERS'),('WINGS_OUTSKIRTS_ZOC','MODIFIER_PLAYER_UNIT_ADJUST_IGNORE_ZOC');
INSERT INTO ModifierArguments(ModifierId,Name,Value) VALUES ('WINGS_OUTSKIRTS_TERRAIN','Type','ALL'),('WINGS_OUTSKIRTS_TERRAIN','Ignore',1),('WINGS_OUTSKIRTS_RIVERS','Ignore',1),('WINGS_OUTSKIRTS_ZOC','Ignore',1);
INSERT INTO UnitAbilityModifiers VALUES ('ABILITY_WINGS_OUTSKIRTS','WINGS_OUTSKIRTS_TERRAIN'),('ABILITY_WINGS_OUTSKIRTS','WINGS_OUTSKIRTS_RIVERS'),('ABILITY_WINGS_OUTSKIRTS','WINGS_OUTSKIRTS_ZOC');
-- The native promotion chooser can show three columns. Keep the normal melee branches
-- and put Rabbit training in the center column, with one promotion spent at every step.
INSERT INTO Types(Type,Kind) VALUES ('PROMOTION_CLASS_WINGS_RABBIT','KIND_PROMOTION_CLASS'),
 ('PROMOTION_WINGS_SERUM','KIND_PROMOTION'),('PROMOTION_WINGS_RUTHLESS','KIND_PROMOTION'),('PROMOTION_WINGS_OUTSKIRTS','KIND_PROMOTION');
INSERT INTO UnitPromotionClasses VALUES ('PROMOTION_CLASS_WINGS_RABBIT','LOC_UNIT_WINGS_RABBIT_NAME');
INSERT INTO Types(Type,Kind) SELECT 'PROMOTION_WINGS_R_'||substr(UnitPromotionType,11),'KIND_PROMOTION'
 FROM UnitPromotions WHERE PromotionClass='PROMOTION_CLASS_MELEE';
INSERT INTO UnitPromotions(UnitPromotionType,Name,Description,Level,Specialization,PromotionClass,[Column])
 SELECT 'PROMOTION_WINGS_R_'||substr(UnitPromotionType,11),Name,Description,Level,Specialization,'PROMOTION_CLASS_WINGS_RABBIT',[Column]
 FROM UnitPromotions WHERE PromotionClass='PROMOTION_CLASS_MELEE';
INSERT INTO UnitPromotionPrereqs SELECT 'PROMOTION_WINGS_R_'||substr(p.UnitPromotion,11),'PROMOTION_WINGS_R_'||substr(p.PrereqUnitPromotion,11)
 FROM UnitPromotionPrereqs p JOIN UnitPromotions a ON a.UnitPromotionType=p.UnitPromotion
 JOIN UnitPromotions b ON b.UnitPromotionType=p.PrereqUnitPromotion
 WHERE a.PromotionClass='PROMOTION_CLASS_MELEE' AND b.PromotionClass='PROMOTION_CLASS_MELEE';
INSERT INTO UnitPromotionModifiers SELECT 'PROMOTION_WINGS_R_'||substr(m.UnitPromotionType,11),m.ModifierId
 FROM UnitPromotionModifiers m JOIN UnitPromotions a ON a.UnitPromotionType=m.UnitPromotionType WHERE a.PromotionClass='PROMOTION_CLASS_MELEE';
INSERT INTO UnitPromotions(UnitPromotionType,Name,Description,Level,PromotionClass,[Column]) VALUES
 ('PROMOTION_WINGS_SERUM','LOC_WINGS_ABILITY_SERUM_NAME','LOC_WINGS_ABILITY_SERUM_DESCRIPTION',1,'PROMOTION_CLASS_WINGS_RABBIT',2),
 ('PROMOTION_WINGS_RUTHLESS','LOC_WINGS_ABILITY_RUTHLESS_NAME','LOC_WINGS_ABILITY_RUTHLESS_DESCRIPTION',2,'PROMOTION_CLASS_WINGS_RABBIT',2),
 ('PROMOTION_WINGS_OUTSKIRTS','LOC_WINGS_ABILITY_OUTSKIRTS_NAME','LOC_WINGS_ABILITY_OUTSKIRTS_DESCRIPTION',3,'PROMOTION_CLASS_WINGS_RABBIT',2);
INSERT INTO UnitPromotionPrereqs VALUES ('PROMOTION_WINGS_RUTHLESS','PROMOTION_WINGS_SERUM'),
 ('PROMOTION_WINGS_OUTSKIRTS','PROMOTION_WINGS_RUTHLESS'),('PROMOTION_WINGS_R_ELITE_GUARD','PROMOTION_WINGS_OUTSKIRTS');
INSERT INTO UnitPromotionModifiers VALUES ('PROMOTION_WINGS_SERUM','SAMURAI_NO_REDUCTION_DAMAGE');
UPDATE Units SET PromotionClass='PROMOTION_CLASS_WINGS_RABBIT' WHERE UnitType IN (SELECT NewUnit FROM WingsRWReplacements WHERE Wing='R');
INSERT INTO RequirementSets VALUES ('WINGS_RABBIT_DEFENDING','REQUIREMENTSET_TEST_ALL');
INSERT INTO RequirementSetRequirements VALUES ('WINGS_RABBIT_DEFENDING','PLAYER_IS_DEFENDER_REQUIREMENTS');
CREATE TEMP TABLE WingsRabbitArmor AS
 SELECT 'ABILITY_WINGS_ARMOR_'||r.BaseUnit AS Ability, 'WINGS_ARMOR_'||r.BaseUnit AS Modifier,
        (SELECT COUNT(*) FROM WingsRWReplacements other JOIN Units equipment ON equipment.UnitType=other.BaseUnit
         WHERE other.Wing='R' AND equipment.PrereqTech IS NOT NULL AND equipment.Combat<=u.Combat) AS Strength
 FROM WingsRWReplacements r JOIN Units u ON u.UnitType=r.BaseUnit

 WHERE r.Wing='R' AND u.PrereqTech IS NOT NULL;
INSERT INTO Types(Type,Kind) SELECT Ability,'KIND_ABILITY' FROM WingsRabbitArmor;
INSERT INTO UnitAbilities(UnitAbilityType,Name,Description,Inactive,Permanent)
 SELECT Ability,'LOC_WINGS_R_ARMOR_NAME','LOC_WINGS_R_ARMOR_DESCRIPTION',1,0 FROM WingsRabbitArmor;
INSERT INTO TypeTags SELECT Ability,'CLASS_WINGS_RABBIT' FROM WingsRabbitArmor;
INSERT INTO Modifiers(ModifierId,ModifierType,SubjectRequirementSetId)
 SELECT Modifier,'MODIFIER_UNIT_ADJUST_COMBAT_STRENGTH','WINGS_RABBIT_DEFENDING' FROM WingsRabbitArmor;
INSERT INTO ModifierArguments(ModifierId,Name,Value) SELECT Modifier,'Amount',Strength FROM WingsRabbitArmor;
INSERT INTO UnitAbilityModifiers SELECT Ability,Modifier FROM WingsRabbitArmor;
INSERT INTO ModifierStrings(ModifierId,Context,Text) SELECT Modifier,'Preview','LOC_WINGS_R_ARMOR_NAME' FROM WingsRabbitArmor;
DROP TABLE WingsRabbitArmor;
DROP TABLE WingsRWAbilities;
DROP TABLE WingsRWReplacements;
