-- Transformation staging -> integration. À exécuter depuis oracle-free-integration (F5).
-- Garde la dernière version de chaque station. Relancée : 0 ligne fusionnée.
MERGE INTO station_carburant t
USING (
    SELECT * FROM (
        SELECT r.id AS raw_id,
               r.ingested_at,
               TO_NUMBER(r.external_id)                                AS station_id,
               json_value(r.payload, '$.cp')                           AS cp,
               json_value(r.payload, '$.ville')                        AS ville,
               json_value(r.payload, '$.adresse')                      AS adresse,
               json_value(r.payload, '$.code_departement')             AS code_departement,
               json_value(r.payload, '$.departement')                  AS departement,
               json_value(r.payload, '$.geom.lat' RETURNING NUMBER)    AS latitude,
               json_value(r.payload, '$.geom.lon' RETURNING NUMBER)    AS longitude,
               json_value(r.payload, '$.gazole_prix' RETURNING NUMBER) AS gazole_prix,
               TO_TIMESTAMP(SUBSTR(json_value(r.payload, '$.gazole_maj'), 1, 19), 'YYYY-MM-DD"T"HH24:MI:SS') AS gazole_maj,
               json_value(r.payload, '$.sp95_prix' RETURNING NUMBER)   AS sp95_prix,
               TO_TIMESTAMP(SUBSTR(json_value(r.payload, '$.sp95_maj'), 1, 19), 'YYYY-MM-DD"T"HH24:MI:SS') AS sp95_maj,
               json_value(r.payload, '$.sp98_prix' RETURNING NUMBER)   AS sp98_prix,
               TO_TIMESTAMP(SUBSTR(json_value(r.payload, '$.sp98_maj'), 1, 19), 'YYYY-MM-DD"T"HH24:MI:SS') AS sp98_maj,
               json_value(r.payload, '$.e10_prix' RETURNING NUMBER)    AS e10_prix,
               TO_TIMESTAMP(SUBSTR(json_value(r.payload, '$.e10_maj'), 1, 19), 'YYYY-MM-DD"T"HH24:MI:SS') AS e10_maj,
               json_value(r.payload, '$.e85_prix' RETURNING NUMBER)    AS e85_prix,
               TO_TIMESTAMP(SUBSTR(json_value(r.payload, '$.e85_maj'), 1, 19), 'YYYY-MM-DD"T"HH24:MI:SS') AS e85_maj,
               json_value(r.payload, '$.gplc_prix' RETURNING NUMBER)   AS gplc_prix,
               TO_TIMESTAMP(SUBSTR(json_value(r.payload, '$.gplc_maj'), 1, 19), 'YYYY-MM-DD"T"HH24:MI:SS') AS gplc_maj,
               ROW_NUMBER() OVER (PARTITION BY r.external_id
                                  ORDER BY r.ingested_at DESC, r.id DESC) AS rn
        FROM staging.carburant_raw r
    )
    WHERE rn = 1          -- la dernière version de chaque station
) s
ON (t.station_id = s.station_id)
WHEN MATCHED THEN UPDATE SET
    t.cp = s.cp, t.ville = s.ville, t.adresse = s.adresse,
    t.code_departement = s.code_departement, t.departement = s.departement,
    t.latitude = s.latitude, t.longitude = s.longitude,
    t.gazole_prix = s.gazole_prix, t.gazole_maj = s.gazole_maj,
    t.sp95_prix = s.sp95_prix,     t.sp95_maj = s.sp95_maj,
    t.sp98_prix = s.sp98_prix,     t.sp98_maj = s.sp98_maj,
    t.e10_prix = s.e10_prix,       t.e10_maj = s.e10_maj,
    t.e85_prix = s.e85_prix,       t.e85_maj = s.e85_maj,
    t.gplc_prix = s.gplc_prix,     t.gplc_maj = s.gplc_maj,
    t.raw_id = s.raw_id, t.ingested_at = s.ingested_at, t.loaded_at = SYSTIMESTAMP
    WHERE t.raw_id <> s.raw_id   -- on ne réécrit que si une nouvelle version est arrivée
WHEN NOT MATCHED THEN INSERT (
    station_id, cp, ville, adresse, code_departement, departement, latitude, longitude,
    gazole_prix, gazole_maj, sp95_prix, sp95_maj, sp98_prix, sp98_maj,
    e10_prix, e10_maj, e85_prix, e85_maj, gplc_prix, gplc_maj, raw_id, ingested_at)
VALUES (
    s.station_id, s.cp, s.ville, s.adresse, s.code_departement, s.departement, s.latitude, s.longitude,
    s.gazole_prix, s.gazole_maj, s.sp95_prix, s.sp95_maj, s.sp98_prix, s.sp98_maj,
    s.e10_prix, s.e10_maj, s.e85_prix, s.e85_maj, s.gplc_prix, s.gplc_maj, s.raw_id, s.ingested_at);

COMMIT;
