"""Command line interface:  python -m generator <command> [options]

Commands
  deploy           create the six databases and deploy their DDL (--recreate drops them first; --only a,b)
  test             structure checks + smoke tests (tests/*.sql), mapping validation, relative-link check
  mapping          build mapping/mvm_to_oltp_mapping.csv from the spec and validate it
  docs             regenerate logical sections, DBML, physical ERDs, dictionary, coverage, traceability
  links            check relative links in all Markdown documents
  regenerate-all   deploy --recreate -> structure / smoke tests -> mapping (build + validate) -> docs -> links
Connection settings: --host/--port/--user, else PGHOST / PGPORT / PGUSER / PGPASSWORD (also read from .env).
"""

from __future__ import annotations

import argparse
import sys

from . import deploy as deploy_mod
from . import docs as docs_mod
from . import links as links_mod
from . import mapping as mapping_mod
from . import sqltests
from .config import REPO_ROOT, Settings


def _log(msg: str = "") -> None:
    print(msg, flush=True)


def _step(title: str) -> None:
    _log(f"\n### {title}")


def cmd_deploy(s: Settings, args) -> int:
    only = [x.strip() for x in (args.only or "").split(",") if x.strip()]
    deploy_mod.deploy(s, only=only, recreate=args.recreate, log=_log)
    return 0


def cmd_links(_s: Settings | None = None, _args=None) -> int:
    report = links_mod.check_links()
    _log(f"relative links checked: {report.checked}; broken: {len(report.broken)}")
    for f, target in report.broken[:50]:
        _log(f"  BROKEN {f.relative_to(REPO_ROOT).as_posix()} -> '{target}'")
    return 1 if report.broken else 0


def cmd_test(s: Settings, args) -> int:
    failed = sqltests.run_structure_checks(s, log=_log) + sqltests.run_smoke_tests(s, log=_log)
    if not getattr(args, "skip_mapping", False):
        failed += 1 if mapping_mod.validate_mapping(s, log=_log) else 0
        failed += cmd_links()
    if failed:
        _log(f"{failed} test group(s) FAILED")
        return 1
    _log("All tests PASSED")
    return 0


def cmd_mapping(s: Settings, _args) -> int:
    errors = mapping_mod.build_mapping(s, log=_log)
    if errors:
        return 1
    return 1 if mapping_mod.validate_mapping(s, log=_log) else 0


def cmd_docs(s: Settings, _args) -> int:
    docs_mod.generate_docs(s, log=_log)
    return 0


def cmd_regenerate_all(s: Settings, args) -> int:
    if not args.no_deploy:
        _step("Deploy all databases")
        deploy_mod.deploy(s, recreate=True, log=_log)
    _step("Structure checks and smoke tests")
    if cmd_test(s, argparse.Namespace(skip_mapping=True)):
        return 1
    _step("Build and validate MVM -> OLTP mapping")
    if cmd_mapping(s, args):
        return 1
    _step("Generate documents")
    cmd_docs(s, args)
    _step("Check relative links")
    if cmd_links():
        return 1
    _log("\nAll generated artefacts are up to date.")
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(prog="python -m generator", description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    common = argparse.ArgumentParser(add_help=False)
    common.add_argument("--host", help="PostgreSQL host (default: PGHOST or localhost)")
    common.add_argument("--port", help="PostgreSQL port (default: PGPORT or 5432)")
    common.add_argument("--user", help="PostgreSQL user (default: PGUSER or postgres)")
    sub = parser.add_subparsers(dest="command", required=True)

    p = sub.add_parser("deploy", parents=[common], help="create the databases and deploy the DDL")
    p.add_argument("--recreate", action="store_true", help="DROP and recreate the databases (DEV ONLY - destroys data)")
    p.add_argument("--only", help="comma-separated subset, e.g. cbs_db,pay_db")
    p.set_defaults(func=cmd_deploy)

    p = sub.add_parser("test", parents=[common], help="structure checks, smoke tests, mapping validation, link check")
    p.add_argument("--skip-mapping", action="store_true", help="only the SQL tests")
    p.set_defaults(func=cmd_test)

    sub.add_parser("mapping", parents=[common], help="build + validate the MVM -> OLTP mapping").set_defaults(func=cmd_mapping)
    sub.add_parser("docs", parents=[common], help="regenerate all generated documents").set_defaults(func=cmd_docs)
    sub.add_parser("links", help="check relative links in Markdown documents").set_defaults(func=cmd_links, offline=True)

    p = sub.add_parser("regenerate-all", parents=[common], help="the whole pipeline after a DDL change")
    p.add_argument("--no-deploy", action="store_true", help="skip the (destructive) redeploy step")
    p.set_defaults(func=cmd_regenerate_all)
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    if getattr(args, "offline", False):
        return args.func(None, args)
    settings = Settings.from_env(getattr(args, "host", None), getattr(args, "port", None), getattr(args, "user", None))
    try:
        return args.func(settings, args)
    except Exception as exc:  # noqa: BLE001 - report any failure as a non-zero exit code
        _log(f"ERROR: {exc}")
        return 1


if __name__ == "__main__":
    sys.exit(main())
