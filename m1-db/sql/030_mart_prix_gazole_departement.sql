-- À exécuter depuis oracle-free-mart (F5)
CREATE TABLE prix_gazole_departement (
    code_departement  VARCHAR2(3)   NOT NULL,
    departement       VARCHAR2(100),
    prix_moyen        NUMBER(5,3)   NOT NULL,
    prix_min          NUMBER(5,3)   NOT NULL,
    prix_max          NUMBER(5,3)   NOT NULL,
    nb_stations       NUMBER        NOT NULL,
    calcule_at        TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT uq_prix_gazole_dep UNIQUE (code_departement)
);

COMMENT ON TABLE  prix_gazole_departement             IS 'Mart : prix moyen du gazole par département (Île-de-France)';
COMMENT ON COLUMN prix_gazole_departement.nb_stations IS 'Nombre de stations sur lesquelles la moyenne est calculée';
