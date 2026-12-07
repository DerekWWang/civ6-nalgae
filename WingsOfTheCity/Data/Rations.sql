-- A single workforce modifier follows population changes without rounding half portions.
INSERT INTO Types(Type,Kind) VALUES ('BUILDING_WINGS_NEST_WORKFORCE','KIND_BUILDING');
INSERT INTO Buildings(BuildingType,Name,PrereqDistrict,Cost,InternalOnly,MustPurchase)
 VALUES ('BUILDING_WINGS_NEST_WORKFORCE','LOC_WINGS_WORKFORCE','DISTRICT_CITY_CENTER',1,1,1);
INSERT INTO Modifiers(ModifierId,ModifierType) VALUES
 ('WINGS_NEST_WORKFORCE_FOOD','MODIFIER_SINGLE_CITY_ADJUST_CITY_YIELD_PER_POPULATION');
INSERT INTO ModifierArguments(ModifierId,Name,Value) VALUES
 ('WINGS_NEST_WORKFORCE_FOOD','YieldType','YIELD_FOOD'),('WINGS_NEST_WORKFORCE_FOOD','Amount','-1.5');
INSERT INTO BuildingModifiers VALUES ('BUILDING_WINGS_NEST_WORKFORCE','WINGS_NEST_WORKFORCE_FOOD');

-- Each active reservation has one reversible building marker in the host city.
CREATE TEMP TABLE WingsRations(Slot INTEGER, Product TEXT, Food INTEGER, Gold INTEGER, Production INTEGER);
INSERT INTO WingsRations VALUES
 (1,'AGRO_PRODUCT',5,0,0),(2,'AGRO_PRODUCT',5,0,0),(3,'AGRO_PRODUCT',0,2,2),
 (1,'MERMAID_PRODUCT',3,0,0),(2,'MERMAID_PRODUCT',3,0,0),(3,'MERMAID_PRODUCT',3,0,0);
INSERT INTO Types(Type,Kind)
 SELECT 'BUILDING_WINGS_NEST_RATION_'||Slot||'_'||Product,'KIND_BUILDING' FROM WingsRations;
INSERT INTO Buildings(BuildingType,Name,PrereqDistrict,Cost,InternalOnly,MustPurchase)
 SELECT 'BUILDING_WINGS_NEST_RATION_'||Slot||'_'||Product,'LOC_WINGS_SUPPLY_SLOT','DISTRICT_CITY_CENTER',1,1,1 FROM WingsRations;
INSERT INTO Building_YieldChanges(BuildingType,YieldType,YieldChange)
 SELECT 'BUILDING_WINGS_NEST_RATION_'||Slot||'_'||Product,'YIELD_FOOD',Food FROM WingsRations WHERE Food>0 UNION ALL
 SELECT 'BUILDING_WINGS_NEST_RATION_'||Slot||'_'||Product,'YIELD_GOLD',Gold FROM WingsRations WHERE Gold>0 UNION ALL
 SELECT 'BUILDING_WINGS_NEST_RATION_'||Slot||'_'||Product,'YIELD_PRODUCTION',Production FROM WingsRations WHERE Production>0;
DROP TABLE WingsRations;

INSERT INTO Types(Type,Kind) VALUES ('BUILDING_WINGS_NEST_EMERGENCY_FOOD','KIND_BUILDING');
INSERT INTO Buildings(BuildingType,Name,PrereqDistrict,Cost,InternalOnly,MustPurchase)
 VALUES ('BUILDING_WINGS_NEST_EMERGENCY_FOOD','LOC_WINGS_RUSH_FOOD','DISTRICT_CITY_CENTER',1,1,1);
INSERT INTO Building_YieldChanges VALUES ('BUILDING_WINGS_NEST_EMERGENCY_FOOD','YIELD_FOOD',5);
