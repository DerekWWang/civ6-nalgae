INSERT INTO Types(Type,Kind) VALUES
 ('DISTRICT_WINGS_NEST','KIND_DISTRICT'),('PROJECT_NEST_DEVELOPMENT','KIND_PROJECT'),
 ('BUILDING_WINGS_NEST_SITE','KIND_BUILDING'),('UNIT_WINGS_FIXER','KIND_UNIT');

-- A city buys construction through its queue. The permit places this actual
-- district only on a legal site, including when the order comes from the AI.
INSERT INTO Districts(DistrictType,Name,Description,PrereqCivic,Cost,RequiresPlacement,
 RequiresPopulation,InternalOnly,OnePerCity,Housing,Maintenance,PlunderType,PlunderAmount,AdvisorType,NoAdjacentCity,Aqueduct,CaptureRemovesBuildings,CaptureRemovesCityDefenses,MilitaryDomain)
 VALUES ('DISTRICT_WINGS_NEST','LOC_DISTRICT_WINGS_NEST_NAME','LOC_DISTRICT_WINGS_NEST_DESCRIPTION',
 'CIVIC_URBANIZATION',54,1,0,1,0,2,0,'PLUNDER_GOLD',50,'ADVISOR_GENERIC',0,0,0,0,'NO_DOMAIN');
INSERT INTO Buildings(BuildingType,Name,PrereqDistrict,Cost,InternalOnly,MustPurchase)
 VALUES ('BUILDING_WINGS_NEST_SITE','LOC_DISTRICT_WINGS_NEST_NAME','DISTRICT_CITY_CENTER',1,1,1);
INSERT INTO Projects(ProjectType,Name,ShortName,Description,PrereqCivic,PrereqDistrict,RequiredBuilding,Cost,CostProgressionModel,CostProgressionParam1)
 SELECT 'PROJECT_NEST_DEVELOPMENT','LOC_PROJECT_NEST_DEVELOPMENT_NAME','LOC_PROJECT_NEST_DEVELOPMENT_NAME',
 'LOC_DISTRICT_WINGS_NEST_DESCRIPTION',PrereqCivic,'DISTRICT_CITY_CENTER','BUILDING_WINGS_NEST_SITE',Cost,CostProgressionModel,CostProgressionParam1
 FROM Districts WHERE DistrictType='DISTRICT_NEIGHBORHOOD';
INSERT INTO Projects_XP2(ProjectType,RequiredBuilding) VALUES ('PROJECT_NEST_DEVELOPMENT','BUILDING_WINGS_NEST_SITE');
CREATE TEMP TABLE WingsNestBonus(Kind TEXT,Points INTEGER);
WITH RECURSIVE Bits(N) AS (VALUES(1) UNION ALL SELECT 2*N FROM Bits WHERE N<256)
INSERT INTO WingsNestBonus SELECT k,N FROM (SELECT 'GOLD' k UNION ALL SELECT 'PRODUCTION' UNION ALL SELECT 'HOUSING'), Bits;
INSERT INTO Types(Type,Kind) SELECT 'BUILDING_WINGS_NEST_'||Kind||'_'||Points,'KIND_BUILDING' FROM WingsNestBonus;
INSERT INTO Buildings(BuildingType,Name,PrereqDistrict,Cost,InternalOnly,MustPurchase)
 SELECT 'BUILDING_WINGS_NEST_'||Kind||'_'||Points,'LOC_DISTRICT_WINGS_NEST_NAME','DISTRICT_CITY_CENTER',1,1,1 FROM WingsNestBonus;
INSERT INTO Modifiers(ModifierId,ModifierType,SubjectRequirementSetId)
 SELECT 'WINGS_NEST_'||Kind||'_'||Points,CASE WHEN Kind='HOUSING' THEN 'MODIFIER_SINGLE_CITY_ADJUST_CITY_HOUSING_FROM_GREAT_PEOPLE'
 ELSE 'MODIFIER_SINGLE_CITY_ADJUST_YIELD_CHANGE' END,'CITY_IS_POWERED' FROM WingsNestBonus;
INSERT INTO ModifierArguments(ModifierId,Name,Value)
 SELECT 'WINGS_NEST_'||Kind||'_'||Points,'Amount',Points FROM WingsNestBonus
 UNION ALL SELECT 'WINGS_NEST_'||Kind||'_'||Points,'YieldType','YIELD_'||Kind FROM WingsNestBonus WHERE Kind<>'HOUSING';
INSERT INTO BuildingModifiers SELECT 'BUILDING_WINGS_NEST_'||Kind||'_'||Points,'WINGS_NEST_'||Kind||'_'||Points FROM WingsNestBonus;
DROP TABLE WingsNestBonus;

-- Districts have no native RequiredPower column. The city holds the exact
-- demand of its completed, unpillaged Nests in non-pillageable power loads.
CREATE TEMP TABLE WingsNestLoad(N INTEGER PRIMARY KEY);
INSERT INTO WingsNestLoad VALUES (1),(2),(4),(8),(16),(32),(64),(128),(256);
INSERT INTO Types(Type,Kind) SELECT 'BUILDING_WINGS_NEST_POWER_'||N,'KIND_BUILDING' FROM WingsNestLoad;
INSERT INTO Buildings(BuildingType,Name,PrereqDistrict,Cost,InternalOnly,MustPurchase)
 SELECT 'BUILDING_WINGS_NEST_POWER_'||N,'LOC_WINGS_NEST_POWER_NAME','DISTRICT_CITY_CENTER',1,1,1 FROM WingsNestLoad;
INSERT INTO Buildings_XP2(BuildingType,RequiredPower,Pillage)
 SELECT 'BUILDING_WINGS_NEST_POWER_'||N,N,0 FROM WingsNestLoad;
INSERT INTO Modifiers(ModifierId,ModifierType,SubjectRequirementSetId)
 VALUES ('WINGS_NEST_POWER_STATE','MODIFIER_SINGLE_CITY_ADJUST_PROPERTY','CITY_IS_POWERED');
INSERT INTO ModifierArguments(ModifierId,Name,Value)
 VALUES ('WINGS_NEST_POWER_STATE','Key','WingsNestPowered'),('WINGS_NEST_POWER_STATE','Amount',1);
INSERT INTO BuildingModifiers SELECT 'BUILDING_WINGS_NEST_POWER_'||N,'WINGS_NEST_POWER_STATE' FROM WingsNestLoad;
DROP TABLE WingsNestLoad;

CREATE TEMP TABLE WingsNestRetail(Id TEXT PRIMARY KEY, Original TEXT);
INSERT INTO WingsNestRetail VALUES
 ('BUILDING_WINGS_NEST_SHOPPING_MALL','BUILDING_SHOPPING_MALL'),
 ('BUILDING_WINGS_NEST_GROCERY_STORE','BUILDING_FOOD_MARKET');
INSERT INTO Types(Type,Kind) SELECT Id,'KIND_BUILDING' FROM WingsNestRetail;
INSERT INTO Types(Type,Kind) VALUES ('BUILDING_WINGS_NEST_LOGISTICS_CENTER','KIND_BUILDING'),('BUILDING_WINGS_NEST_BUSINESS_CENTER','KIND_BUILDING');
INSERT INTO Buildings(BuildingType,Name,Description,PrereqDistrict,PrereqTech,PrereqCivic,Cost,Maintenance,PurchaseYield,Entertainment,AdvisorType)
 SELECT Id,'LOC_'||Id||'_NAME','LOC_'||Id||'_DESCRIPTION','DISTRICT_WINGS_NEST',PrereqTech,PrereqCivic,Cost,Maintenance,PurchaseYield,Entertainment,AdvisorType
 FROM WingsNestRetail JOIN Buildings ON BuildingType=Original;
INSERT INTO Building_YieldChanges SELECT Id,YieldType,YieldChange FROM WingsNestRetail JOIN Building_YieldChanges ON BuildingType=Original;
INSERT INTO Building_YieldChangesBonusWithPower SELECT Id,YieldType,YieldChange FROM WingsNestRetail JOIN Building_YieldChangesBonusWithPower ON BuildingType=Original;
INSERT INTO Buildings_XP2(BuildingType,RequiredPower,EntertainmentBonusWithPower)
 SELECT Id,RequiredPower,EntertainmentBonusWithPower FROM WingsNestRetail JOIN Buildings_XP2 ON BuildingType=Original;
INSERT INTO BuildingModifiers SELECT Id,ModifierId FROM WingsNestRetail JOIN BuildingModifiers ON BuildingType=Original;
DROP TABLE WingsNestRetail;
INSERT INTO Buildings(BuildingType,Name,Description,PrereqDistrict,PrereqTech,Cost,Maintenance,PurchaseYield,AdvisorType)
 SELECT Type,'LOC_'||Type||'_NAME','LOC_'||Type||'_DESCRIPTION','DISTRICT_WINGS_NEST','TECH_ECONOMICS',340,1,'YIELD_GOLD','ADVISOR_GENERIC'
 FROM Types WHERE Type IN ('BUILDING_WINGS_NEST_LOGISTICS_CENTER','BUILDING_WINGS_NEST_BUSINESS_CENTER');
INSERT INTO MutuallyExclusiveBuildings(Building,MutuallyExclusiveBuilding) VALUES
 ('BUILDING_WINGS_NEST_SHOPPING_MALL','BUILDING_WINGS_NEST_GROCERY_STORE'),
 ('BUILDING_WINGS_NEST_GROCERY_STORE','BUILDING_WINGS_NEST_SHOPPING_MALL'),
 ('BUILDING_WINGS_NEST_LOGISTICS_CENTER','BUILDING_WINGS_NEST_BUSINESS_CENTER'),
 ('BUILDING_WINGS_NEST_BUSINESS_CENTER','BUILDING_WINGS_NEST_LOGISTICS_CENTER');
INSERT INTO Modifiers(ModifierId,ModifierType,SubjectRequirementSetId) VALUES
 ('WINGS_NEST_INTERNATIONAL_GOLD','MODIFIER_SINGLE_CITY_ADJUST_TRADE_ROUTE_YIELD_FOR_INTERNATIONAL','CITY_IS_POWERED');
INSERT INTO ModifierArguments(ModifierId,Name,Value) VALUES
 ('WINGS_NEST_INTERNATIONAL_GOLD','YieldType','YIELD_GOLD'),('WINGS_NEST_INTERNATIONAL_GOLD','Amount',3);
INSERT INTO BuildingModifiers(BuildingType,ModifierId) VALUES ('BUILDING_WINGS_NEST_LOGISTICS_CENTER','WINGS_NEST_INTERNATIONAL_GOLD');
CREATE TEMP TABLE WingsNestCommerce(Center TEXT, N INTEGER);
INSERT INTO WingsNestCommerce VALUES ('EXPORT',1),('EXPORT',2),('EXPORT',4),('STOCK',1),('STOCK',2),('STOCK',4);
INSERT INTO Types(Type,Kind) SELECT 'BUILDING_WINGS_NEST_'||Center||'_'||N,'KIND_BUILDING' FROM WingsNestCommerce;
INSERT INTO Buildings(BuildingType,Name,PrereqDistrict,Cost,InternalOnly,MustPurchase)
 SELECT 'BUILDING_WINGS_NEST_'||Center||'_'||N,'LOC_WINGS_NEST_COMMERCE_NAME','DISTRICT_CITY_CENTER',1,1,1 FROM WingsNestCommerce;
-- Reuse the same power-gated flat yield modifiers as the Nest districts.
INSERT INTO BuildingModifiers
 SELECT 'BUILDING_WINGS_NEST_'||Center||'_'||N,'WINGS_NEST_GOLD_'||(2*N) FROM WingsNestCommerce
 UNION ALL SELECT 'BUILDING_WINGS_NEST_STOCK_'||N,'WINGS_NEST_PRODUCTION_'||N FROM WingsNestCommerce WHERE Center='STOCK';
DROP TABLE WingsNestCommerce;

INSERT INTO Units(UnitType,Name,Description,Domain,FormationClass,PromotionClass,BaseSightRange,BaseMoves,Combat,
 Cost,CanTrain,CanCapture,ZoneOfControl,Maintenance,AllowBarbarians)
 VALUES ('UNIT_WINGS_FIXER','LOC_UNIT_WINGS_FIXER_NAME','LOC_UNIT_WINGS_FIXER_DESCRIPTION','DOMAIN_LAND',
 'FORMATION_CLASS_LAND_COMBAT','PROMOTION_CLASS_MELEE',2,2,18,1,0,1,1,0,0);
INSERT INTO Units_XP2(UnitType,CanFormMilitaryFormation) VALUES ('UNIT_WINGS_FIXER',0);
INSERT INTO TypeTags(Type,Tag) SELECT 'UNIT_WINGS_FIXER',Tag FROM TypeTags WHERE Type='UNIT_WARRIOR';
INSERT INTO TypeTags VALUES ('UNIT_WINGS_FIXER','CLASS_WINGS_ERA_EQUIPMENT');
INSERT INTO UnitAiInfos(UnitType,AiType) SELECT 'UNIT_WINGS_FIXER',AiType FROM UnitAiInfos WHERE UnitType='UNIT_WARRIOR';
