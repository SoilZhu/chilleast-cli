# Repository Guidelines for AI Agents

- **Delegation Boundary**: Keep campus protocol and parsing logic in `chilleast_core`; `chilleast-cli` only handles argument parsing, credential wiring, safety guards (`--dry-run` / `--confirm`), and JSON/human output formatting.
- **Lockfile & Symlink Hygiene**: Never commit `pubspec_overrides.yaml` or local `chilleast_core` symlink overrides; keep `pubspec.yaml` pinned to a Git tag ref.
- **Agent-First Contract**: Preserve default JSON output, `--fields` projection, `--limit`/`--offset` slicing, and `avoid_print` compliance (`CliOutput` only).
- **Mandatory Checks**: Before finishing any change, always run `dart analyze --fatal-infos` and `dart test`.
