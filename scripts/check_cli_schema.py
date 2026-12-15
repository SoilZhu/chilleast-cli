#!/usr/bin/env python3
"""CLI schema snapshot & breaking-change checker for chilleast-cli.

Modes:
  --verify-snapshot (default): Ensure test/fixtures/cli_schema.snapshot.json
      matches live `dart run bin/chilleast.dart schema`.
  --check-breaking --base <ref>: Compare live schema against <ref>'s snapshot
      and exit 1 if any breaking change (removed command/flag/param, type
      change, or newly required param) is detected.
  --update: Overwrite test/fixtures/cli_schema.snapshot.json with live schema.
"""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path
from typing import Any

SNAPSHOT_REL = "test/fixtures/cli_schema.snapshot.json"


def get_live_schema(repo_root: Path) -> dict[str, Any]:
    proc = subprocess.run(
        ["dart", "run", "bin/chilleast.dart", "schema"],
        cwd=repo_root,
        capture_output=True,
        text=True,
        check=False,
    )
    if proc.returncode != 0:
        raise RuntimeError(f"Failed to run schema command:\n{proc.stderr}\n{proc.stdout}")
    return json.loads(proc.stdout)


def get_git_snapshot(repo_root: Path, ref: str) -> dict[str, Any] | None:
    proc = subprocess.run(
        ["git", "show", f"{ref}:{SNAPSHOT_REL}"],
        cwd=repo_root,
        capture_output=True,
        text=True,
        check=False,
    )
    if proc.returncode != 0:
        return None
    return json.loads(proc.stdout)


def find_breaking_changes(old_schema: dict[str, Any], new_schema: dict[str, Any]) -> list[str]:
    breaking: list[str] = []
    old_data = old_schema.get("data", {})
    new_data = new_schema.get("data", {})

    # 1. Global flags
    old_flags = {f["name"]: f for f in old_data.get("globalFlags", [])}
    new_flags = {f["name"]: f for f in new_data.get("globalFlags", [])}
    for name, old_f in old_flags.items():
        if name not in new_flags:
            breaking.append(f"Removed global flag: --{name}")
        elif old_f.get("type") != new_flags[name].get("type"):
            breaking.append(
                f"Changed global flag --{name} type: {old_f.get('type')} -> {new_flags[name].get('type')}"
            )

    # 2. Exit codes
    old_codes = old_data.get("exitCodes", {})
    new_codes = new_data.get("exitCodes", {})
    for code, desc in old_codes.items():
        if code not in new_codes:
            breaking.append(f"Removed exit code: {code} ({desc})")

    # 3. Commands & params
    old_cmds = {c["command"]: c for c in old_data.get("commands", [])}
    new_cmds = {c["command"]: c for c in new_data.get("commands", [])}
    for cmd_name, old_cmd in old_cmds.items():
        if cmd_name not in new_cmds:
            breaking.append(f"Removed command: {cmd_name}")
            continue
        new_cmd = new_cmds[cmd_name]
        if old_cmd.get("requiresConfirm") != new_cmd.get("requiresConfirm"):
            breaking.append(
                f"Command '{cmd_name}' changed requiresConfirm: "
                f"{old_cmd.get('requiresConfirm')} -> {new_cmd.get('requiresConfirm')}"
            )
        old_params = {p["name"]: p for p in old_cmd.get("params", [])}
        new_params = {p["name"]: p for p in new_cmd.get("params", [])}
        for p_name, old_p in old_params.items():
            if p_name not in new_params:
                breaking.append(f"Command '{cmd_name}' removed param: --{p_name}")
                continue
            new_p = new_params[p_name]
            if old_p.get("type") != new_p.get("type"):
                breaking.append(
                    f"Command '{cmd_name}' param --{p_name} changed type: "
                    f"{old_p.get('type')} -> {new_p.get('type')}"
                )
            if not old_p.get("required", False) and new_p.get("required", False):
                breaking.append(f"Command '{cmd_name}' param --{p_name} became required")
        for p_name, new_p in new_params.items():
            if p_name not in old_params and new_p.get("required", False):
                breaking.append(f"Command '{cmd_name}' added new required param: --{p_name}")

    return breaking


def main() -> int:
    parser = argparse.ArgumentParser(description="Verify chilleast-cli schema snapshot.")
    parser.add_argument("--update", action="store_true", help="Update snapshot file.")
    parser.add_argument(
        "--check-breaking",
        action="store_true",
        help="Check for breaking changes against --base ref.",
    )
    parser.add_argument("--base", default="origin/main", help="Git base ref (default: origin/main).")
    args = parser.parse_args()

    repo_root = Path(__file__).resolve().parent.parent
    snapshot_path = repo_root / SNAPSHOT_REL
    live = get_live_schema(repo_root)

    if args.update:
        snapshot_path.parent.mkdir(parents=True, exist_ok=True)
        snapshot_path.write_text(json.dumps(live, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"Updated {SNAPSHOT_REL}")
        return 0

    if args.check_breaking:
        old_schema = get_git_snapshot(repo_root, args.base)
        if old_schema is None:
            print(f"No {SNAPSHOT_REL} found at {args.base}; skipping breaking-change diff.")
            return 0
        breaking = find_breaking_changes(old_schema, live)
        if breaking:
            print("Breaking CLI schema changes detected:", file=sys.stderr)
            for item in breaking:
                print(f"  - {item}", file=sys.stderr)
            return 1
        print("No breaking CLI schema changes detected.")
        return 0

    if not snapshot_path.is_file():
        print(f"Missing {SNAPSHOT_REL}. Run `python3 scripts/check_cli_schema.py --update`.", file=sys.stderr)
        return 1

    saved = json.loads(snapshot_path.read_text(encoding="utf-8"))
    if saved != live:
        print(
            f"{SNAPSHOT_REL} is out of date. Run `python3 scripts/check_cli_schema.py --update`.",
            file=sys.stderr,
        )
        return 1

    print("CLI schema snapshot matches live schema.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
