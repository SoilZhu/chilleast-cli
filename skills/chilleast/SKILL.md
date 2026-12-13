---
name: chilleast
description: Query HUNAU campus services (timetable, scores, exams, classrooms, library seats & books, campus card, dormitory electricity, hot water, notices, leave, repair, sunshine, cloudisk) using the `chilleast` CLI.
---

# ChillEast CLI (`chilleast`)

Use `chilleast` to interact with Hunan Agricultural University (HUNAU) campus systems. The CLI is **Agent-First**: every command emits structured JSON on `stdout` by default.

## Discovery & Readiness

1. Check readiness and credential sources:
   ```bash
   chilleast doctor
   ```
2. Discover all available commands, parameters, and risk levels:
   ```bash
   chilleast schema
   chilleast schema scores
   ```

## Authentication

Credentials resolve automatically in order: `--username/--password` -> `CHILLEAST_USERNAME` / `CHILLEAST_PASSWORD` -> system keyring. Cached session cookies live in `~/.chilleast/session.json`.

- `chilleast auth status` — Inspect local session/credentials without network calls.
- `chilleast auth whoami` — Verify active session and return student identity.
- `chilleast auth login` — Force fresh CAS/portal login.

## Context Economy Flags

- `--fields a,b,c`: Project only needed fields from objects/lists.
- `--limit N --offset M`: Slice list responses to avoid overflowing context.
- `--human`: Switch to human-readable output when debugging interactively.

## Safety Guardrail for Sensitive Writes

Commands marked `writeSensitive` (e.g. `electricity recharge`, `hot-water start`, `card recharge-*`, `leave submit`, `leave delete`, `repair cancel`, `library cancel`, `library sign-back`, `cloudisk delete`) will **refuse to execute** without `--confirm` and instead return `error.code = "confirm_required"` with a `details.preview` payload.

- Use `--dry-run` to preview the exact mutation payload.
- Only pass `--confirm` after verifying user intent.
