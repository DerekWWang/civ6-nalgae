-- Use the same trait-scoped production lists as the native civilization AIs.
-- A K Corp Campus establishes a Home automatically, so favor its district.
CREATE TEMP TABLE WingsProductPriorities (
    Wing TEXT NOT NULL, System TEXT NOT NULL, Item TEXT NOT NULL, Value INTEGER NOT NULL DEFAULT 0,
    PRIMARY KEY (Wing, System, Item)
);
INSERT INTO WingsProductPriorities (Wing,System,Item) VALUES
    ('G','Districts','DISTRICT_CAMPUS'),
    ('G','Buildings','BUILDING_WINGS_GENETIC_RESEARCH_LAB'),
    ('H','Districts','DISTRICT_CAMPUS'),
    ('H','Buildings','BUILDING_WINGS_BOLUS_LAB'),
    ('K','Districts','DISTRICT_CAMPUS'),
    ('K','Projects','PROJECT_WINGS_REFINE_SUFFERING'),
    ('L','Buildings','BUILDING_WINGS_CONTAINMENT'),
    ('N','Buildings','BUILDING_WINGS_GRAND_MAGISIN'),
    ('N','Buildings','BUILDING_WINGS_SUICIDE_VENDING_MACHINE'),
    ('S','Buildings','BUILDING_WINGS_SEOHUN_GARDEN'),
    ('T','Buildings','BUILDING_WINGS_SYNCHRONIZATION_CLOCK'),
    ('T','Projects','PROJECT_WINGS_TT2'),
    ('T','Projects','PROJECT_WINGS_TT4'),
    ('U','Projects','PROJECT_WINGS_PROCESS_SEALIFE');
-- Native unit preferences use a desired count increment (e.g. Victoria's Military Engineer).
INSERT INTO WingsProductPriorities VALUES ('U','Units','UNIT_WINGS_FISHERMAN',1);
INSERT INTO AiListTypes (ListType)
    SELECT DISTINCT 'WingsProduct_' || Wing || '_' || System FROM WingsProductPriorities;
INSERT INTO AiLists (ListType,LeaderType,System)
    SELECT DISTINCT 'WingsProduct_' || Wing || '_' || System,'TRAIT_WINGS_' || Wing,System
    FROM WingsProductPriorities;
INSERT INTO AiFavoredItems (ListType,Item,Favored,Value)
    SELECT 'WingsProduct_' || Wing || '_' || System,Item,1,Value FROM WingsProductPriorities;
DROP TABLE WingsProductPriorities;

-- Firaxis exposes a class-wide luxury pseudo-yield. All ten Wing leaders have
-- this trait, so the preference also applies to ordinary map luxuries.
INSERT INTO AiListTypes (ListType) VALUES ('WingsProduct_Luxuries');
INSERT INTO AiLists (ListType,LeaderType,System)
    VALUES ('WingsProduct_Luxuries','TRAIT_LEADER_WINGS_OPERATIONS','PseudoYields');
INSERT INTO AiFavoredItems (ListType,Item,Value)
    VALUES ('WingsProduct_Luxuries','PSEUDOYIELD_RESOURCE_LUXURY',15);
