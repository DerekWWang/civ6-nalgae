-- Faith-purchase effects use tags independently of Units.PurchaseYield.
-- Give those effects a copy of their original eligible roster with the five packs excluded.
CREATE TEMP TABLE WingsPackPurchaseTags AS
SELECT DISTINCT a.Value AS Tag FROM ModifierArguments a JOIN Modifiers m USING (ModifierId)
 JOIN DynamicModifiers d USING (ModifierType)
 WHERE a.Name='Tag' AND d.EffectType='EFFECT_ENABLE_UNIT_FAITH_PURCHASE'
 AND EXISTS (SELECT 1 FROM TypeTags t WHERE t.Tag=a.Value AND t.Type GLOB 'UNIT_WINGS_HEISHOU_*');
INSERT INTO Tags (Tag,Vocabulary)
 SELECT 'WINGS_PURCHASE_'||s.Tag,t.Vocabulary FROM WingsPackPurchaseTags s JOIN Tags t USING (Tag);
INSERT INTO TypeTags (Type,Tag)
 SELECT t.Type,'WINGS_PURCHASE_'||s.Tag FROM WingsPackPurchaseTags s JOIN TypeTags t USING (Tag)
 WHERE t.Type NOT GLOB 'UNIT_WINGS_HEISHOU_*';
UPDATE ModifierArguments SET Value='WINGS_PURCHASE_'||Value WHERE Name='Tag' AND Value IN (SELECT Tag FROM WingsPackPurchaseTags)
 AND ModifierId IN (SELECT m.ModifierId FROM Modifiers m JOIN DynamicModifiers d USING (ModifierType) WHERE d.EffectType='EFFECT_ENABLE_UNIT_FAITH_PURCHASE');
DROP TABLE WingsPackPurchaseTags;
