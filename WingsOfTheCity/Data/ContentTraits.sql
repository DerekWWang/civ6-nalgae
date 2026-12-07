-- Firaxis displays a civilization ability when its trait is separate from the
-- traits granting units and buildings. This keeps all eight abilities visible.
CREATE TEMP TABLE WingsContentTraits AS
 SELECT CivilizationType, TraitType AS Ability, TraitType || '_CONTENT' AS Content
 FROM CivilizationTraits WHERE CivilizationType LIKE 'CIVILIZATION_WINGS_%'
 AND TraitType = 'TRAIT_WINGS_' || substr(CivilizationType,-1);
INSERT INTO Types(Type,Kind) SELECT Content,'KIND_TRAIT' FROM WingsContentTraits;
INSERT INTO Traits(TraitType,Name,Description)
 SELECT c.Content,t.Name,t.Description FROM WingsContentTraits c JOIN Traits t ON t.TraitType=c.Ability;
INSERT INTO CivilizationTraits(CivilizationType,TraitType)
 SELECT CivilizationType,Content FROM WingsContentTraits;
UPDATE Units SET TraitType=TraitType||'_CONTENT' WHERE TraitType IN (SELECT Ability FROM WingsContentTraits);
UPDATE Buildings SET TraitType=TraitType||'_CONTENT' WHERE TraitType IN (SELECT Ability FROM WingsContentTraits);
DROP TABLE WingsContentTraits;

-- Assign equipment after every Wing's units, including all infantry replacement slots, exist.
INSERT INTO TypeTags(Type,Tag)
 SELECT UnitType,'CLASS_WINGS_ERA_EQUIPMENT' FROM Units
 WHERE UnitType IN ('UNIT_WINGS_GENETIC_SOLDIER','UNIT_WINGS_EXCISION_STAFF','UNIT_WINGS_INQUISITOR')
 OR UnitType GLOB 'UNIT_WINGS_HEISHOU_*' OR UnitType GLOB 'UNIT_WINGS_RABBIT*';

-- Single-slot troops keep their veterans but charge a contemporary recruitment
-- price. Rabbit slots already inherit the price of each native infantry unit.
UPDATE Units SET CostProgressionModel='COST_PROGRESSION_GAME_PROGRESS', CostProgressionParam1=400
 WHERE UnitType IN (SELECT Type FROM TypeTags WHERE Tag='CLASS_WINGS_ERA_EQUIPMENT')
 AND UnitType NOT GLOB 'UNIT_WINGS_RABBIT*';

-- The tech tree has no Projects.TraitType. Expose the actual gameplay grants
-- to its unlock filter, including the inverse G Corp rule for Manhattan and Ivy.
CREATE TABLE WingsProjectOwners (
 ProjectType TEXT PRIMARY KEY REFERENCES Projects(ProjectType),
 TraitType TEXT NOT NULL REFERENCES Traits(TraitType),
 Inverse INTEGER NOT NULL DEFAULT 0
);
INSERT INTO WingsProjectOwners(ProjectType,TraitType)
 SELECT a.Value,t.TraitType FROM TraitModifiers t JOIN Modifiers m USING (ModifierId)
 JOIN ModifierArguments a USING (ModifierId)
 JOIN DynamicModifiers d ON d.ModifierType=m.ModifierType
 WHERE d.EffectType='EFFECT_ADD_PLAYER_PROJECT_AVAILABILITY' AND a.Name='ProjectType'
 AND t.TraitType GLOB 'TRAIT_WINGS_?' AND a.Value GLOB 'PROJECT_WINGS_*';
INSERT INTO WingsProjectOwners VALUES
 ('PROJECT_MANHATTAN_PROJECT','TRAIT_WINGS_G',1),('PROJECT_OPERATION_IVY','TRAIT_WINGS_G',1);
INSERT OR IGNORE INTO Projects_XP1(ProjectType,UnlocksFromEffect)
 SELECT ProjectType,1 FROM WingsProjectOwners;
UPDATE Projects_XP1 SET UnlocksFromEffect=1 WHERE ProjectType IN (SELECT ProjectType FROM WingsProjectOwners);
