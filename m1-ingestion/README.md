# TP 3 – Du staging au mart

**Nom :** <VOTRE NOM>

## Source

API « Prix des carburants en France – Flux instantané – v2 » (data.economie.gouv.fr), filtrée sur l'Île-de-France (`code_region = "11"`), environ 830 stations.

```
https://data.economie.gouv.fr/api/explore/v2.1/catalog/datasets/prix-des-carburants-en-france-flux-instantane-v2/records
```

La liste des stations est sous `results`. Une station est identifiée par le champ `id`. L'API est paginée (100 stations maximum par appel) : le script suit `offset` jusqu'à la dernière page.

## Tâche 1 – Vérifier

Règles appliquées à chaque station **avant** l'entrée en staging (`verifier()` dans `ingest_carburant.py`) :

| Règle | Contrôle |
|---|---|
| R1 | `id` obligatoire et numérique |
| R2 | code postal de 5 chiffres |
| R3 | chaque prix renseigné est compris entre 0,50 et 4,00 €/L |
| R4 | chaque date de mise à jour est une date lisible, pas dans le futur |

Les stations valides vont dans `staging.carburant_raw`. Les autres vont dans `staging.carburant_rejets`, avec la raison. Rien n'est jeté.

Test avec 3 fausses stations (`py ingest_carburant.py --faux`) :

| external_id | raison |
|---|---|
| (null) | R1 id absent ou non numérique |
| 99999901 | R2 code postal invalide : 'ABC' \| R3 prix gazole hors bornes : 25.0 |
| 99999902 | R4 date gazole illisible : '15/12/2026' |

**Piège rencontré :** au premier lancement, 16 vraies stations ont été rejetées par R4 (date « dans le futur »). L'API écrit en fait l'heure de Paris avec une fausse étiquette `+00:00`. La règle lit maintenant ces heures comme des heures de Paris. Les 16 faux rejets ont été supprimés grâce à leur `run_id`.

## Tâche 2 – Ranger

- **Clé métier :** la station (`station_id`). Une station n'existe qu'une fois dans `integration.station_carburant` (contrainte `UNIQUE`).
- La transformation garde la dernière version de chaque station (`ROW_NUMBER()` sur `ingested_at`) et ne réécrit une station que si une nouvelle version est arrivée (`raw_id` différent).
- 1er lancement : 832 lignes fusionnées. 2e lancement : 0 ligne fusionnée.

## Tâche 3 – Répondre

**Question :** quel est le prix moyen du gazole par département en Île-de-France ?

Table `mart.prix_gazole_departement` : une ligne par département, avec `nb_stations` (le nombre de stations sur lesquelles la moyenne est calculée).

1er lancement : 8 lignes fusionnées. 2e lancement : 0 ligne fusionnée.

Résultat (15/12/2026) : le gazole est le moins cher en Seine-et-Marne (1,958 €, 169 stations) et le plus cher à Paris (2,202 €, 40 stations).

Les stations rejetées à la tâche 1 n'apparaissent pas : elles ne sont jamais entrées dans `carburant_raw`, donc ni dans `integration`, ni dans `mart`.

## Tout relancer, dans l'ordre

Dépôt `m1-db` (une fois) :

| Fichier | Connexion |
|---|---|
| `sql/010_staging_carburant.sql` | oracle-free-staging |
| `sql/020_grant_staging_vers_integration.sql` | oracle-free-staging |
| `sql/021_integration_station_carburant.sql` | oracle-free-integration |
| `sql/022_grant_integration_vers_mart.sql` | oracle-free-integration |
| `sql/030_mart_prix_gazole_departement.sql` | oracle-free-mart |

À chaque mise à jour :

```
py -m pip install oracledb requests python-dotenv tzdata
py ingest_carburant.py
```

Puis `transfo/transfo_staging_vers_integration.sql` (connexion integration) et `transfo/transfo_integration_vers_mart.sql` (connexion mart).
