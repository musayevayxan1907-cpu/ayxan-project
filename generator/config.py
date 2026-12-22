"""Project paths, the list of source databases and connection settings (.env aware)."""

from __future__ import annotations

import os
import re
from dataclasses import dataclass
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
PHYSICAL_ROOT = REPO_ROOT / "models" / "physical"
LOGICAL_ROOT = REPO_ROOT / "models" / "logical"
DICTIONARY_ROOT = REPO_ROOT / "dictionary"
MAPPING_ROOT = REPO_ROOT / "mapping"
SOURCE_ROOT = REPO_ROOT / "source"
TESTS_ROOT = REPO_ROOT / "tests"

# Source databases in deployment order; DDL folder = models/physical/<db>
SOURCE_DATABASES: list[str] = ["mdm_db", "crm_db", "cbs_db", "pay_db", "los_db", "chn_db"]

SYSTEM_OF = {"mdm_db": "mdm", "crm_db": "crm", "cbs_db": "cbs", "pay_db": "pay", "los_db": "los", "chn_db": "chn"}
SYSTEM_NAME = {
    "mdm_db": "Reference / MDM",
    "crm_db": "CRM / KYC Onboarding",
    "cbs_db": "Core Banking (CIF + deposits)",
    "pay_db": "Payments & Cards",
    "los_db": "Loan Origination & Servicing",
    "chn_db": "Digital & Branch Channels",
}

_ENV_LINE = re.compile(r"^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*?)\s*$")


def load_dotenv(path: Path | None = None) -> None:
    """Load KEY=VALUE lines from <repo>/.env without overriding variables that are already set."""
    path = path or REPO_ROOT / ".env"
    if not path.is_file():
        return
    for line in path.read_text(encoding="utf-8-sig").splitlines():
        if line.lstrip().startswith("#"):
            continue
        m = _ENV_LINE.match(line)
        if not m:
            continue
        name, value = m.group(1), m.group(2).strip("\"'")
        if not os.environ.get(name):
            os.environ[name] = value


@dataclass
class Settings:
    host: str = "localhost"
    port: int = 5432
    user: str = "postgres"
    password: str | None = None

    @classmethod
    def from_env(cls, host: str | None = None, port: int | str | None = None, user: str | None = None) -> "Settings":
        load_dotenv()
        return cls(
            host=host or os.environ.get("PGHOST") or "localhost",
            port=int(port or os.environ.get("PGPORT") or 5432),
            user=user or os.environ.get("PGUSER") or "postgres",
            password=os.environ.get("PGPASSWORD") or None,
        )
