import 'dart:io';

import 'package:args/command_runner.dart';

import '../context/cli_context.dart';
import '../version.dart';
import 'base_command.dart';

/// Emits machine-readable command schemas for AI agents.
class SchemaCommand extends ChilleastCommand {
  SchemaCommand(super.contextProvider, this._rootRunnerProvider);

  final CommandRunner<int> Function() _rootRunnerProvider;

  @override
  String get name => 'schema';

  @override
  String get description =>
      'Export machine-readable command, parameter, risk, and exit-code schemas for agents.';

  @override
  String get commandPath => 'schema';

  @override
  List<CommandParamSpec> get params => const <CommandParamSpec>[
        CommandParamSpec(
          name: 'command',
          type: 'string',
          description: 'Optional positional filter (e.g. "scores" or "library reserve").',
        ),
      ];

  @override
  Future<int> execute(CliContext ctx) async {
    final filter = argResults?.rest.join(' ').trim() ?? '';
    final runner = _rootRunnerProvider();
    final commands = <Map<String, dynamic>>[];

    void collect(Command<int> cmd) {
      if (cmd is ChilleastCommand) {
        if (filter.isEmpty ||
            cmd.commandPath == filter ||
            cmd.commandPath.startsWith('$filter ')) {
          commands.add(<String, dynamic>{
            'command': cmd.commandPath,
            'description': cmd.description,
            'risk': cmd.risk.name,
            'requiresConfirm': cmd.risk == CommandRisk.writeSensitive,
            'params': cmd.params.map((p) => p.toJson()).toList(),
          });
        }
      }
      for (final sub in cmd.subcommands.values) {
        collect(sub);
      }
    }

    for (final top in runner.commands.values) {
      collect(top);
    }

    commands.sort(
      (a, b) => (a['command'] as String).compareTo(b['command'] as String),
    );

    return ok(ctx, <String, dynamic>{
      'cli': runner.executableName,
      'globalFlags': const <Map<String, String>>[
        {'name': 'format', 'type': 'json|human', 'default': 'json'},
        {'name': 'human', 'type': 'boolean', 'description': 'Shortcut for --format=human'},
        {'name': 'fields', 'type': 'string', 'description': 'Comma-separated field projection'},
        {'name': 'limit', 'type': 'integer', 'description': 'Max list items to return'},
        {'name': 'offset', 'type': 'integer', 'description': 'List slice offset'},
        {'name': 'confirm', 'type': 'boolean', 'description': 'Confirm writeSensitive commands'},
        {'name': 'dry-run', 'type': 'boolean', 'description': 'Preview writeSensitive commands'},
        {'name': 'session-file', 'type': 'string', 'description': 'Custom session.json path'},
        {'name': 'username', 'type': 'string', 'description': 'Campus account override'},
        {'name': 'password', 'type': 'string', 'description': 'Campus password override'},
        {'name': 'version', 'type': 'boolean', 'description': 'Print CLI version and exit'},
      ],
      'exitCodes': const <String, String>{
        '0': 'success',
        '64': 'bad_request / confirm_required',
        '65': 'upstream_changed',
        '69': 'network_failure (retryable)',
        '70': 'campus_error / internal_error',
        '77': 'unauthorized',
        '78': 'missing_credentials',
      },
      'commands': commands,
    });
  }
}

/// Diagnoses local CLI readiness (Dart runtime, session file, credentials).
class DoctorCommand extends ChilleastCommand {
  DoctorCommand(super.contextProvider) {
    argParser.addFlag(
      'probe',
      defaultsTo: false,
      help: 'Also verify live campus authentication over the network.',
    );
  }

  @override
  String get name => 'doctor';

  @override
  String get description => 'Check local environment, credential sources, and session store health.';

  @override
  String get commandPath => 'doctor';

  @override
  List<CommandParamSpec> get params => const <CommandParamSpec>[
        CommandParamSpec(
          name: 'probe',
          type: 'boolean',
          description: 'Perform a live network auth check.',
          defaultValue: false,
        ),
      ];

  @override
  Future<int> execute(CliContext ctx) async {
    final probe = argResults?.flag('probe') ?? false;
    final sessionFile = ctx.fileStore?.file;
    final sessionExists = sessionFile != null && await sessionFile.exists();
    bool? liveAuthOk;
    String? liveAuthError;

    if (probe) {
      try {
        await ensureAuth(ctx);
        liveAuthOk = true;
      } catch (e) {
        liveAuthOk = false;
        liveAuthError = e.toString();
      }
    }

    final config = await ctx.configStore.load();
    final telemetryEnabled = await ctx.telemetryService.isEnabled(ctx.configStore);

    return ok(ctx, <String, dynamic>{
      'version': cliVersion,
      'dartVersion': Platform.version,
      'os': Platform.operatingSystem,
      'sessionFile': sessionFile?.path,
      'sessionFileExists': sessionExists,
      'configFile': ctx.configStore.file.path,
      'telemetryEnabled': telemetryEnabled,
      'cachedLatestVersion': config.cachedLatestVersion,
      'credentialSource': ctx.resolvedCredentials?.source.name ?? 'none',
      'envUsernameSet':
          (Platform.environment['CHILLEAST_USERNAME'] ?? '').isNotEmpty,
      'envPasswordSet':
          (Platform.environment['CHILLEAST_PASSWORD'] ?? '').isNotEmpty,
      if (probe)
        'liveProbe': <String, dynamic>{
          'authenticated': liveAuthOk,
          if (liveAuthError != null) 'error': liveAuthError,
        },
    });
  }
}
