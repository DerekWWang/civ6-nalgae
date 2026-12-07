INSERT INTO Types(Type,Kind) VALUES ('RESOURCE_WINGS_PACKAGED_TIME','KIND_RESOURCE');
INSERT INTO Resources(ResourceType,Name,ResourceClassType,Frequency) VALUES ('RESOURCE_WINGS_PACKAGED_TIME','LOC_RESOURCE_WINGS_PACKAGED_TIME_NAME','RESOURCECLASS_STRATEGIC',0);
INSERT INTO Resource_Consumption(ResourceType,Accumulate,StockpileCap) VALUES ('RESOURCE_WINGS_PACKAGED_TIME',1,60);
INSERT INTO Types(Type,Kind) VALUES ('RESOURCE_WINGS_COMMERCIAL_TIME','KIND_RESOURCE');
INSERT INTO Resources(ResourceType,Name,ResourceClassType,Frequency) VALUES ('RESOURCE_WINGS_COMMERCIAL_TIME','LOC_RESOURCE_WINGS_COMMERCIAL_TIME_NAME','RESOURCECLASS_STRATEGIC',0);
INSERT INTO Resource_Consumption(ResourceType,Accumulate,StockpileCap) VALUES ('RESOURCE_WINGS_COMMERCIAL_TIME',1,60);
INSERT INTO Types(Type,Kind) VALUES ('RESOURCE_WINGS_ENKEPHALIN','KIND_RESOURCE');
INSERT INTO Resources(ResourceType,Name,ResourceClassType,Frequency) VALUES ('RESOURCE_WINGS_ENKEPHALIN','LOC_RESOURCE_WINGS_ENKEPHALIN_NAME','RESOURCECLASS_STRATEGIC',0);
INSERT INTO Resource_Consumption(ResourceType,Accumulate,StockpileCap) VALUES ('RESOURCE_WINGS_ENKEPHALIN',1,60);
INSERT INTO Types(Type,Kind) VALUES ('BUILDING_WINGS_SYNCHRONIZATION_CLOCK','KIND_BUILDING');
INSERT INTO Buildings(BuildingType,Name,Description,PrereqDistrict,PrereqTech,TraitType,Cost,Maintenance,InternalOnly,MustPurchase,PurchaseYield) VALUES ('BUILDING_WINGS_SYNCHRONIZATION_CLOCK','LOC_BUILDING_WINGS_SYNCHRONIZATION_CLOCK_NAME','LOC_BUILDING_WINGS_SYNCHRONIZATION_CLOCK_DESCRIPTION','DISTRICT_CITY_CENTER','TECH_CURRENCY','TRAIT_WINGS_T',90,1,0,0,'YIELD_GOLD');
INSERT INTO Types(Type,Kind) VALUES ('BUILDING_WINGS_CONTAINMENT','KIND_BUILDING');
INSERT INTO Buildings(BuildingType,Name,Description,PrereqDistrict,PrereqTech,TraitType,Cost,Maintenance,InternalOnly,MustPurchase,PurchaseYield) VALUES ('BUILDING_WINGS_CONTAINMENT','LOC_BUILDING_WINGS_CONTAINMENT_NAME','LOC_BUILDING_WINGS_CONTAINMENT_DESCRIPTION','DISTRICT_CITY_CENTER','TECH_MINING','TRAIT_WINGS_L',65,1,0,0,'YIELD_GOLD');
INSERT INTO Types(Type,Kind) VALUES ('BUILDING_WINGS_GRID','KIND_BUILDING');
INSERT INTO Buildings(BuildingType,Name,Description,PrereqDistrict,PrereqTech,TraitType,Cost,Maintenance,InternalOnly,MustPurchase,PurchaseYield) VALUES ('BUILDING_WINGS_GRID','LOC_BUILDING_WINGS_GRID_NAME','LOC_BUILDING_WINGS_GRID_DESCRIPTION','DISTRICT_CITY_CENTER',NULL,NULL,1,0,1,1,NULL);
INSERT INTO Types(Type,Kind) VALUES
 ('BUILDING_WINGS_WORKSHOP_WHALE_OIL','KIND_BUILDING'),
 ('BUILDING_WINGS_WORKSHOP_ENKEPHALIN','KIND_BUILDING');
INSERT INTO Buildings(BuildingType,Name,PrereqDistrict,Cost,InternalOnly,MustPurchase) VALUES
 ('BUILDING_WINGS_WORKSHOP_WHALE_OIL','LOC_BUILDING_WINGS_WORKSHOP_WHALE_OIL_NAME','DISTRICT_CITY_CENTER',1,1,1),
 ('BUILDING_WINGS_WORKSHOP_ENKEPHALIN','LOC_BUILDING_WINGS_WORKSHOP_ENKEPHALIN_NAME','DISTRICT_CITY_CENTER',1,1,1);
INSERT INTO Building_YieldChanges(BuildingType,YieldType,YieldChange) VALUES
 ('BUILDING_WINGS_WORKSHOP_WHALE_OIL','YIELD_PRODUCTION',1),
 ('BUILDING_WINGS_WORKSHOP_ENKEPHALIN','YIELD_PRODUCTION',2);
INSERT INTO Types(Type,Kind) VALUES ('PROJECT_WINGS_TT2','KIND_PROJECT'), ('PROJECT_WINGS_TT4','KIND_PROJECT');
INSERT INTO Projects(ProjectType,Name,ShortName,Description,Cost,PrereqTech,PrereqDistrict,RequiredBuilding,MaxPlayerInstances,UnlocksFromEffect,AdvisorType) VALUES
 ('PROJECT_WINGS_TT2','LOC_PROJECT_WINGS_TT2_NAME','LOC_PROJECT_WINGS_TT2_NAME','LOC_PROJECT_WINGS_TT2_DESCRIPTION',320,'TECH_SCIENTIFIC_THEORY','DISTRICT_CITY_CENTER','BUILDING_WINGS_SYNCHRONIZATION_CLOCK',1,1,'ADVISOR_TECHNOLOGY'),
 ('PROJECT_WINGS_TT4','LOC_PROJECT_WINGS_TT4_NAME','LOC_PROJECT_WINGS_TT4_NAME','LOC_PROJECT_WINGS_TT4_DESCRIPTION',650,'TECH_COMPUTERS','DISTRICT_CITY_CENTER','BUILDING_WINGS_SYNCHRONIZATION_CLOCK',1,1,'ADVISOR_TECHNOLOGY');
INSERT INTO Projects_XP2(ProjectType,UnlocksFromEffect,RequiredBuilding)
 SELECT ProjectType,1,RequiredBuilding FROM Projects WHERE ProjectType IN ('PROJECT_WINGS_TT2','PROJECT_WINGS_TT4');
INSERT INTO ProjectPrereqs(ProjectType,PrereqProjectType,MinimumPlayerInstances) VALUES ('PROJECT_WINGS_TT4','PROJECT_WINGS_TT2',1);
INSERT INTO Modifiers(ModifierId,ModifierType) VALUES ('WINGS_ALLOW_TT2','MODIFIER_WINGS_GH_ALLOW_PROJECT'),('WINGS_ALLOW_TT4','MODIFIER_WINGS_GH_ALLOW_PROJECT');
INSERT INTO ModifierArguments(ModifierId,Name,Value) VALUES ('WINGS_ALLOW_TT2','ProjectType','PROJECT_WINGS_TT2'),('WINGS_ALLOW_TT4','ProjectType','PROJECT_WINGS_TT4');
INSERT INTO TraitModifiers(TraitType,ModifierId) VALUES ('TRAIT_WINGS_T','WINGS_ALLOW_TT2'),('TRAIT_WINGS_T','WINGS_ALLOW_TT4');
INSERT INTO Modifiers(ModifierId,ModifierType) VALUES ('WINGS_GRID_PWR','MODIFIER_SINGLE_CITY_ADJUST_FREE_POWER');
INSERT INTO ModifierArguments(ModifierId,Name,Value) VALUES ('WINGS_GRID_PWR','Amount','4'),('WINGS_GRID_PWR','SourceType','FREE_POWER_SOURCE_MISC');
INSERT INTO BuildingModifiers(BuildingType,ModifierId) VALUES ('BUILDING_WINGS_GRID','WINGS_GRID_PWR');
-- Export native unmet power demand to gameplay Lua on GS contexts without City:GetPower.
INSERT INTO Requirements(RequirementId,RequirementType,Inverse)
 VALUES ('WINGS_GRID_REQUIRES_UNPOWERED','REQUIREMENT_CITY_IS_POWERED',1);
INSERT INTO RequirementSets(RequirementSetId,RequirementSetType)
 VALUES ('WINGS_GRID_UNPOWERED_CITY','REQUIREMENTSET_TEST_ALL');
INSERT INTO RequirementSetRequirements(RequirementSetId,RequirementId)
 VALUES ('WINGS_GRID_UNPOWERED_CITY','WINGS_GRID_REQUIRES_UNPOWERED');
INSERT INTO Modifiers(ModifierId,ModifierType,SubjectRequirementSetId)
 VALUES ('WINGS_GRID_UNSERVED','MODIFIER_SINGLE_CITY_ADJUST_PROPERTY','WINGS_GRID_UNPOWERED_CITY');
INSERT INTO ModifierArguments(ModifierId,Name,Value)
 VALUES ('WINGS_GRID_UNSERVED','Key','WingsProductUnpowered'),('WINGS_GRID_UNSERVED','Amount',1);
INSERT INTO BuildingModifiers(BuildingType,ModifierId)
 SELECT BuildingType,'WINGS_GRID_UNSERVED' FROM Buildings_XP2 WHERE RequiredPower>0;
INSERT INTO Modifiers(ModifierId,ModifierType) VALUES ('WINGS_T_FACTORY','MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER');
INSERT INTO ModifierArguments(ModifierId,Name,Value) VALUES ('WINGS_T_FACTORY','Amount','35'),('WINGS_T_FACTORY','YieldType','YIELD_PRODUCTION');
INSERT INTO TraitModifiers(TraitType,ModifierId) VALUES ('TRAIT_WINGS_T','WINGS_T_FACTORY');
INSERT INTO Modifiers(ModifierId,ModifierType) VALUES ('WINGS_T_EUREKA','MODIFIER_PLAYER_ADJUST_TECHNOLOGY_BOOST');
INSERT INTO ModifierArguments(ModifierId,Name,Value) VALUES ('WINGS_T_EUREKA','Amount','10');
INSERT INTO TraitModifiers(TraitType,ModifierId) VALUES ('TRAIT_WINGS_T','WINGS_T_EUREKA');
INSERT INTO Modifiers(ModifierId,ModifierType) VALUES ('WINGS_T_HAPPY_PRODUCTION','MODIFIER_PLAYER_CITIES_ADJUST_HAPPINESS_YIELD');
INSERT INTO ModifierArguments(ModifierId,Name,Value) VALUES ('WINGS_T_HAPPY_PRODUCTION','Amount','-5'),('WINGS_T_HAPPY_PRODUCTION','HappinessType','HAPPINESS_HAPPY'),('WINGS_T_HAPPY_PRODUCTION','YieldType','YIELD_PRODUCTION');
INSERT INTO TraitModifiers(TraitType,ModifierId) VALUES ('TRAIT_WINGS_T','WINGS_T_HAPPY_PRODUCTION');
INSERT INTO Modifiers(ModifierId,ModifierType) VALUES ('WINGS_T_HAPPY_GOLD','MODIFIER_PLAYER_CITIES_ADJUST_HAPPINESS_YIELD');
INSERT INTO ModifierArguments(ModifierId,Name,Value) VALUES ('WINGS_T_HAPPY_GOLD','Amount','-5'),('WINGS_T_HAPPY_GOLD','HappinessType','HAPPINESS_HAPPY'),('WINGS_T_HAPPY_GOLD','YieldType','YIELD_GOLD');
INSERT INTO TraitModifiers(TraitType,ModifierId) VALUES ('TRAIT_WINGS_T','WINGS_T_HAPPY_GOLD');
INSERT INTO Modifiers(ModifierId,ModifierType) VALUES ('WINGS_T_HAPPY_FAITH','MODIFIER_PLAYER_CITIES_ADJUST_HAPPINESS_YIELD');
INSERT INTO ModifierArguments(ModifierId,Name,Value) VALUES ('WINGS_T_HAPPY_FAITH','Amount','-5'),('WINGS_T_HAPPY_FAITH','HappinessType','HAPPINESS_HAPPY'),('WINGS_T_HAPPY_FAITH','YieldType','YIELD_FAITH');
INSERT INTO TraitModifiers(TraitType,ModifierId) VALUES ('TRAIT_WINGS_T','WINGS_T_HAPPY_FAITH');
INSERT INTO Modifiers(ModifierId,ModifierType) VALUES ('WINGS_T_HAPPY_SCIENCE','MODIFIER_PLAYER_CITIES_ADJUST_HAPPINESS_YIELD');
INSERT INTO ModifierArguments(ModifierId,Name,Value) VALUES ('WINGS_T_HAPPY_SCIENCE','Amount','-5'),('WINGS_T_HAPPY_SCIENCE','HappinessType','HAPPINESS_HAPPY'),('WINGS_T_HAPPY_SCIENCE','YieldType','YIELD_SCIENCE');
INSERT INTO TraitModifiers(TraitType,ModifierId) VALUES ('TRAIT_WINGS_T','WINGS_T_HAPPY_SCIENCE');
INSERT INTO Modifiers(ModifierId,ModifierType) VALUES ('WINGS_T_HAPPY_CULTURE','MODIFIER_PLAYER_CITIES_ADJUST_HAPPINESS_YIELD');
INSERT INTO ModifierArguments(ModifierId,Name,Value) VALUES ('WINGS_T_HAPPY_CULTURE','Amount','-5'),('WINGS_T_HAPPY_CULTURE','HappinessType','HAPPINESS_HAPPY'),('WINGS_T_HAPPY_CULTURE','YieldType','YIELD_CULTURE');
INSERT INTO TraitModifiers(TraitType,ModifierId) VALUES ('TRAIT_WINGS_T','WINGS_T_HAPPY_CULTURE');
INSERT INTO Modifiers(ModifierId,ModifierType) VALUES ('WINGS_T_ECSTATIC_PRODUCTION','MODIFIER_PLAYER_CITIES_ADJUST_HAPPINESS_YIELD');
INSERT INTO ModifierArguments(ModifierId,Name,Value) VALUES ('WINGS_T_ECSTATIC_PRODUCTION','Amount','-10'),('WINGS_T_ECSTATIC_PRODUCTION','HappinessType','HAPPINESS_ECSTATIC'),('WINGS_T_ECSTATIC_PRODUCTION','YieldType','YIELD_PRODUCTION');
INSERT INTO TraitModifiers(TraitType,ModifierId) VALUES ('TRAIT_WINGS_T','WINGS_T_ECSTATIC_PRODUCTION');
INSERT INTO Modifiers(ModifierId,ModifierType) VALUES ('WINGS_T_ECSTATIC_GOLD','MODIFIER_PLAYER_CITIES_ADJUST_HAPPINESS_YIELD');
INSERT INTO ModifierArguments(ModifierId,Name,Value) VALUES ('WINGS_T_ECSTATIC_GOLD','Amount','-10'),('WINGS_T_ECSTATIC_GOLD','HappinessType','HAPPINESS_ECSTATIC'),('WINGS_T_ECSTATIC_GOLD','YieldType','YIELD_GOLD');
INSERT INTO TraitModifiers(TraitType,ModifierId) VALUES ('TRAIT_WINGS_T','WINGS_T_ECSTATIC_GOLD');
INSERT INTO Modifiers(ModifierId,ModifierType) VALUES ('WINGS_T_ECSTATIC_FAITH','MODIFIER_PLAYER_CITIES_ADJUST_HAPPINESS_YIELD');
INSERT INTO ModifierArguments(ModifierId,Name,Value) VALUES ('WINGS_T_ECSTATIC_FAITH','Amount','-10'),('WINGS_T_ECSTATIC_FAITH','HappinessType','HAPPINESS_ECSTATIC'),('WINGS_T_ECSTATIC_FAITH','YieldType','YIELD_FAITH');
INSERT INTO TraitModifiers(TraitType,ModifierId) VALUES ('TRAIT_WINGS_T','WINGS_T_ECSTATIC_FAITH');
INSERT INTO Modifiers(ModifierId,ModifierType) VALUES ('WINGS_T_ECSTATIC_SCIENCE','MODIFIER_PLAYER_CITIES_ADJUST_HAPPINESS_YIELD');
INSERT INTO ModifierArguments(ModifierId,Name,Value) VALUES ('WINGS_T_ECSTATIC_SCIENCE','Amount','-10'),('WINGS_T_ECSTATIC_SCIENCE','HappinessType','HAPPINESS_ECSTATIC'),('WINGS_T_ECSTATIC_SCIENCE','YieldType','YIELD_SCIENCE');
INSERT INTO TraitModifiers(TraitType,ModifierId) VALUES ('TRAIT_WINGS_T','WINGS_T_ECSTATIC_SCIENCE');
INSERT INTO Modifiers(ModifierId,ModifierType) VALUES ('WINGS_T_ECSTATIC_CULTURE','MODIFIER_PLAYER_CITIES_ADJUST_HAPPINESS_YIELD');
INSERT INTO ModifierArguments(ModifierId,Name,Value) VALUES ('WINGS_T_ECSTATIC_CULTURE','Amount','-10'),('WINGS_T_ECSTATIC_CULTURE','HappinessType','HAPPINESS_ECSTATIC'),('WINGS_T_ECSTATIC_CULTURE','YieldType','YIELD_CULTURE');
INSERT INTO TraitModifiers(TraitType,ModifierId) VALUES ('TRAIT_WINGS_T','WINGS_T_ECSTATIC_CULTURE');
INSERT INTO Types(Type,Kind) VALUES ('UNIT_WINGS_TIME_COLLECTOR','KIND_UNIT');
INSERT INTO Units(UnitType,Name,Description,BaseSightRange,BaseMoves,Combat,Domain,FormationClass,Cost,PromotionClass,PrereqTech,PurchaseYield,Maintenance,ZoneOfControl,TraitType,AdvisorType,MandatoryObsoleteTech)
 SELECT 'UNIT_WINGS_TIME_COLLECTOR','LOC_UNIT_WINGS_TIME_COLLECTOR_NAME','LOC_UNIT_WINGS_TIME_COLLECTOR_DESCRIPTION',BaseSightRange,BaseMoves,Combat,Domain,FormationClass,Cost,PromotionClass,PrereqTech,PurchaseYield,Maintenance,ZoneOfControl,'TRAIT_WINGS_T',AdvisorType,MandatoryObsoleteTech FROM Units WHERE UnitType='UNIT_SWORDSMAN';
INSERT INTO UnitReplaces(CivUniqueUnitType,ReplacesUnitType) VALUES ('UNIT_WINGS_TIME_COLLECTOR','UNIT_SWORDSMAN');
INSERT INTO UnitAiInfos(UnitType,AiType) SELECT 'UNIT_WINGS_TIME_COLLECTOR',AiType FROM UnitAiInfos WHERE UnitType='UNIT_SWORDSMAN';
INSERT INTO TypeTags(Type,Tag) SELECT 'UNIT_WINGS_TIME_COLLECTOR',Tag FROM TypeTags WHERE Type='UNIT_SWORDSMAN';
INSERT INTO Types(Type,Kind) VALUES ('UNIT_WINGS_TIME_COLLECTOR_MAN_AT_ARMS','KIND_UNIT');
INSERT INTO Units(UnitType,Name,Description,BaseSightRange,BaseMoves,Combat,Domain,FormationClass,Cost,PromotionClass,PrereqTech,PurchaseYield,Maintenance,ZoneOfControl,TraitType,AdvisorType,MandatoryObsoleteTech)
 SELECT 'UNIT_WINGS_TIME_COLLECTOR_MAN_AT_ARMS','LOC_UNIT_WINGS_TIME_COLLECTOR_MAN_AT_ARMS_NAME','LOC_UNIT_WINGS_TIME_COLLECTOR_MAN_AT_ARMS_DESCRIPTION',BaseSightRange,BaseMoves,Combat,Domain,FormationClass,Cost,PromotionClass,PrereqTech,PurchaseYield,Maintenance,ZoneOfControl,'TRAIT_WINGS_T',AdvisorType,MandatoryObsoleteTech FROM Units WHERE UnitType='UNIT_MAN_AT_ARMS';
INSERT INTO UnitReplaces(CivUniqueUnitType,ReplacesUnitType) VALUES ('UNIT_WINGS_TIME_COLLECTOR_MAN_AT_ARMS','UNIT_MAN_AT_ARMS');
INSERT INTO UnitAiInfos(UnitType,AiType) SELECT 'UNIT_WINGS_TIME_COLLECTOR_MAN_AT_ARMS',AiType FROM UnitAiInfos WHERE UnitType='UNIT_MAN_AT_ARMS';
INSERT INTO TypeTags(Type,Tag) SELECT 'UNIT_WINGS_TIME_COLLECTOR_MAN_AT_ARMS',Tag FROM TypeTags WHERE Type='UNIT_MAN_AT_ARMS';
INSERT INTO Types(Type,Kind) VALUES ('UNIT_WINGS_TIME_COLLECTOR_MUSKETMAN','KIND_UNIT');
INSERT INTO Units(UnitType,Name,Description,BaseSightRange,BaseMoves,Combat,Domain,FormationClass,Cost,PromotionClass,PrereqTech,PurchaseYield,Maintenance,ZoneOfControl,TraitType,AdvisorType,MandatoryObsoleteTech)
 SELECT 'UNIT_WINGS_TIME_COLLECTOR_MUSKETMAN','LOC_UNIT_WINGS_TIME_COLLECTOR_MUSKETMAN_NAME','LOC_UNIT_WINGS_TIME_COLLECTOR_MUSKETMAN_DESCRIPTION',BaseSightRange,BaseMoves,Combat,Domain,FormationClass,Cost,PromotionClass,PrereqTech,PurchaseYield,Maintenance,ZoneOfControl,'TRAIT_WINGS_T',AdvisorType,MandatoryObsoleteTech FROM Units WHERE UnitType='UNIT_MUSKETMAN';
INSERT INTO UnitReplaces(CivUniqueUnitType,ReplacesUnitType) VALUES ('UNIT_WINGS_TIME_COLLECTOR_MUSKETMAN','UNIT_MUSKETMAN');
INSERT INTO UnitAiInfos(UnitType,AiType) SELECT 'UNIT_WINGS_TIME_COLLECTOR_MUSKETMAN',AiType FROM UnitAiInfos WHERE UnitType='UNIT_MUSKETMAN';
INSERT INTO TypeTags(Type,Tag) SELECT 'UNIT_WINGS_TIME_COLLECTOR_MUSKETMAN',Tag FROM TypeTags WHERE Type='UNIT_MUSKETMAN';
INSERT INTO Types(Type,Kind) VALUES ('UNIT_WINGS_TIME_COLLECTOR_LINE_INFANTRY','KIND_UNIT');
INSERT INTO Units(UnitType,Name,Description,BaseSightRange,BaseMoves,Combat,Domain,FormationClass,Cost,PromotionClass,PrereqTech,PurchaseYield,Maintenance,ZoneOfControl,TraitType,AdvisorType,MandatoryObsoleteTech)
 SELECT 'UNIT_WINGS_TIME_COLLECTOR_LINE_INFANTRY','LOC_UNIT_WINGS_TIME_COLLECTOR_LINE_INFANTRY_NAME','LOC_UNIT_WINGS_TIME_COLLECTOR_LINE_INFANTRY_DESCRIPTION',BaseSightRange,BaseMoves,Combat,Domain,FormationClass,Cost,PromotionClass,PrereqTech,PurchaseYield,Maintenance,ZoneOfControl,'TRAIT_WINGS_T',AdvisorType,MandatoryObsoleteTech FROM Units WHERE UnitType='UNIT_LINE_INFANTRY';
INSERT INTO UnitReplaces(CivUniqueUnitType,ReplacesUnitType) VALUES ('UNIT_WINGS_TIME_COLLECTOR_LINE_INFANTRY','UNIT_LINE_INFANTRY');
INSERT INTO UnitAiInfos(UnitType,AiType) SELECT 'UNIT_WINGS_TIME_COLLECTOR_LINE_INFANTRY',AiType FROM UnitAiInfos WHERE UnitType='UNIT_LINE_INFANTRY';
INSERT INTO TypeTags(Type,Tag) SELECT 'UNIT_WINGS_TIME_COLLECTOR_LINE_INFANTRY',Tag FROM TypeTags WHERE Type='UNIT_LINE_INFANTRY';
INSERT INTO Types(Type,Kind) VALUES ('UNIT_WINGS_TIME_COLLECTOR_INFANTRY','KIND_UNIT');
INSERT INTO Units(UnitType,Name,Description,BaseSightRange,BaseMoves,Combat,Domain,FormationClass,Cost,PromotionClass,PrereqTech,PurchaseYield,Maintenance,ZoneOfControl,TraitType,AdvisorType,MandatoryObsoleteTech)
 SELECT 'UNIT_WINGS_TIME_COLLECTOR_INFANTRY','LOC_UNIT_WINGS_TIME_COLLECTOR_INFANTRY_NAME','LOC_UNIT_WINGS_TIME_COLLECTOR_INFANTRY_DESCRIPTION',BaseSightRange,BaseMoves,Combat,Domain,FormationClass,Cost,PromotionClass,PrereqTech,PurchaseYield,Maintenance,ZoneOfControl,'TRAIT_WINGS_T',AdvisorType,MandatoryObsoleteTech FROM Units WHERE UnitType='UNIT_INFANTRY';
INSERT INTO UnitReplaces(CivUniqueUnitType,ReplacesUnitType) VALUES ('UNIT_WINGS_TIME_COLLECTOR_INFANTRY','UNIT_INFANTRY');
INSERT INTO UnitAiInfos(UnitType,AiType) SELECT 'UNIT_WINGS_TIME_COLLECTOR_INFANTRY',AiType FROM UnitAiInfos WHERE UnitType='UNIT_INFANTRY';
INSERT INTO TypeTags(Type,Tag) SELECT 'UNIT_WINGS_TIME_COLLECTOR_INFANTRY',Tag FROM TypeTags WHERE Type='UNIT_INFANTRY';
INSERT INTO Types(Type,Kind) VALUES ('UNIT_WINGS_TIME_COLLECTOR_MECHANIZED_INFANTRY','KIND_UNIT');
INSERT INTO Units(UnitType,Name,Description,BaseSightRange,BaseMoves,Combat,Domain,FormationClass,Cost,PromotionClass,PrereqTech,PurchaseYield,Maintenance,ZoneOfControl,TraitType,AdvisorType,MandatoryObsoleteTech)
 SELECT 'UNIT_WINGS_TIME_COLLECTOR_MECHANIZED_INFANTRY','LOC_UNIT_WINGS_TIME_COLLECTOR_MECHANIZED_INFANTRY_NAME','LOC_UNIT_WINGS_TIME_COLLECTOR_MECHANIZED_INFANTRY_DESCRIPTION',BaseSightRange,BaseMoves,Combat,Domain,FormationClass,Cost,PromotionClass,PrereqTech,PurchaseYield,Maintenance,ZoneOfControl,'TRAIT_WINGS_T',AdvisorType,MandatoryObsoleteTech FROM Units WHERE UnitType='UNIT_MECHANIZED_INFANTRY';
INSERT INTO UnitReplaces(CivUniqueUnitType,ReplacesUnitType) VALUES ('UNIT_WINGS_TIME_COLLECTOR_MECHANIZED_INFANTRY','UNIT_MECHANIZED_INFANTRY');
INSERT INTO UnitAiInfos(UnitType,AiType) SELECT 'UNIT_WINGS_TIME_COLLECTOR_MECHANIZED_INFANTRY',AiType FROM UnitAiInfos WHERE UnitType='UNIT_MECHANIZED_INFANTRY';
INSERT INTO TypeTags(Type,Tag) SELECT 'UNIT_WINGS_TIME_COLLECTOR_MECHANIZED_INFANTRY',Tag FROM TypeTags WHERE Type='UNIT_MECHANIZED_INFANTRY';
INSERT INTO Types(Type,Kind) VALUES ('UNIT_WINGS_EGO_AGENT','KIND_UNIT');
INSERT INTO Units(UnitType,Name,Description,BaseSightRange,BaseMoves,Combat,Domain,FormationClass,Cost,PromotionClass,PrereqTech,PurchaseYield,Maintenance,ZoneOfControl,TraitType,AdvisorType,MandatoryObsoleteTech)
 SELECT 'UNIT_WINGS_EGO_AGENT','LOC_UNIT_WINGS_EGO_AGENT_NAME','LOC_UNIT_WINGS_EGO_AGENT_DESCRIPTION',BaseSightRange,BaseMoves,Combat,Domain,FormationClass,Cost,PromotionClass,PrereqTech,PurchaseYield,Maintenance,ZoneOfControl,'TRAIT_WINGS_L',AdvisorType,MandatoryObsoleteTech FROM Units WHERE UnitType='UNIT_WARRIOR';
INSERT INTO UnitReplaces(CivUniqueUnitType,ReplacesUnitType) VALUES ('UNIT_WINGS_EGO_AGENT','UNIT_WARRIOR');
INSERT INTO UnitAiInfos(UnitType,AiType) SELECT 'UNIT_WINGS_EGO_AGENT',AiType FROM UnitAiInfos WHERE UnitType='UNIT_WARRIOR';
INSERT INTO TypeTags(Type,Tag) SELECT 'UNIT_WINGS_EGO_AGENT',Tag FROM TypeTags WHERE Type='UNIT_WARRIOR';
INSERT INTO Types(Type,Kind) VALUES ('UNIT_WINGS_EGO_AGENT_SWORDSMAN','KIND_UNIT');
INSERT INTO Units(UnitType,Name,Description,BaseSightRange,BaseMoves,Combat,Domain,FormationClass,Cost,PromotionClass,PrereqTech,PurchaseYield,Maintenance,ZoneOfControl,TraitType,AdvisorType,MandatoryObsoleteTech)
 SELECT 'UNIT_WINGS_EGO_AGENT_SWORDSMAN','LOC_UNIT_WINGS_EGO_AGENT_SWORDSMAN_NAME','LOC_UNIT_WINGS_EGO_AGENT_SWORDSMAN_DESCRIPTION',BaseSightRange,BaseMoves,Combat,Domain,FormationClass,Cost,PromotionClass,PrereqTech,PurchaseYield,Maintenance,ZoneOfControl,'TRAIT_WINGS_L',AdvisorType,MandatoryObsoleteTech FROM Units WHERE UnitType='UNIT_SWORDSMAN';
INSERT INTO UnitReplaces(CivUniqueUnitType,ReplacesUnitType) VALUES ('UNIT_WINGS_EGO_AGENT_SWORDSMAN','UNIT_SWORDSMAN');
INSERT INTO UnitAiInfos(UnitType,AiType) SELECT 'UNIT_WINGS_EGO_AGENT_SWORDSMAN',AiType FROM UnitAiInfos WHERE UnitType='UNIT_SWORDSMAN';
INSERT INTO TypeTags(Type,Tag) SELECT 'UNIT_WINGS_EGO_AGENT_SWORDSMAN',Tag FROM TypeTags WHERE Type='UNIT_SWORDSMAN';
INSERT INTO Types(Type,Kind) VALUES ('UNIT_WINGS_EGO_AGENT_MAN_AT_ARMS','KIND_UNIT');
INSERT INTO Units(UnitType,Name,Description,BaseSightRange,BaseMoves,Combat,Domain,FormationClass,Cost,PromotionClass,PrereqTech,PurchaseYield,Maintenance,ZoneOfControl,TraitType,AdvisorType,MandatoryObsoleteTech)
 SELECT 'UNIT_WINGS_EGO_AGENT_MAN_AT_ARMS','LOC_UNIT_WINGS_EGO_AGENT_MAN_AT_ARMS_NAME','LOC_UNIT_WINGS_EGO_AGENT_MAN_AT_ARMS_DESCRIPTION',BaseSightRange,BaseMoves,Combat,Domain,FormationClass,Cost,PromotionClass,PrereqTech,PurchaseYield,Maintenance,ZoneOfControl,'TRAIT_WINGS_L',AdvisorType,MandatoryObsoleteTech FROM Units WHERE UnitType='UNIT_MAN_AT_ARMS';
INSERT INTO UnitReplaces(CivUniqueUnitType,ReplacesUnitType) VALUES ('UNIT_WINGS_EGO_AGENT_MAN_AT_ARMS','UNIT_MAN_AT_ARMS');
INSERT INTO UnitAiInfos(UnitType,AiType) SELECT 'UNIT_WINGS_EGO_AGENT_MAN_AT_ARMS',AiType FROM UnitAiInfos WHERE UnitType='UNIT_MAN_AT_ARMS';
INSERT INTO TypeTags(Type,Tag) SELECT 'UNIT_WINGS_EGO_AGENT_MAN_AT_ARMS',Tag FROM TypeTags WHERE Type='UNIT_MAN_AT_ARMS';
INSERT INTO Types(Type,Kind) VALUES ('UNIT_WINGS_EGO_AGENT_MUSKETMAN','KIND_UNIT');
INSERT INTO Units(UnitType,Name,Description,BaseSightRange,BaseMoves,Combat,Domain,FormationClass,Cost,PromotionClass,PrereqTech,PurchaseYield,Maintenance,ZoneOfControl,TraitType,AdvisorType,MandatoryObsoleteTech)
 SELECT 'UNIT_WINGS_EGO_AGENT_MUSKETMAN','LOC_UNIT_WINGS_EGO_AGENT_MUSKETMAN_NAME','LOC_UNIT_WINGS_EGO_AGENT_MUSKETMAN_DESCRIPTION',BaseSightRange,BaseMoves,Combat,Domain,FormationClass,Cost,PromotionClass,PrereqTech,PurchaseYield,Maintenance,ZoneOfControl,'TRAIT_WINGS_L',AdvisorType,MandatoryObsoleteTech FROM Units WHERE UnitType='UNIT_MUSKETMAN';
INSERT INTO UnitReplaces(CivUniqueUnitType,ReplacesUnitType) VALUES ('UNIT_WINGS_EGO_AGENT_MUSKETMAN','UNIT_MUSKETMAN');
INSERT INTO UnitAiInfos(UnitType,AiType) SELECT 'UNIT_WINGS_EGO_AGENT_MUSKETMAN',AiType FROM UnitAiInfos WHERE UnitType='UNIT_MUSKETMAN';
INSERT INTO TypeTags(Type,Tag) SELECT 'UNIT_WINGS_EGO_AGENT_MUSKETMAN',Tag FROM TypeTags WHERE Type='UNIT_MUSKETMAN';
INSERT INTO Types(Type,Kind) VALUES ('UNIT_WINGS_EGO_AGENT_LINE_INFANTRY','KIND_UNIT');
INSERT INTO Units(UnitType,Name,Description,BaseSightRange,BaseMoves,Combat,Domain,FormationClass,Cost,PromotionClass,PrereqTech,PurchaseYield,Maintenance,ZoneOfControl,TraitType,AdvisorType,MandatoryObsoleteTech)
 SELECT 'UNIT_WINGS_EGO_AGENT_LINE_INFANTRY','LOC_UNIT_WINGS_EGO_AGENT_LINE_INFANTRY_NAME','LOC_UNIT_WINGS_EGO_AGENT_LINE_INFANTRY_DESCRIPTION',BaseSightRange,BaseMoves,Combat,Domain,FormationClass,Cost,PromotionClass,PrereqTech,PurchaseYield,Maintenance,ZoneOfControl,'TRAIT_WINGS_L',AdvisorType,MandatoryObsoleteTech FROM Units WHERE UnitType='UNIT_LINE_INFANTRY';
INSERT INTO UnitReplaces(CivUniqueUnitType,ReplacesUnitType) VALUES ('UNIT_WINGS_EGO_AGENT_LINE_INFANTRY','UNIT_LINE_INFANTRY');
INSERT INTO UnitAiInfos(UnitType,AiType) SELECT 'UNIT_WINGS_EGO_AGENT_LINE_INFANTRY',AiType FROM UnitAiInfos WHERE UnitType='UNIT_LINE_INFANTRY';
INSERT INTO TypeTags(Type,Tag) SELECT 'UNIT_WINGS_EGO_AGENT_LINE_INFANTRY',Tag FROM TypeTags WHERE Type='UNIT_LINE_INFANTRY';
INSERT INTO Types(Type,Kind) VALUES ('UNIT_WINGS_EGO_AGENT_INFANTRY','KIND_UNIT');
INSERT INTO Units(UnitType,Name,Description,BaseSightRange,BaseMoves,Combat,Domain,FormationClass,Cost,PromotionClass,PrereqTech,PurchaseYield,Maintenance,ZoneOfControl,TraitType,AdvisorType,MandatoryObsoleteTech)
 SELECT 'UNIT_WINGS_EGO_AGENT_INFANTRY','LOC_UNIT_WINGS_EGO_AGENT_INFANTRY_NAME','LOC_UNIT_WINGS_EGO_AGENT_INFANTRY_DESCRIPTION',BaseSightRange,BaseMoves,Combat,Domain,FormationClass,Cost,PromotionClass,PrereqTech,PurchaseYield,Maintenance,ZoneOfControl,'TRAIT_WINGS_L',AdvisorType,MandatoryObsoleteTech FROM Units WHERE UnitType='UNIT_INFANTRY';
INSERT INTO UnitReplaces(CivUniqueUnitType,ReplacesUnitType) VALUES ('UNIT_WINGS_EGO_AGENT_INFANTRY','UNIT_INFANTRY');
INSERT INTO UnitAiInfos(UnitType,AiType) SELECT 'UNIT_WINGS_EGO_AGENT_INFANTRY',AiType FROM UnitAiInfos WHERE UnitType='UNIT_INFANTRY';
INSERT INTO TypeTags(Type,Tag) SELECT 'UNIT_WINGS_EGO_AGENT_INFANTRY',Tag FROM TypeTags WHERE Type='UNIT_INFANTRY';
INSERT INTO Types(Type,Kind) VALUES ('UNIT_WINGS_EGO_AGENT_MECHANIZED_INFANTRY','KIND_UNIT');
INSERT INTO Units(UnitType,Name,Description,BaseSightRange,BaseMoves,Combat,Domain,FormationClass,Cost,PromotionClass,PrereqTech,PurchaseYield,Maintenance,ZoneOfControl,TraitType,AdvisorType,MandatoryObsoleteTech)
 SELECT 'UNIT_WINGS_EGO_AGENT_MECHANIZED_INFANTRY','LOC_UNIT_WINGS_EGO_AGENT_MECHANIZED_INFANTRY_NAME','LOC_UNIT_WINGS_EGO_AGENT_MECHANIZED_INFANTRY_DESCRIPTION',BaseSightRange,BaseMoves,Combat,Domain,FormationClass,Cost,PromotionClass,PrereqTech,PurchaseYield,Maintenance,ZoneOfControl,'TRAIT_WINGS_L',AdvisorType,MandatoryObsoleteTech FROM Units WHERE UnitType='UNIT_MECHANIZED_INFANTRY';
INSERT INTO UnitReplaces(CivUniqueUnitType,ReplacesUnitType) VALUES ('UNIT_WINGS_EGO_AGENT_MECHANIZED_INFANTRY','UNIT_MECHANIZED_INFANTRY');
INSERT INTO UnitAiInfos(UnitType,AiType) SELECT 'UNIT_WINGS_EGO_AGENT_MECHANIZED_INFANTRY',AiType FROM UnitAiInfos WHERE UnitType='UNIT_MECHANIZED_INFANTRY';
INSERT INTO TypeTags(Type,Tag) SELECT 'UNIT_WINGS_EGO_AGENT_MECHANIZED_INFANTRY',Tag FROM TypeTags WHERE Type='UNIT_MECHANIZED_INFANTRY';
INSERT INTO Types(Type,Kind) VALUES ('ABILITY_WINGS_OVERCHARGE','KIND_ABILITY');
INSERT INTO UnitAbilities(UnitAbilityType,Name,Description,Inactive) VALUES ('ABILITY_WINGS_OVERCHARGE','LOC_ABILITY_WINGS_OVERCHARGE_NAME','LOC_ABILITY_WINGS_OVERCHARGE_DESCRIPTION',1);
INSERT INTO TypeTags(Type,Tag) VALUES ('ABILITY_WINGS_OVERCHARGE','CLASS_MELEE');
INSERT INTO Modifiers(ModifierId,ModifierType) VALUES ('WINGS_L_OVERCHARGE','MODIFIER_UNIT_ADJUST_COMBAT_STRENGTH');
INSERT INTO ModifierArguments(ModifierId,Name,Value) VALUES ('WINGS_L_OVERCHARGE','Amount','7');
INSERT INTO UnitAbilityModifiers(UnitAbilityType,ModifierId) VALUES ('ABILITY_WINGS_OVERCHARGE','WINGS_L_OVERCHARGE');
INSERT INTO ModifierStrings(ModifierId,Context,Text) VALUES ('WINGS_L_OVERCHARGE','Preview','LOC_ABILITY_WINGS_OVERCHARGE_NAME');

INSERT INTO UnitUpgrades(Unit,UpgradeUnit) VALUES ('UNIT_WINGS_TIME_COLLECTOR','UNIT_WINGS_TIME_COLLECTOR_MAN_AT_ARMS');
INSERT INTO UnitUpgrades(Unit,UpgradeUnit) VALUES ('UNIT_WINGS_TIME_COLLECTOR_MAN_AT_ARMS','UNIT_WINGS_TIME_COLLECTOR_MUSKETMAN');
INSERT INTO UnitUpgrades(Unit,UpgradeUnit) VALUES ('UNIT_WINGS_TIME_COLLECTOR_MUSKETMAN','UNIT_WINGS_TIME_COLLECTOR_LINE_INFANTRY');
INSERT INTO UnitUpgrades(Unit,UpgradeUnit) VALUES ('UNIT_WINGS_TIME_COLLECTOR_LINE_INFANTRY','UNIT_WINGS_TIME_COLLECTOR_INFANTRY');
INSERT INTO UnitUpgrades(Unit,UpgradeUnit) VALUES ('UNIT_WINGS_TIME_COLLECTOR_INFANTRY','UNIT_WINGS_TIME_COLLECTOR_MECHANIZED_INFANTRY');
INSERT INTO UnitUpgrades(Unit,UpgradeUnit) VALUES ('UNIT_WINGS_EGO_AGENT','UNIT_WINGS_EGO_AGENT_SWORDSMAN');
INSERT INTO UnitUpgrades(Unit,UpgradeUnit) VALUES ('UNIT_WINGS_EGO_AGENT_SWORDSMAN','UNIT_WINGS_EGO_AGENT_MAN_AT_ARMS');
INSERT INTO UnitUpgrades(Unit,UpgradeUnit) VALUES ('UNIT_WINGS_EGO_AGENT_MAN_AT_ARMS','UNIT_WINGS_EGO_AGENT_MUSKETMAN');
INSERT INTO UnitUpgrades(Unit,UpgradeUnit) VALUES ('UNIT_WINGS_EGO_AGENT_MUSKETMAN','UNIT_WINGS_EGO_AGENT_LINE_INFANTRY');
INSERT INTO UnitUpgrades(Unit,UpgradeUnit) VALUES ('UNIT_WINGS_EGO_AGENT_LINE_INFANTRY','UNIT_WINGS_EGO_AGENT_INFANTRY');
INSERT INTO UnitUpgrades(Unit,UpgradeUnit) VALUES ('UNIT_WINGS_EGO_AGENT_INFANTRY','UNIT_WINGS_EGO_AGENT_MECHANIZED_INFANTRY');

-- Keep each replacement on the same Gathering Storm resource economy as its parent.
UPDATE Units SET StrategicResource = (
 SELECT base.StrategicResource FROM UnitReplaces r JOIN Units base ON base.UnitType=r.ReplacesUnitType
 WHERE r.CivUniqueUnitType=Units.UnitType
) WHERE TraitType IN ('TRAIT_WINGS_L','TRAIT_WINGS_T');
INSERT INTO Units_XP2(UnitType,ResourceCost,ResourceMaintenanceAmount,ResourceMaintenanceType)
 SELECT r.CivUniqueUnitType,x.ResourceCost,x.ResourceMaintenanceAmount,x.ResourceMaintenanceType
 FROM UnitReplaces r JOIN Units_XP2 x ON x.UnitType=r.ReplacesUnitType
 JOIN Units u ON u.UnitType=r.CivUniqueUnitType WHERE u.TraitType IN ('TRAIT_WINGS_L','TRAIT_WINGS_T');

-- Gameplay places and resolves these sites.
INSERT INTO Types(Type, Kind)
VALUES ('IMPROVEMENT_WINGS_ABNORMALITY', 'KIND_IMPROVEMENT');

INSERT INTO Improvements
    (ImprovementType, Name, Description, Icon, PlunderType, Buildable,
     CanBuildOutsideTerritory, Goody, GoodyNotify, RemoveOnEntry, Removable)
VALUES
    ('IMPROVEMENT_WINGS_ABNORMALITY', 'LOC_IMPROVEMENT_WINGS_ABNORMALITY_NAME',
     'LOC_IMPROVEMENT_WINGS_ABNORMALITY_DESCRIPTION', 'ICON_IMPROVEMENT_WINGS_ABNORMALITY',
     'NO_PLUNDER', 0, 1, 0, 0, 0, 0);

-- Use the ruleset's wilderness terrain and feature list independently of village rewards.
INSERT INTO Improvement_ValidTerrains(ImprovementType, TerrainType)
SELECT 'IMPROVEMENT_WINGS_ABNORMALITY', TerrainType
FROM Improvement_ValidTerrains WHERE ImprovementType = 'IMPROVEMENT_GOODY_HUT';

INSERT INTO Improvement_ValidFeatures(ImprovementType, FeatureType)
SELECT 'IMPROVEMENT_WINGS_ABNORMALITY', FeatureType
FROM Improvement_ValidFeatures WHERE ImprovementType = 'IMPROVEMENT_GOODY_HUT';
