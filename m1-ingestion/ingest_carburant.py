"""Ingestion des prix des carburants (Île-de-France) dans staging.

- fetch()    : appelle l'API, page par page, et renvoie la liste des stations
- verifier() : applique les 4 règles de qualité à une station
- store()    : insère les stations valides dans carburant_raw,
               les autres dans carburant_rejets, avec la raison

Lancement normal         : py ingest_carburant.py
Avec 3 fausses stations  : py ingest_carburant.py --faux
"""
import hashlib
import json
import os
import sys
import uuid
from datetime import datetime, timezone
from zoneinfo import ZoneInfo

import oracledb
import requests
from dotenv import load_dotenv

load_dotenv()  # lit DB_USER, DB_PASSWORD, DB_DSN dans le fichier .env

SOURCE = "prix-carburants"
URL = ("https://data.economie.gouv.fr/api/explore/v2.1/catalog/datasets/"
       "prix-des-carburants-en-france-flux-instantane-v2/records")
FILTRE = 'code_region="11"'  # Île-de-France
TAILLE_PAGE = 100            # maximum autorisé par l'API
ENDPOINT = f"{URL}?where={FILTRE}"

CARBURANTS = ["gazole", "sp95", "sp98", "e10", "e85", "gplc"]
PRIX_MIN, PRIX_MAX = 0.5, 4.0  # en euros par litre
PARIS = ZoneInfo("Europe/Paris")  # sous Windows : py -m pip install tzdata


# ---------------------------------------------------------------- API
def fetch() -> list[dict]:
    """Renvoie toutes les stations du filtre, en suivant la pagination."""
    stations = []
    offset = 0
    while True:
        params = {"where": FILTRE, "order_by": "id",
                  "limit": TAILLE_PAGE, "offset": offset}
        reponse = requests.get(URL, params=params, timeout=30)
        reponse.raise_for_status()
        page = reponse.json()["results"]  # la liste est sous "results"
        stations.extend(page)
        if len(page) < TAILLE_PAGE:  # dernière page
            return stations
        offset += TAILLE_PAGE


# ---------------------------------------------------------------- règles
def verifier(station: dict) -> list[str]:
    """Renvoie la liste des règles non respectées (vide = station valide)."""
    erreurs = []

    # Règle 1 : l'identifiant est obligatoire et numérique
    if not str(station.get("id") or "").isdigit():
        erreurs.append("R1 id absent ou non numérique")

    # Règle 2 : le code postal fait exactement 5 chiffres
    cp = str(station.get("cp") or "")
    if not (len(cp) == 5 and cp.isdigit()):
        erreurs.append(f"R2 code postal invalide : {cp!r}")

    maintenant = datetime.now(timezone.utc)
    for c in CARBURANTS:
        prix = station.get(f"{c}_prix")
        maj = station.get(f"{c}_maj")

        # Règle 3 : un prix renseigné est un nombre entre 0,50 et 4,00 €/L
        if prix is not None:
            if not isinstance(prix, (int, float)) or not PRIX_MIN <= prix <= PRIX_MAX:
                erreurs.append(f"R3 prix {c} hors bornes : {prix!r}")

        # Règle 4 : une date de mise à jour est une vraie date, pas dans le futur.
        # Attention : l'API écrit l'heure de Paris avec un faux "+00:00".
        # On lit donc l'heure telle quelle, comme une heure de Paris.
        if maj is not None:
            try:
                date = datetime.fromisoformat(str(maj)).replace(tzinfo=PARIS)
                if date > maintenant:
                    erreurs.append(f"R4 date {c} dans le futur : {maj!r}")
            except ValueError:
                erreurs.append(f"R4 date {c} illisible : {maj!r}")

    return erreurs


# ---------------------------------------------------------------- base
def empreinte(texte: str) -> str:
    return hashlib.sha256(texte.encode("utf-8")).hexdigest()


def store(stations: list[dict], run_id: str) -> dict:
    """Insère chaque station dans carburant_raw ou carburant_rejets."""
    compte = {"inserees": 0, "doublons": 0, "rejets": 0, "rejets_deja_vus": 0}
    with oracledb.connect(
        user=os.environ["DB_USER"],
        password=os.environ["DB_PASSWORD"],
        dsn=os.environ["DB_DSN"],
    ) as conn:
        cur = conn.cursor()
        for station in stations:
            raw = json.dumps(station, sort_keys=True, ensure_ascii=False)
            h = empreinte(raw)
            erreurs = verifier(station)
            try:
                if erreurs:
                    cur.execute(
                        """INSERT INTO carburant_rejets
                           (source, external_id, run_id, raison, payload, payload_hash)
                           VALUES (:1, :2, :3, :4, :5, :6)""",
                        [SOURCE, str(station.get("id") or "") or None, run_id,
                         " | ".join(erreurs)[:1000], raw, h],
                    )
                    compte["rejets"] += 1
                else:
                    cur.execute(
                        """INSERT INTO carburant_raw
                           (source, endpoint, external_id, run_id, payload, payload_hash)
                           VALUES (:1, :2, :3, :4, :5, :6)""",
                        [SOURCE, ENDPOINT, str(station["id"]), run_id, raw, h],
                    )
                    compte["inserees"] += 1
            except oracledb.IntegrityError as e:
                (err,) = e.args
                if err.code != 1:  # autre chose que ORA-00001 : on ne cache pas
                    raise
                compte["rejets_deja_vus" if erreurs else "doublons"] += 1
        conn.commit()  # un seul commit : tout ou rien
    return compte


# ---------------------------------------------------------------- fausses données
FAUSSES_STATIONS = [
    {"id": None, "cp": "75001", "gazole_prix": 1.85,
     "gazole_maj": "2026-12-15T08:00:00+00:00"},             # casse R1
    {"id": 99999901, "cp": "ABC", "gazole_prix": 25.0,
     "gazole_maj": "2026-12-15T08:00:00+00:00"},             # casse R2 et R3
    {"id": 99999902, "cp": "75002", "gazole_prix": 1.90,
     "gazole_maj": "15/12/2026"},                            # casse R4
]


if __name__ == "__main__":
    run_id = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ") + "-" + uuid.uuid4().hex[:8]
    stations = fetch()
    if "--faux" in sys.argv:
        stations += FAUSSES_STATIONS
    c = store(stations, run_id)
    print(f"run {run_id} : {len(stations)} stations reçues -> "
          f"{c['inserees']} insérées, {c['doublons']} doublons, "
          f"{c['rejets']} rejetées, {c['rejets_deja_vus']} rejets déjà connus")
