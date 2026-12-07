/// CLI version, overridable at compile time via `--define=CHILLEAST_VERSION=...`.
const String cliVersion = String.fromEnvironment(
  'CHILLEAST_VERSION',
  defaultValue: '0.2.0',
);
