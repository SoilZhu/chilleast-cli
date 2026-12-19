import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:io/io.dart' show ExitCode;

import 'commands/academic_command.dart';
import 'commands/auth_command.dart';
import 'commands/bus_command.dart';
import 'commands/cloudisk_command.dart';
import 'commands/deepseek_command.dart';
import 'commands/email_apply_command.dart';
import 'commands/library_command.dart';
import 'commands/life_command.dart';
import 'commands/meta_command.dart';
import 'commands/profile_command.dart';
import 'commands/services_command.dart';
import 'commands/telemetry_command.dart';
import 'commands/timetable_command.dart';
import 'commands/update_command.dart';
import 'context/cli_context.dart';
import 'output/cli_output.dart';
import 'output/error_mapper.dart';
import 'version.dart';

/// Builds and executes the `chilleast` CLI with full error mapping and
/// guaranteed session store flushing.
Future<int> runCli(
  List<String> args, {
  CliContextFactory? contextFactory,
  StringSink? out,
  StringSink? err,
}) async {
  final effectiveFactory = contextFactory ?? CliContext.createDefault;
  CliContext? cachedContext;
  late final CommandRunner<int> runner;
  var globalOptions = const CliGlobalOptions();

  Future<CliContext> getContext() async {
    return cachedContext ??= await effectiveFactory(
      globalOptions,
      out: out,
      err: err,
    );
  }

  runner = CommandRunner<int>(
    'chilleast',
    'Agent-first CLI for ChillEast (HUNAU campus services).',
  );

  runner.argParser
    ..addOption(
      'format',
      allowed: const <String>['json', 'human'],
      defaultsTo: 'json',
      help: 'Output format (defaults to json for agent consumption).',
    )
    ..addFlag(
      'human',
      negatable: false,
      help: 'Shortcut for --format=human.',
    )
    ..addOption(
      'session-file',
      help: 'Custom session.json path (defaults to ~/.chilleast/session.json).',
    )
    ..addOption('username', help: 'Campus account override.')
    ..addOption('password', help: 'Campus password override.')
    ..addOption('fields', help: 'Comma-separated field names to project.')
    ..addOption('limit', help: 'Maximum number of list items to return.')
    ..addOption('offset', help: 'Offset when slicing list results.')
    ..addFlag(
      'confirm',
      negatable: false,
      help: 'Confirm execution of writeSensitive commands.',
    )
    ..addFlag(
      'dry-run',
      negatable: false,
      help: 'Preview writeSensitive commands without executing.',
    )
    ..addFlag('quiet', abbr: 'q', negatable: false, help: 'Suppress diagnostic logs.')
    ..addFlag('verbose', abbr: 'v', negatable: false, help: 'Emit diagnostic logs to stderr.')
    ..addFlag('version', negatable: false, help: 'Print CLI version and exit.');

  runner
    ..addCommand(AuthCommand(getContext))
    ..addCommand(TimetableCommand(getContext))
    ..addCommand(ScoresCommand(getContext))
    ..addCommand(ExamsCommand(getContext))
    ..addCommand(ClassroomsCommand(getContext))
    ..addCommand(HomeworkCommand(getContext))
    ..addCommand(NoticesCommand(getContext))
    ..addCommand(LibraryCommand(getContext))
    ..addCommand(BooksCommand(getContext))
    ..addCommand(CardCommand(getContext))
    ..addCommand(DormCommand(getContext))
    ..addCommand(ElectricityCommand(getContext))
    ..addCommand(HotWaterCommand(getContext))
    ..addCommand(SunshineCommand(getContext))
    ..addCommand(RepairCommand(getContext))
    ..addCommand(LeaveCommand(getContext))
    ..addCommand(QuestionnaireCommand(getContext))
    ..addCommand(CloudiskCommand(getContext))
    ..addCommand(BusCommand(getContext))
    ..addCommand(ProfileCommand(getContext))
    ..addCommand(EmailApplyCommand(getContext))
    ..addCommand(DeepSeekCommand(getContext))
    ..addCommand(SchemaCommand(getContext, () => runner))
    ..addCommand(DoctorCommand(getContext))
    ..addCommand(TelemetryCommand(getContext))
    ..addCommand(UpdateCommand(getContext));

  try {
    final parsedTop = _tryParseGlobalOptions(runner, args);
    if (parsedTop != null) {
      globalOptions = parsedTop;
    }

    if (args.contains('--version')) {
      final versionOutput = CliOutput(
        format: globalOptions.format,
        quiet: globalOptions.quiet,
        verbose: globalOptions.verbose,
        out: out ?? stdout,
        err: err ?? stderr,
      );
      versionOutput.writeSuccess(
        <String, dynamic>{'version': cliVersion},
        command: 'version',
      );
      return ExitCode.success.code;
    }

    final status = await runner.run(args);
    final ctx = cachedContext;
    if (ctx != null) {
      final isUpdateCmd = args.contains('update');
      final isSchemaCmd = args.contains('schema');
      await Future.wait<void>(<Future<void>>[
        ctx.telemetryService.maybePing(ctx.configStore),
        if (!isUpdateCmd && !isSchemaCmd)
          ctx.updateService.passiveCheck(ctx.configStore, ctx.output),
      ]);
    }
    return status ?? ExitCode.success.code;
  } catch (error, stackTrace) {
    final cliError = mapErrorToCliError(error);
    final errorOutput = cachedContext?.output ??
        CliOutput(
          format: globalOptions.format,
          quiet: globalOptions.quiet,
          verbose: globalOptions.verbose,
          out: out ?? stdout,
          err: err ?? stderr,
        );
    errorOutput.writeError(cliError, stackTrace: stackTrace);
    return cliError.exitCode;
  } finally {
    await cachedContext?.dispose();
  }
}

CliGlobalOptions? _tryParseGlobalOptions(
  CommandRunner<int> runner,
  List<String> args,
) {
  try {
    final results = runner.parse(args);
    final useHuman = results.flag('human');
    final formatStr = useHuman ? 'human' : (results.option('format') ?? 'json');
    final fieldsRaw = results.option('fields');
    final fields = (fieldsRaw != null && fieldsRaw.trim().isNotEmpty)
        ? fieldsRaw
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList()
        : null;

    final limitRaw = results.option('limit');
    final offsetRaw = results.option('offset');

    return CliGlobalOptions(
      format: formatStr == 'human' ? OutputFormat.human : OutputFormat.json,
      sessionFile: results.option('session-file'),
      username: results.option('username'),
      password: results.option('password'),
      verbose: results.flag('verbose'),
      quiet: results.flag('quiet'),
      fields: fields,
      limit: limitRaw != null ? int.tryParse(limitRaw) : null,
      offset: offsetRaw != null ? int.tryParse(offsetRaw) : null,
      confirm: results.flag('confirm'),
      dryRun: results.flag('dry-run'),
    );
  } catch (_) {
    return null;
  }
}
