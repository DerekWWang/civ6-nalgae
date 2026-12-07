-- T cities keep half the normal positive happiness growth rate. Lua selects a marker
-- using the current ruleset's Happy / Ecstatic growth modifier; unhappy cities keep their penalty.
INSERT INTO Types(Type,Kind) VALUES ('BUILDING_WINGS_SHIFT_HAPPY','KIND_BUILDING'),('BUILDING_WINGS_SHIFT_ECSTATIC','KIND_BUILDING');
INSERT INTO Buildings(BuildingType,Name,InternalOnly,Cost,PrereqDistrict,MustPurchase) VALUES
 ('BUILDING_WINGS_SHIFT_HAPPY','LOC_TRAIT_WINGS_T_NAME',1,1,'DISTRICT_CITY_CENTER',1),
 ('BUILDING_WINGS_SHIFT_ECSTATIC','LOC_TRAIT_WINGS_T_NAME',1,1,'DISTRICT_CITY_CENTER',1);
INSERT INTO Modifiers(ModifierId,ModifierType) VALUES ('WINGS_SHIFT_HAPPY','MODIFIER_SINGLE_CITY_ADJUST_CITY_GROWTH'),('WINGS_SHIFT_ECSTATIC','MODIFIER_SINGLE_CITY_ADJUST_CITY_GROWTH');
INSERT INTO ModifierArguments(ModifierId,Name,Value)
 SELECT 'WINGS_SHIFT_HAPPY','Amount',-GrowthModifier/2 FROM Happinesses WHERE HappinessType='HAPPINESS_HAPPY'
 UNION ALL SELECT 'WINGS_SHIFT_ECSTATIC','Amount',-GrowthModifier/2 FROM Happinesses WHERE HappinessType='HAPPINESS_ECSTATIC';
INSERT INTO BuildingModifiers VALUES ('BUILDING_WINGS_SHIFT_HAPPY','WINGS_SHIFT_HAPPY'),('BUILDING_WINGS_SHIFT_ECSTATIC','WINGS_SHIFT_ECSTATIC');

