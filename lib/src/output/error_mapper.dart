import 'dart:async';
import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:io/io.dart' show ExitCode;

import 'cli_output.dart';

/// Thrown when a sensitive write command is invoked without `--confirm`.
class ConfirmRequiredException implements Exception {
  ConfirmRequiredException({
    required this.action,
    required this.preview,
  });

  final String action;
  final Map<String, dynamic> preview;
}

/// Thrown when required credentials are missing in non-interactive mode.
class MissingCredentialsException implements Exception {
  MissingCredentialsException([
    this.message =
        'No credentials available from CLI flags, environment variables, or keyring.',
  ]);

  final String message;
}

/// Maps any thrown error or exception into a deterministic [CliError].
CliError mapErrorToCliError(Object error) {
  if (error is UsageException) {
    return CliError(
      code: 'bad_request',
      message: error.message,
      exitCode: ExitCode.usage.code,
      hint: 'Run with --help or `chilleast schema` to inspect valid options.',
    );
  }
  if (error is FormatException || error is ArgumentError) {
    return CliError(
      code: 'bad_request',
      message: error.toString(),
      exitCode: ExitCode.usage.code,
    );
  }
  if (error is ConfirmRequiredException) {
    return CliError(
      code: 'confirm_required',
      message: 'Sensitive action "${error.action}" requires explicit confirmation.',
      exitCode: ExitCode.usage.code,
      hint: 'Inspect `details.preview` and re-run with `--confirm` to execute, or `--dry-run` to preview.',
      details: <String, dynamic>{
        'action': error.action,
        'preview': error.preview,
      },
    );
  }
  if (error is MissingCredentialsException) {
    return CliError(
      code: 'missing_credentials',
      message: error.message,
      exitCode: ExitCode.config.code,
      hint:
          'Provide --username/--password, set CHILLEAST_USERNAME & CHILLEAST_PASSWORD, or store them in system keyring.',
    );
  }
  if (error is AuthException ||
      error is SessionExpiredException ||
      error is AuthorizationException) {
    final ce = error as CampusException;
    return CliError(
      code: 'unauthorized',
      message: ce.message,
      exitCode: ExitCode.noPerm.code,
      hint: 'Run `chilleast auth login` or verify your campus credentials.',
      details: ce.code != null ? <String, dynamic>{'upstreamCode': ce.code} : null,
    );
  }
  if (error is UpstreamChangedException) {
    return CliError(
      code: 'upstream_changed',
      message: error.message,
      exitCode: ExitCode.data.code,
      details: error.code != null ? <String, dynamic>{'upstreamCode': error.code} : null,
    );
  }
  if (error is NetworkFailureException ||
      error is SocketException ||
      error is TimeoutException) {
    return CliError(
      code: 'network_failure',
      message: error is CampusException ? error.message : error.toString(),
      exitCode: ExitCode.unavailable.code,
      retryable: true,
      hint: 'Check campus network / VPN connectivity and retry.',
    );
  }
  if (error is HotWaterValveException) {
    return CliError(
      code: error.code ?? error.type.name,
      message: error.message,
      exitCode: ExitCode.software.code,
      details: <String, dynamic>{
        'type': error.type.name,
        if (error.cmdrecno.isNotEmpty) 'cmdrecno': error.cmdrecno,
      },
    );
  }
  if (error is CampusException) {
    return CliError(
      code: error.code ?? 'campus_error',
      message: error.message,
      exitCode: ExitCode.software.code,
    );
  }
  return CliError(
    code: 'internal_error',
    message: error.toString(),
    exitCode: ExitCode.software.code,
  );
}
