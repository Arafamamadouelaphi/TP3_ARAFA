-- À exécuter depuis oracle-free-integration (F5)
CREATE TABLE station_carburant (
    station_id        NUMBER(10)    NOT NULL,
    cp                VARCHAR2(5)   NOT NULL,
    ville             VARCHAR2(200),
    adresse           VARCHAR2(500),
    code_departement  VARCHAR2(3),
    departement       VARCHAR2(100),
    latitude          NUMBER(10,6),
    longitude         NUMBER(10,6),
    gazole_prix       NUMBER(5,3),  gazole_maj  TIMESTAMP,
    sp95_prix         NUMBER(5,3),  sp95_maj    TIMESTAMP,
    sp98_prix         NUMBER(5,3),  sp98_maj    TIMESTAMP,
    e10_prix          NUMBER(5,3),  e10_maj     TIMESTAMP,
    e85_prix          NUMBER(5,3),  e85_maj     TIMESTAMP,
    gplc_prix         NUMBER(5,3),  gplc_maj    TIMESTAMP,
    raw_id            NUMBER        NOT NULL,
    ingested_at       TIMESTAMP WITH TIME ZONE NOT NULL,
    loaded_at         TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT uq_station_carburant UNIQUE (station_id)
);

COMMENT ON TABLE  station_carburant            IS 'Integration : une ligne par station, dernière version connue';
COMMENT ON COLUMN station_carburant.station_id IS 'Clé métier : identifiant de la station dans l''API';
COMMENT ON COLUMN station_carburant.gazole_maj IS 'Date de mise à jour du prix, heure de Paris';
COMMENT ON COLUMN station_carburant.raw_id     IS 'Ligne de staging.carburant_raw d''où vient cette version';
