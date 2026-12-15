-- TP3 : tables staging pour les prix des carburants.
-- À exécuter depuis la connexion oracle-free-staging.

-- 1. Les stations valides, brutes, telles que l'API les renvoie
CREATE TABLE carburant_raw (
    id            NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source        VARCHAR2(100) NOT NULL,
    endpoint      VARCHAR2(500) NOT NULL,
    external_id   VARCHAR2(200) NOT NULL,
    ingested_at   TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
    run_id        VARCHAR2(100) NOT NULL,
    payload       JSON NOT NULL,
    payload_hash  VARCHAR2(64) NOT NULL,
    CONSTRAINT uq_carburant_raw UNIQUE (source, external_id, payload_hash)
);

COMMENT ON TABLE  carburant_raw              IS 'Staging : stations carburant brutes, une ligne par station et par contenu différent';
COMMENT ON COLUMN carburant_raw.source       IS 'Nom de l''API : prix-carburants';
COMMENT ON COLUMN carburant_raw.endpoint     IS 'URL appelée';
COMMENT ON COLUMN carburant_raw.external_id  IS 'Identifiant de la station dans l''API (champ id)';
COMMENT ON COLUMN carburant_raw.ingested_at  IS 'Date d''arrivée, remplie par la base';
COMMENT ON COLUMN carburant_raw.run_id       IS 'Identifiant de l''exécution du script';
COMMENT ON COLUMN carburant_raw.payload      IS 'Station telle que l''API l''a renvoyée';
COMMENT ON COLUMN carburant_raw.payload_hash IS 'SHA-256 du payload, contre les doublons';

-- 2. Les stations qui ne passent pas les règles : on ne jette rien
CREATE TABLE carburant_rejets (
    id            NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source        VARCHAR2(100) NOT NULL,
    external_id   VARCHAR2(200),
    rejected_at   TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
    run_id        VARCHAR2(100) NOT NULL,
    raison        VARCHAR2(1000) NOT NULL,
    payload       CLOB NOT NULL,
    payload_hash  VARCHAR2(64) NOT NULL,
    CONSTRAINT uq_carburant_rejets UNIQUE (source, payload_hash)
);

COMMENT ON TABLE  carburant_rejets              IS 'Staging : stations refusées par les règles de qualité, avec la raison';
COMMENT ON COLUMN carburant_rejets.external_id  IS 'Identifiant de la station, peut être vide (c''est parfois la raison du rejet)';
COMMENT ON COLUMN carburant_rejets.raison       IS 'Règle(s) non respectée(s)';
COMMENT ON COLUMN carburant_rejets.payload      IS 'Station telle que reçue, en texte (même si elle est mal formée)';
COMMENT ON COLUMN carburant_rejets.payload_hash IS 'SHA-256 du payload : un même rejet n''est enregistré qu''une fois';
