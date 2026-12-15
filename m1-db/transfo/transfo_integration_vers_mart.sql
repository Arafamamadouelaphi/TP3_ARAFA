-- Transformation integration -> mart. À exécuter depuis oracle-free-mart (F5).
-- Relancée : 0 ligne fusionnée.
MERGE INTO prix_gazole_departement t
USING (
    SELECT code_departement,
           MAX(departement)           AS departement,
           ROUND(AVG(gazole_prix), 3) AS prix_moyen,
           MIN(gazole_prix)           AS prix_min,
           MAX(gazole_prix)           AS prix_max,
           COUNT(*)                   AS nb_stations
    FROM integration.station_carburant
    WHERE gazole_prix IS NOT NULL       -- seules les stations qui vendent du gazole
    GROUP BY code_departement
) s
ON (t.code_departement = s.code_departement)
WHEN MATCHED THEN UPDATE SET
    t.departement = s.departement, t.prix_moyen = s.prix_moyen,
    t.prix_min = s.prix_min, t.prix_max = s.prix_max,
    t.nb_stations = s.nb_stations, t.calcule_at = SYSTIMESTAMP
    WHERE t.prix_moyen <> s.prix_moyen OR t.prix_min <> s.prix_min
       OR t.prix_max <> s.prix_max OR t.nb_stations <> s.nb_stations
WHEN NOT MATCHED THEN INSERT
    (code_departement, departement, prix_moyen, prix_min, prix_max, nb_stations)
VALUES
    (s.code_departement, s.departement, s.prix_moyen, s.prix_min, s.prix_max, s.nb_stations);

COMMIT;
