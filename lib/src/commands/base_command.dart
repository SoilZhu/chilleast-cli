import 'package:args/command_runner.dart';
import 'package:io/io.dart' show ExitCode;

import '../context/cli_context.dart';
import '../output/error_mapper.dart';

/// Risk classification for Agent-First command discovery & safety guardrails.
enum CommandRisk {
  /// Read-only query with no side effects.
  read,

  /// Low-risk or idempotent state mutation (e.g. login, mark read, seat sign-in).
  writeSafe,

  /// Sensitive or irreversible mutation (e.g. recharge, submit leave/repair, delete).
  writeSensitive,
}

/// Parameter descriptor used to emit machine-readable `chilleast schema`.
class CommandParamSpec {
  const CommandParamSpec({
    required this.name,
    required this.type,
    required this.description,
    this.required = false,
    this.defaultValue,
    this.allowedValues,
  });

  final String name;
  final String type;
  final String description;
  final bool required;
  final Object? defaultValue;
  final List<String>? allowedValues;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'type': type,
        'description': description,
        'required': required,
        if (defaultValue != null) 'default': defaultValue,
        if (allowedValues != null) 'enum': allowedValues,
      };
}

/// Base class for leaf commands in `chilleast_cli`.
abstract class ChilleastCommand extends Command<int> {
  ChilleastCommand(this.contextProvider);

  final Future<CliContext> Function() contextProvider;

  /// Canonical dot/space command path (e.g. `scores list`).
  String get commandPath;

  /// Safety classification for Agent guardrails.
  CommandRisk get risk => CommandRisk.read;

  /// Machine-readable parameter schema for `chilleast schema`.
  List<CommandParamSpec> get params => const <CommandParamSpec>[];

  /// Executes the command body and returns a POSIX exit code.
  Future<int> execute(CliContext ctx);

  @override
  Future<int> run() async {
    final ctx = await contextProvider();
    return execute(ctx);
  }

  /// Ensures the user has a valid session, or throws [MissingCredentialsException]
  /// if no session cookies and no credentials are available.
  Future<void> ensureAuth(CliContext ctx, {bool force = false}) async {
    await ctx.telemetryService.ensureConsentBeforeFirstLogin(
      ctx.configStore,
      ctx.output,
    );
    await ctx.api.ensureAuthenticated(force: force);
  }

  /// Guards [CommandRisk.writeSensitive] actions with `--dry-run` and `--confirm`.
  ///
  /// Returns `true` if the command should proceed with the real mutation.
  /// Returns `false` if `--dry-run` was handled and output was already emitted.
  /// Throws [ConfirmRequiredException] if neither `--dry-run` nor `--confirm` was passed.
  bool checkSensitiveGuard(
    CliContext ctx, {
    required String action,
    required Map<String, dynamic> preview,
  }) {
    if (ctx.options.dryRun) {
      ctx.output.writeSuccess(
        <String, dynamic>{
          'dryRun': true,
          'action': action,
          'preview': preview,
        },
        command: commandPath,
      );
      return false;
    }
    if (!ctx.options.confirm) {
      throw ConfirmRequiredException(action: action, preview: preview);
    }
    return true;
  }

  /// Reads a required option or throws [UsageException] so exit code is `64`.
  String requireOption(String name) {
    final value = argResults?.option(name);
    if (value == null || value.trim().isEmpty) {
      throw UsageException('Missing required option --$name.', usage);
    }
    return value.trim();
  }

  /// Reads an optional integer option or throws [UsageException] on invalid format.
  int? optionalIntOption(String name) {
    final raw = argResults?.option(name);
    if (raw == null || raw.trim().isEmpty) return null;
    final parsed = int.tryParse(raw.trim());
    if (parsed == null) {
      throw UsageException('Option --$name must be an integer, got "$raw".', usage);
    }
    return parsed;
  }

  /// Reads a required integer option.
  int requireIntOption(String name) {
    final val = optionalIntOption(name);
    if (val == null) {
      throw UsageException('Missing required integer option --$name.', usage);
    }
    return val;
  }

  /// Reads an optional double option.
  double? optionalDoubleOption(String name) {
    final raw = argResults?.option(name);
    if (raw == null || raw.trim().isEmpty) return null;
    final parsed = double.tryParse(raw.trim());
    if (parsed == null) {
      throw UsageException('Option --$name must be a number, got "$raw".', usage);
    }
    return parsed;
  }

  /// Reads a required double option.
  double requireDoubleOption(String name) {
    final val = optionalDoubleOption(name);
    if (val == null) {
      throw UsageException('Missing required number option --$name.', usage);
    }
    return val;
  }

  /// Standard success helper returning `ExitCode.success.code` (`0`).
  int ok(CliContext ctx, Object? data, {Map<String, dynamic>? meta}) {
    ctx.output.writeSuccess(data, command: commandPath, meta: meta);
    return ExitCode.success.code;
  }
}
