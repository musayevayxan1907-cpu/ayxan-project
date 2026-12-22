"""Create the six source databases and deploy their DDL (port of scripts/deploy-all.ps1).

Per database (in deployment order):
  1. 00_create_database.sql                     -> maintenance database (postgres)
  2. models/physical/common/00_conventions.sql  -> the new database
  3. 01_lookups.sql .. 05_cdc_publication.sql   -> the new database
Stops at the first error.
"""

from __future__ import annotations

from collections.abc import Sequence

from . import db
from .config import PHYSICAL_ROOT, REPO_ROOT, SOURCE_DATABASES, Settings


def deploy(settings: Settings, only: Sequence[str] = (), recreate: bool = False, log=print) -> None:
    common = PHYSICAL_ROOT / "common" / "00_conventions.sql"
    unknown = [d for d in only if d not in SOURCE_DATABASES]
    if unknown:
        raise ValueError(f"unknown database(s): {', '.join(unknown)}")

    for name in SOURCE_DATABASES:
        if only and name not in only:
            continue
        log(f"=== {name} ===")
        folder = PHYSICAL_ROOT / name
        with db.connect(settings, "postgres") as conn:
            if recreate:
                db.run_script(conn, f"DROP DATABASE IF EXISTS {name} WITH (FORCE);", source="drop database")
            create = folder / "00_create_database.sql"
            log(f"  -> {'postgres':<8} {create.relative_to(REPO_ROOT).as_posix()}")
            db.run_file(conn, create)

        with db.connect(settings, name) as conn:
            files = [common] + sorted(p for p in folder.glob("*.sql") if p.name != "00_create_database.sql")
            for path in files:
                log(f"  -> {name:<8} {path.relative_to(REPO_ROOT).as_posix()}")
                db.run_file(conn, path)
    log("Deployment finished.")
