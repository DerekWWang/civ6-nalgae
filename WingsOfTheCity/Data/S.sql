-- Salypippyeo duplicates the integral yields on a bonus-resource tile. Civ VI
-- credits the increased yields through its normal citizen assignment system.
INSERT INTO Types(Type,Kind) VALUES
 ('RESOURCE_WINGS_AGRO_PRODUCT','KIND_RESOURCE'), ('BUILDING_WINGS_SEOHUN_GARDEN','KIND_BUILDING'),
 ('POLICY_WINGS_BRAND_OF_NOBI','KIND_POLICY'),
 ('MODIFIER_WINGS_CLOUDBLADE_WOUNDS','KIND_MODIFIER');
INSERT INTO Resources(ResourceType,Name,ResourceClassType,Frequency) VALUES
 ('RESOURCE_WINGS_AGRO_PRODUCT','LOC_RESOURCE_WINGS_AGRO_PRODUCT_NAME','RESOURCECLASS_STRATEGIC',0);
INSERT INTO Resource_Consumption(ResourceType,Accumulate,StockpileCap) VALUES ('RESOURCE_WINGS_AGRO_PRODUCT',1,60);
INSERT INTO Buildings(BuildingType,Name,Description,TraitType,PrereqCivic,PrereqDistrict,Cost,Maintenance,PurchaseYield,AdvisorType)
 VALUES ('BUILDING_WINGS_SEOHUN_GARDEN','LOC_BUILDING_WINGS_SEOHUN_GARDEN_NAME','LOC_BUILDING_WINGS_SEOHUN_GARDEN_DESCRIPTION',
 'TRAIT_WINGS_S','CIVIC_FEUDALISM','DISTRICT_CITY_CENTER',135,1,'YIELD_GOLD','ADVISOR_GENERIC');

CREATE TEMP TABLE WingsSPlot AS WITH RECURSIVE bits(n) AS (VALUES(1) UNION ALL SELECT n*2 FROM bits WHERE n<128)
 SELECT YieldType,n,'WINGS_S_'||YieldType||'_'||n AS id FROM Yields,bits;
INSERT INTO Requirements(RequirementId,RequirementType) SELECT id,'REQUIREMENT_PLOT_PROPERTY_MATCHES' FROM WingsSPlot;
INSERT INTO RequirementArguments(RequirementId,Name,Value) SELECT id,'PropertyName',id FROM WingsSPlot
 UNION ALL SELECT id,'PropertyMinimum',1 FROM WingsSPlot;
INSERT INTO Requirements(RequirementId,RequirementType) VALUES ('WINGS_S_BONUS','REQUIREMENT_PLOT_RESOURCE_CLASS_TYPE_MATCHES');
INSERT INTO RequirementArguments(RequirementId,Name,Value) VALUES ('WINGS_S_BONUS','ResourceClassType','RESOURCECLASS_BONUS');
INSERT INTO RequirementSets SELECT id,'REQUIREMENTSET_TEST_ALL' FROM WingsSPlot;
INSERT INTO RequirementSetRequirements SELECT id,id FROM WingsSPlot UNION ALL SELECT id,'WINGS_S_BONUS' FROM WingsSPlot;
INSERT INTO Modifiers(ModifierId,ModifierType,SubjectRequirementSetId)
 SELECT id,'MODIFIER_PLAYER_ADJUST_PLOT_YIELD',id FROM WingsSPlot;
INSERT INTO ModifierArguments(ModifierId,Name,Value) SELECT id,'YieldType',YieldType FROM WingsSPlot UNION ALL SELECT id,'Amount',n FROM WingsSPlot;
INSERT INTO TraitModifiers SELECT 'TRAIT_WINGS_S',id FROM WingsSPlot;
DROP TABLE WingsSPlot;

-- Keep the native wildcard policy type, also used by the civics tree and
-- government lens. The first wildcard is reserved by the government rules.
INSERT INTO Policies(PolicyType,Name,Description,GovernmentSlotType,ExplicitUnlock) VALUES
 ('POLICY_WINGS_BRAND_OF_NOBI','LOC_POLICY_WINGS_BRAND_OF_NOBI_NAME','LOC_POLICY_WINGS_BRAND_OF_NOBI_DESCRIPTION','SLOT_WILDCARD',1);
INSERT INTO Types(Type,Kind) VALUES ('BUILDING_WINGS_S_NOBI_SEAT','KIND_BUILDING');
INSERT INTO Buildings(BuildingType,Name,PrereqDistrict,Cost,InternalOnly,MustPurchase) VALUES
 ('BUILDING_WINGS_S_NOBI_SEAT','LOC_POLICY_WINGS_BRAND_OF_NOBI_NAME','DISTRICT_CITY_CENTER',1,1,1);
INSERT INTO BuildingModifiers VALUES ('BUILDING_WINGS_S_NOBI_SEAT','FORBIDDEN_CITY_WILDCARD_GOVERNMENT_SLOT');
-- The Brand's compulsory effects apply even while the human or AI is filling an empty government.
CREATE TEMP TABLE WingsSBrand(y TEXT,amount INTEGER);
INSERT INTO WingsSBrand VALUES ('YIELD_SCIENCE',-15),('YIELD_CULTURE',-15),('YIELD_PRODUCTION',10);
INSERT INTO Modifiers(ModifierId,ModifierType) SELECT 'WINGS_S_NOBI_'||y,'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER' FROM WingsSBrand;
INSERT INTO ModifierArguments(ModifierId,Name,Value) SELECT 'WINGS_S_NOBI_'||y,'YieldType',y FROM WingsSBrand UNION ALL SELECT 'WINGS_S_NOBI_'||y,'Amount',amount FROM WingsSBrand;
INSERT INTO TraitModifiers SELECT 'TRAIT_WINGS_S','WINGS_S_NOBI_'||y FROM WingsSBrand;
DROP TABLE WingsSBrand;
-- Big Ben's native building modifier grants a real economic slot. Maintain
-- one invisible charter in the current capital per researched Tier 3 civic.
CREATE TEMP TABLE WingsSMonarchy AS SELECT 'BUILDING_WINGS_S_'||GovernmentType AS id FROM Governments WHERE Tier='Tier3' AND PrereqCivic IS NOT NULL;
INSERT INTO Types(Type,Kind) SELECT id,'KIND_BUILDING' FROM WingsSMonarchy;
INSERT INTO Buildings(BuildingType,Name,PrereqDistrict,Cost,InternalOnly,MustPurchase)
 SELECT id,'LOC_WINGS_S_MONARCHY_CHARTER','DISTRICT_CITY_CENTER',1,1,1 FROM WingsSMonarchy;
INSERT INTO Modifiers(ModifierId,ModifierType) SELECT id||'_SLOT','MODIFIER_PLAYER_CULTURE_ADJUST_GOVERNMENT_SLOTS_MODIFIER' FROM WingsSMonarchy;
INSERT INTO ModifierArguments(ModifierId,Name,Value) SELECT id||'_SLOT','GovernmentSlotType','SLOT_ECONOMIC' FROM WingsSMonarchy;
INSERT INTO BuildingModifiers SELECT id,id||'_SLOT' FROM WingsSMonarchy;
DROP TABLE WingsSMonarchy;

-- Native AI has no script setter to force a particular card into a slot.
-- Give the AI the same number of flexible slots by reserving one with the
-- World Ideology effect. Exactly one government marker can be active.
INSERT INTO Types(Type,Kind) VALUES ('MODIFIER_WINGS_S_AI_RESERVE','KIND_MODIFIER');
INSERT INTO DynamicModifiers VALUES ('MODIFIER_WINGS_S_AI_RESERVE','COLLECTION_OWNER','EFFECT_ADJUST_GOVERNMENT_SLOTS');
CREATE TEMP TABLE WingsSAIGov AS SELECT GovernmentType,'BUILDING_WINGS_S_AI_'||GovernmentType AS marker,
 'WINGS_S_AI_'||GovernmentType AS id FROM Governments WHERE Tier IS NULL OR Tier IN ('Tier1','Tier2');
INSERT INTO Types(Type,Kind) SELECT marker,'KIND_BUILDING' FROM WingsSAIGov;
INSERT INTO Buildings(BuildingType,Name,PrereqDistrict,Cost,InternalOnly,MustPurchase)
 SELECT marker,'LOC_POLICY_WINGS_BRAND_OF_NOBI_NAME','DISTRICT_CITY_CENTER',1,1,1 FROM WingsSAIGov;
INSERT INTO Requirements(RequirementId,RequirementType) SELECT id,'REQUIREMENT_PLAYER_HAS_BUILDING' FROM WingsSAIGov;
INSERT INTO RequirementArguments(RequirementId,Name,Value) SELECT id,'BuildingType',marker FROM WingsSAIGov;
INSERT INTO RequirementSets SELECT id,'REQUIREMENTSET_TEST_ALL' FROM WingsSAIGov;
INSERT INTO RequirementSetRequirements SELECT id,id FROM WingsSAIGov;
INSERT INTO Modifiers(ModifierId,ModifierType,OwnerRequirementSetId) SELECT id,'MODIFIER_WINGS_S_AI_RESERVE',id FROM WingsSAIGov;
INSERT INTO ModifierArguments(ModifierId,Name,Value) SELECT id,'GovernmentSlotType','SLOT_WILDCARD' FROM WingsSAIGov
 UNION ALL SELECT id,'GovernmentType',GovernmentType FROM WingsSAIGov UNION ALL SELECT id,'Amount',-1 FROM WingsSAIGov;
INSERT INTO TraitModifiers SELECT 'TRAIT_WINGS_S',id FROM WingsSAIGov;
DROP TABLE WingsSAIGov;

-- Native build charges are distinct from the action-charge counter on heroes.
-- Binary deductions stack with the city's original extra charges and survive capture.
CREATE TEMP TABLE WingsSCharge(n INTEGER PRIMARY KEY);
INSERT INTO WingsSCharge VALUES (1),(2),(4),(8),(16),(32),(64),(128);
INSERT INTO Types(Type,Kind) SELECT 'ABILITY_WINGS_PLANT_'||n,'KIND_ABILITY' FROM WingsSCharge;
INSERT INTO UnitAbilities(UnitAbilityType,Name,Description,Inactive,Permanent)
 SELECT 'ABILITY_WINGS_PLANT_'||n,'LOC_WINGS_S_PLANT_NAME','LOC_WINGS_S_PLANT_DESCRIPTION',1,0 FROM WingsSCharge;
INSERT INTO TypeTags SELECT 'ABILITY_WINGS_PLANT_'||n,'CLASS_BUILDER' FROM WingsSCharge;
INSERT INTO Modifiers(ModifierId,ModifierType) SELECT 'WINGS_S_PLANT_'||n,'MODIFIER_UNIT_ADJUST_BUILDER_CHARGES' FROM WingsSCharge;
INSERT INTO ModifierArguments(ModifierId,Name,Value) SELECT 'WINGS_S_PLANT_'||n,'Amount',-2*n FROM WingsSCharge;
INSERT INTO UnitAbilityModifiers SELECT 'ABILITY_WINGS_PLANT_'||n,'WINGS_S_PLANT_'||n FROM WingsSCharge;
DROP TABLE WingsSCharge;

CREATE TEMP TABLE WingsSUnits(id TEXT PRIMARY KEY,base TEXT,pct INTEGER,class TEXT);
INSERT INTO WingsSUnits VALUES
 ('UNIT_WINGS_CLOUDBLADE','UNIT_SWORDSMAN',125,'CLASS_WINGS_CLOUDBLADE'),
 ('UNIT_WINGS_DUJEONG_BRIGANDINE','UNIT_TANK',115,'CLASS_WINGS_BRIGANDINE'),
 ('UNIT_WINGS_DUJEONG_BRIGANDINE_MODERN','UNIT_MODERN_ARMOR',115,'CLASS_WINGS_BRIGANDINE');
INSERT INTO Types(Type,Kind) SELECT id,'KIND_UNIT' FROM WingsSUnits;
INSERT INTO Units(UnitType,Name,Description,TraitType,Domain,FormationClass,PromotionClass,BaseSightRange,
 BaseMoves,Combat,Range,Cost,CanCapture,ZoneOfControl,StrategicResource,Maintenance,PurchaseYield,PrereqTech,
 MandatoryObsoleteTech,AdvisorType,CostProgressionModel,CostProgressionParam1)
 SELECT id,'LOC_'||id||'_NAME','LOC_'||class||'_DESCRIPTION','TRAIT_WINGS_S',Domain,FormationClass,PromotionClass,BaseSightRange,
 BaseMoves,CAST(ROUND(Combat*pct/100.0) AS INTEGER),Range,Cost,CanCapture,ZoneOfControl,StrategicResource,Maintenance,PurchaseYield,PrereqTech,
 CASE WHEN base='UNIT_SWORDSMAN' THEN NULL ELSE MandatoryObsoleteTech END,AdvisorType,
 CASE WHEN base='UNIT_SWORDSMAN' THEN 'COST_PROGRESSION_GAME_PROGRESS' ELSE CostProgressionModel END,
 CASE WHEN base='UNIT_SWORDSMAN' THEN 400 ELSE CostProgressionParam1 END FROM WingsSUnits JOIN Units ON UnitType=base;
INSERT INTO UnitReplaces SELECT id,base FROM WingsSUnits;
INSERT INTO UnitAiInfos SELECT id,AiType FROM WingsSUnits JOIN UnitAiInfos ON UnitType=base;
INSERT INTO TypeTags SELECT id,Tag FROM WingsSUnits JOIN TypeTags ON Type=base;
INSERT INTO UnitUpgrades SELECT id,UpgradeUnit FROM WingsSUnits JOIN UnitUpgrades ON Unit=base WHERE base<>'UNIT_SWORDSMAN';
INSERT INTO Units_XP2(UnitType,ResourceMaintenanceAmount,ResourceCost,ResourceMaintenanceType)
 SELECT id,ResourceMaintenanceAmount,ResourceCost,ResourceMaintenanceType FROM WingsSUnits JOIN Units_XP2 ON UnitType=base;
INSERT INTO Tags SELECT DISTINCT class,'ABILITY_CLASS' FROM WingsSUnits;
INSERT INTO TypeTags SELECT id,class FROM WingsSUnits;
DROP TABLE WingsSUnits;

INSERT INTO DynamicModifiers VALUES ('MODIFIER_WINGS_CLOUDBLADE_WOUNDS','COLLECTION_OWNER','EFFECT_ADJUST_UNIT_STRENGTH_REDUCTION_FOR_DAMAGE_MODIFIER');
INSERT INTO Types(Type,Kind) VALUES ('ABILITY_WINGS_CLOUDBLADE_HOME','KIND_ABILITY'),('ABILITY_WINGS_BRIGANDINE_GLIDE','KIND_ABILITY');
INSERT INTO UnitAbilities(UnitAbilityType,Name,Description) VALUES
 ('ABILITY_WINGS_CLOUDBLADE_HOME','LOC_ABILITY_WINGS_CLOUDBLADE_HOME_NAME','LOC_ABILITY_WINGS_CLOUDBLADE_HOME_DESCRIPTION'),
 ('ABILITY_WINGS_BRIGANDINE_GLIDE','LOC_ABILITY_WINGS_BRIGANDINE_GLIDE_NAME','LOC_ABILITY_WINGS_BRIGANDINE_GLIDE_DESCRIPTION');
INSERT INTO TypeTags VALUES ('ABILITY_WINGS_CLOUDBLADE_HOME','CLASS_WINGS_CLOUDBLADE'),('ABILITY_WINGS_BRIGANDINE_GLIDE','CLASS_WINGS_BRIGANDINE');
INSERT INTO Modifiers(ModifierId,ModifierType,SubjectRequirementSetId) VALUES ('WINGS_S_WOUNDS','MODIFIER_WINGS_CLOUDBLADE_WOUNDS','REQSET_WINGS_DEFEND_LAND');
INSERT INTO ModifierArguments(ModifierId,Name,Value) VALUES ('WINGS_S_WOUNDS','Amount',50);
INSERT INTO UnitAbilityModifiers VALUES ('ABILITY_WINGS_CLOUDBLADE_HOME','WINGS_S_WOUNDS');
-- Gliding is the unit's movement animation. Keep the donor tank's terrain costs.

-- Each model uses a single equipment tier, selected on recruitment and era changes.
-- An older melee opponent faces the Cloudblade strength of its own era, minus
-- one additional strength per subsequent era. Ancient opponents start with
-- the Classical benchmark because Cloudblades first enter service then.
CREATE TEMP TABLE WingsSTiers(n INTEGER PRIMARY KEY,era TEXT,base TEXT,pct INTEGER);
INSERT INTO WingsSTiers VALUES
 (0,'ERA_ANCIENT','UNIT_SWORDSMAN',125),(1,'ERA_CLASSICAL','UNIT_SWORDSMAN',125),
 (2,'ERA_MEDIEVAL','UNIT_MAN_AT_ARMS',120),(3,'ERA_RENAISSANCE','UNIT_MUSKETMAN',115),
 (4,'ERA_INDUSTRIAL','UNIT_LINE_INFANTRY',110),(5,'ERA_MODERN','UNIT_INFANTRY',105),
 (6,'ERA_ATOMIC','UNIT_INFANTRY',105),(7,'ERA_INFORMATION','UNIT_MECHANIZED_INFANTRY',100),
 (8,'ERA_FUTURE','UNIT_MECHANIZED_INFANTRY',100);
CREATE TEMP TABLE WingsSStrength AS SELECT n,era,CAST(ROUND(Combat*pct/100.0) AS INTEGER) AS power,
 'ABILITY_WINGS_CLOUD_'||n AS ability,'WINGS_S_EQUIPMENT_'||n AS modifier,'CLASS_WINGS_S_MELEE_'||n AS tag
 FROM WingsSTiers JOIN Units ON UnitType=base;
INSERT INTO Types(Type,Kind) SELECT ability,'KIND_ABILITY' FROM WingsSStrength;
INSERT INTO UnitAbilities(UnitAbilityType,Name,Description,Inactive,Permanent)
 SELECT ability,'LOC_WINGS_S_REFIT_NAME','LOC_CLASS_WINGS_CLOUDBLADE_DESCRIPTION',1,0 FROM WingsSStrength;
INSERT INTO TypeTags SELECT ability,'CLASS_WINGS_CLOUDBLADE' FROM WingsSStrength;
INSERT INTO Modifiers(ModifierId,ModifierType) SELECT modifier,'MODIFIER_UNIT_ADJUST_BASE_COMBAT_STRENGTH' FROM WingsSStrength;
INSERT INTO ModifierArguments(ModifierId,Name,Value) SELECT modifier,'Amount',power-(SELECT Combat FROM Units WHERE UnitType='UNIT_WINGS_CLOUDBLADE') FROM WingsSStrength;
INSERT INTO UnitAbilityModifiers SELECT ability,modifier FROM WingsSStrength;
INSERT INTO Tags SELECT tag,'ABILITY_CLASS' FROM WingsSStrength;
INSERT INTO TypeTags SELECT u.UnitType,s.tag FROM Units u
 JOIN TypeTags native ON native.Type=u.UnitType AND native.Tag='CLASS_MELEE'
 LEFT JOIN Technologies t ON t.TechnologyType=u.PrereqTech LEFT JOIN Civics c ON c.CivicType=u.PrereqCivic
 JOIN WingsSStrength s ON s.era=COALESCE(t.EraType,c.EraType,'ERA_ANCIENT')
 WHERE u.UnitType<>'UNIT_WINGS_CLOUDBLADE';
-- A Cloudblade is itself refitted, so mirror duels use their effective equipment.
INSERT INTO Requirements(RequirementId,RequirementType) SELECT tag,'REQUIREMENT_OPPONENT_UNIT_TAG_MATCHES' FROM WingsSStrength;
INSERT INTO RequirementArguments(RequirementId,Name,Value) SELECT tag,'Tag',tag FROM WingsSStrength;
INSERT INTO RequirementSets SELECT tag,'REQUIREMENTSET_TEST_ALL' FROM WingsSStrength;
INSERT INTO RequirementSetRequirements SELECT tag,tag FROM WingsSStrength;
CREATE TEMP TABLE WingsSEarlier AS SELECT a.ability,a.modifier||'_VS_'||b.n AS id,b.tag,
 b.power-a.power-(a.n-MAX(1,b.n)) AS delta FROM WingsSStrength a JOIN WingsSStrength b ON b.n<a.n;
INSERT INTO Modifiers(ModifierId,ModifierType,SubjectRequirementSetId) SELECT id,'MODIFIER_UNIT_ADJUST_COMBAT_STRENGTH',tag FROM WingsSEarlier;
INSERT INTO ModifierArguments(ModifierId,Name,Value) SELECT id,'Amount',delta FROM WingsSEarlier;
INSERT INTO UnitAbilityModifiers SELECT ability,id FROM WingsSEarlier;
INSERT INTO ModifierStrings(ModifierId,Context,Text) SELECT id,'Preview','LOC_WINGS_S_EARLIER_MELEE' FROM WingsSEarlier;
DROP TABLE WingsSEarlier;
DROP TABLE WingsSStrength;
DROP TABLE WingsSTiers;

INSERT INTO Types(Type,Kind) VALUES ('ABILITY_WINGS_BRIGANDINE_REFIT','KIND_ABILITY');
INSERT INTO Tags VALUES ('CLASS_WINGS_BRIGANDINE_TANK','ABILITY_CLASS');
INSERT INTO UnitAbilities(UnitAbilityType,Name,Description,Inactive,Permanent) VALUES
 ('ABILITY_WINGS_BRIGANDINE_REFIT','LOC_WINGS_S_REFIT_NAME','LOC_CLASS_WINGS_BRIGANDINE_DESCRIPTION',1,0);
INSERT INTO TypeTags VALUES ('UNIT_WINGS_DUJEONG_BRIGANDINE','CLASS_WINGS_BRIGANDINE_TANK'),
 ('ABILITY_WINGS_BRIGANDINE_REFIT','CLASS_WINGS_BRIGANDINE_TANK');
INSERT INTO Modifiers(ModifierId,ModifierType) VALUES ('WINGS_S_ARMOR_REFIT','MODIFIER_UNIT_ADJUST_BASE_COMBAT_STRENGTH');
INSERT INTO ModifierArguments(ModifierId,Name,Value) SELECT 'WINGS_S_ARMOR_REFIT','Amount',modern.Combat-tank.Combat FROM Units modern,Units tank
 WHERE modern.UnitType='UNIT_WINGS_DUJEONG_BRIGANDINE_MODERN' AND tank.UnitType='UNIT_WINGS_DUJEONG_BRIGANDINE';
INSERT INTO UnitAbilityModifiers VALUES ('ABILITY_WINGS_BRIGANDINE_REFIT','WINGS_S_ARMOR_REFIT');
