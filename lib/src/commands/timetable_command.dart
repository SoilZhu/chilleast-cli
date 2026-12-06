import 'dart:convert';
import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:chilleast_core/chilleast_core.dart';

import '../context/cli_context.dart';
import 'base_command.dart';

/// Top-level `timetable` command group.
class TimetableCommand extends Command<int> {
  TimetableCommand(Future<CliContext> Function() contextProvider) {
    addSubcommand(_TimetableGetCommand(contextProvider));
    addSubcommand(_TimetableRulesCommand(contextProvider));
  }

  @override
  String get name => 'timetable';

  @override
  String get description => 'Query semester/week timetables and manage timetable adjustment rules.';
}

class _TimetableGetCommand extends ChilleastCommand {
  _TimetableGetCommand(super.contextProvider) {
    argParser
      ..addOption('week', help: 'Fetch raw JSON for a single week (1..20).')
      ..addOption(
        'max-weeks',
        defaultsTo: '20',
        help: 'Maximum weeks to scan when fetching the full semester timetable.',
      );
  }

  @override
  String get name => 'get';

  @override
  String get description => 'Fetch merged semester timetable or raw single-week timetable JSON.';

  @override
  String get commandPath => 'timetable get';

  @override
  List<CommandParamSpec> get params => const <CommandParamSpec>[
        CommandParamSpec(
          name: 'week',
          type: 'integer',
          description: 'Optional week number (1..20) for raw single-week query.',
        ),
        CommandParamSpec(
          name: 'max-weeks',
          type: 'integer',
          description: 'Max weeks to scan for full semester fetch.',
          defaultValue: 20,
        ),
      ];

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final week = optionalIntOption('week');
    if (week != null) {
      final raw = await ctx.api.timetable.fetchRawWeekJson(week);
      return ok(ctx, raw);
    }

    final maxWeeks = optionalIntOption('max-weeks') ?? 20;
    final result = await ctx.api.timetable.fetchSemesterTimetable(
      maxWeeks: maxWeeks,
      onProgress: (msg) => ctx.output.log(msg),
    );
    return ok(ctx, <String, dynamic>{
      'weeksFetched': result.weeksFetched,
      'firstWeekMonday': result.firstWeekMonday?.toIso8601String(),
      'courseCount': result.courses.length,
      'courses': result.courses.map((c) => c.toJson()).toList(),
    });
  }
}

class _TimetableRulesCommand extends Command<int> {
  _TimetableRulesCommand(Future<CliContext> Function() contextProvider) {
    addSubcommand(_TimetableRulesListCommand(contextProvider));
    addSubcommand(_TimetableRulesSaveCommand(contextProvider));
  }

  @override
  String get name => 'rules';

  @override
  String get description => 'Read or save cloud-synced timetable adjustment rules.';
}

class _TimetableRulesListCommand extends ChilleastCommand {
  _TimetableRulesListCommand(super.contextProvider);

  @override
  String get name => 'list';

  @override
  String get description => 'Fetch timetable adjustment rules from cloud backup.';

  @override
  String get commandPath => 'timetable rules list';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final rules = await ctx.api.timetableRules.fetchRules();
    return ok(ctx, rules);
  }
}

class _TimetableRulesSaveCommand extends ChilleastCommand {
  _TimetableRulesSaveCommand(super.contextProvider) {
    argParser
      ..addOption('json', help: 'Inline JSON array of TimetableRule objects.')
      ..addOption('json-file', help: 'Path to JSON file containing TimetableRule array.');
  }

  @override
  String get name => 'save';

  @override
  String get description => 'Save timetable adjustment rules to cloud backup.';

  @override
  String get commandPath => 'timetable rules save';

  @override
  CommandRisk get risk => CommandRisk.writeSafe;

  @override
  List<CommandParamSpec> get params => const <CommandParamSpec>[
        CommandParamSpec(
          name: 'json',
          type: 'string',
          description: 'Inline JSON array of rules.',
        ),
        CommandParamSpec(
          name: 'json-file',
          type: 'string',
          description: 'File path containing JSON array of rules.',
        ),
      ];

  @override
  Future<int> execute(CliContext ctx) async {
    final inline = argResults?.option('json');
    final filePath = argResults?.option('json-file');
    final raw = (filePath != null && filePath.isNotEmpty)
        ? await File(filePath).readAsString()
        : inline;
    if (raw == null || raw.trim().isEmpty) {
      throw UsageException('Provide either --json or --json-file.', usage);
    }

    final decoded = jsonDecode(raw);
    if (decoded is! List) {
      throw UsageException('Rules payload must be a JSON array.', usage);
    }
    final rules = decoded
        .map((e) => TimetableRule.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();

    await ensureAuth(ctx);
    final result = await ctx.api.timetableRules.saveRules(rules);
    return ok(ctx, <String, dynamic>{
      'savedCount': rules.length,
      'result': result.toString(),
    });
  }
}
