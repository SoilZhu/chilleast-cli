import 'dart:convert';
import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:chilleast_core/chilleast_core.dart';

import '../context/cli_context.dart';
import 'base_command.dart';

// ---------------------------------------------------------------------------
// Sunshine Service
// ---------------------------------------------------------------------------

class SunshineCommand extends Command<int> {
  SunshineCommand(Future<CliContext> Function() contextProvider) {
    addSubcommand(_SunshineStatsCommand(contextProvider));
    addSubcommand(_SunshineListCommand(contextProvider));
    addSubcommand(_SunshineCompletedCommand(contextProvider));
    addSubcommand(_SunshineMyCommand(contextProvider));
    addSubcommand(_SunshineDetailCommand(contextProvider));
    addSubcommand(_SunshineFormCommand(contextProvider));
    addSubcommand(_SunshineSubmitCommand(contextProvider));
  }

  @override
  String get name => 'sunshine';

  @override
  String get description => 'Query and submit Sunshine Service tickets.';
}

class _SunshineStatsCommand extends ChilleastCommand {
  _SunshineStatsCommand(super.contextProvider);

  @override
  String get name => 'stats';

  @override
  String get description => 'Fetch overall Sunshine Service statistics.';

  @override
  String get commandPath => 'sunshine stats';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final stats = await ctx.api.sunshine.fetchStatistics();
    return ok(ctx, stats);
  }
}

class _SunshineListCommand extends ChilleastCommand {
  _SunshineListCommand(super.contextProvider);

  @override
  String get name => 'list';

  @override
  String get description => 'List Sunshine Service letters/tickets.';

  @override
  String get commandPath => 'sunshine list';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final letters = await ctx.api.sunshine.fetchLetters();
    return ok(ctx, letters);
  }
}

class _SunshineDetailCommand extends ChilleastCommand {
  _SunshineDetailCommand(super.contextProvider) {
    argParser.addOption('id', help: 'Ticket ID.', mandatory: true);
  }

  @override
  String get name => 'detail';

  @override
  String get description => 'Fetch detailed Sunshine Service ticket info.';

  @override
  String get commandPath => 'sunshine detail';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final detail = await ctx.api.sunshine.fetchTicketDetail(requireOption('id'));
    return ok(ctx, detail);
  }
}

class _SunshineFormCommand extends ChilleastCommand {
  _SunshineFormCommand(super.contextProvider);

  @override
  String get name => 'form';

  @override
  String get description => 'Fetch Sunshine Service submission form identity and departments.';

  @override
  String get commandPath => 'sunshine form';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final form = await ctx.api.sunshine.fetchForm();
    return ok(ctx, form);
  }
}

class _SunshineSubmitCommand extends ChilleastCommand {
  _SunshineSubmitCommand(super.contextProvider) {
    argParser
      ..addOption('department-id', help: 'Target department ID.', mandatory: true)
      ..addOption('type', help: 'Appeal type.', mandatory: true)
      ..addOption('title', help: 'Ticket title.', mandatory: true)
      ..addOption('content', help: 'Ticket content.', mandatory: true)
      ..addOption('phone', defaultsTo: '', help: 'Contact phone.')
      ..addOption('email', defaultsTo: '', help: 'Contact email.')
      ..addOption('finish-time', defaultsTo: '', help: 'Expected finish date.');
  }

  @override
  String get name => 'submit';

  @override
  String get description => 'Submit a new Sunshine Service ticket.';

  @override
  String get commandPath => 'sunshine submit';

  @override
  CommandRisk get risk => CommandRisk.writeSensitive;

  @override
  Future<int> execute(CliContext ctx) async {
    final deptId = requireOption('department-id');
    final type = requireOption('type');
    final title = requireOption('title');
    final content = requireOption('content');
    final phone = argResults?.option('phone') ?? '';
    final email = argResults?.option('email') ?? '';
    final finishTime = argResults?.option('finish-time') ?? '';

    if (!checkSensitiveGuard(
      ctx,
      action: commandPath,
      preview: <String, dynamic>{
        'departmentId': deptId,
        'type': type,
        'title': title,
        'content': content,
      },
    )) {
      return 0;
    }

    await ensureAuth(ctx);
    final form = await ctx.api.sunshine.fetchForm();
    final dept = form.departments.where((d) => d.code == deptId).firstOrNull;
    if (dept == null) {
      throw UsageException('Unknown department-id "$deptId". Run `sunshine form` first.', usage);
    }

    final result = await ctx.api.sunshine.submit(
      identity: form.identity,
      department: dept,
      type: type,
      title: title,
      content: content,
      phone: phone,
      email: email,
      finishTime: finishTime,
    );
    return ok(ctx, <String, dynamic>{'submitted': true, 'result': result});
  }
}

class _SunshineCompletedCommand extends ChilleastCommand {
  _SunshineCompletedCommand(super.contextProvider) {
    argParser
      ..addOption('page', defaultsTo: '1', help: 'Page index (1-based).')
      ..addOption('page-size', defaultsTo: '20', help: 'Page size (default 20).');
  }

  @override
  String get name => 'completed';

  @override
  String get description => 'Fetch paginated completed Sunshine Service letters.';

  @override
  String get commandPath => 'sunshine completed';

  @override
  List<CommandParamSpec> get params => const <CommandParamSpec>[
        CommandParamSpec(
          name: 'page',
          type: 'integer',
          description: '1-based page index.',
          defaultValue: 1,
        ),
        CommandParamSpec(
          name: 'page-size',
          type: 'integer',
          description: 'Page size.',
          defaultValue: 20,
        ),
      ];

  @override
  Future<int> execute(CliContext ctx) async {
    final pageIndex = optionalIntOption('page') ?? 1;
    final pageSize = optionalIntOption('page-size') ?? 20;
    await ensureAuth(ctx);
    final page = await ctx.api.sunshine.fetchCompletedLetters(
      pageIndex: pageIndex,
      pageSize: pageSize,
    );
    return ok(ctx, <String, dynamic>{
      ...page.toJson(),
      'hasMore': page.hasMore,
    });
  }
}

class _SunshineMyCommand extends ChilleastCommand {
  _SunshineMyCommand(super.contextProvider);

  @override
  String get name => 'my';

  @override
  String get description => 'Fetch current user submitted Sunshine Service tickets.';

  @override
  String get commandPath => 'sunshine my';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final tickets = await ctx.api.sunshine.fetchMyTickets();
    return ok(ctx, tickets);
  }
}

// ---------------------------------------------------------------------------
// Repair
// ---------------------------------------------------------------------------

class RepairCommand extends Command<int> {
  RepairCommand(Future<CliContext> Function() contextProvider) {
    addSubcommand(_RepairCatalogsCommand(contextProvider));
    addSubcommand(_RepairOrdersCommand(contextProvider));
    addSubcommand(_RepairDetailCommand(contextProvider));
    addSubcommand(_RepairCancelCommand(contextProvider));
  }

  @override
  String get name => 'repair';

  @override
  String get description => 'Query campus repair catalogs/orders and manage repair tickets.';
}

class _RepairCatalogsCommand extends ChilleastCommand {
  _RepairCatalogsCommand(super.contextProvider);

  @override
  String get name => 'catalogs';

  @override
  String get description => 'List available campus repair catalogs.';

  @override
  String get commandPath => 'repair catalogs';

  @override
  Future<int> execute(CliContext ctx) async {
    return ok(
      ctx,
      RepairCatalogs.catalogs
          .map(
            (c) => <String, dynamic>{
              'id': c.id,
              'title': c.title,
              'subtitle': c.subtitle,
              'department': c.department,
              'processId': c.processId,
            },
          )
          .toList(),
    );
  }
}

class _RepairOrdersCommand extends ChilleastCommand {
  _RepairOrdersCommand(super.contextProvider) {
    argParser
      ..addFlag('ongoing', defaultsTo: true, help: 'Fetch ongoing orders (use --no-ongoing for completed).')
      ..addFlag('draft', defaultsTo: false, help: 'Fetch draft orders.')
      ..addOption('page', defaultsTo: '1', help: 'Page number.')
      ..addOption('size', defaultsTo: '20', help: 'Page size.');
  }

  @override
  String get name => 'orders';

  @override
  String get description => 'Fetch campus repair orders.';

  @override
  String get commandPath => 'repair orders';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final orders = await ctx.api.repair.fetchOrders(
      ongoing: argResults?.flag('ongoing') ?? true,
      isDraft: argResults?.flag('draft') ?? false,
      pageIndex: optionalIntOption('page') ?? 1,
      pageSize: optionalIntOption('size') ?? 20,
    );
    return ok(ctx, orders.map(_repairOrderToJson).toList());
  }
}

class _RepairDetailCommand extends ChilleastCommand {
  _RepairDetailCommand(super.contextProvider) {
    argParser.addOption('id', help: 'Repair order ID.', mandatory: true);
  }

  @override
  String get name => 'detail';

  @override
  String get description => 'Fetch detailed info for a repair order.';

  @override
  String get commandPath => 'repair detail';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final order = await ctx.api.repair.fetchOrderDetailById(requireOption('id'));
    return ok(ctx, _repairOrderToJson(order));
  }
}

class _RepairCancelCommand extends ChilleastCommand {
  _RepairCancelCommand(super.contextProvider) {
    argParser.addOption('id', help: 'Repair order ID.', mandatory: true);
  }

  @override
  String get name => 'cancel';

  @override
  String get description => 'Cancel a pending repair order.';

  @override
  String get commandPath => 'repair cancel';

  @override
  CommandRisk get risk => CommandRisk.writeSensitive;

  @override
  Future<int> execute(CliContext ctx) async {
    final id = requireOption('id');
    if (!checkSensitiveGuard(
      ctx,
      action: commandPath,
      preview: <String, dynamic>{'orderId': id},
    )) {
      return 0;
    }
    await ensureAuth(ctx);
    final order = await ctx.api.repair.fetchOrderDetailById(id);
    final cancelled = await ctx.api.repair.cancelOrder(order);
    return ok(ctx, <String, dynamic>{'cancelled': cancelled, 'orderId': id});
  }
}

Map<String, dynamic> _repairOrderToJson(RepairOrder o) => <String, dynamic>{
      'id': o.id,
      'code': o.code,
      'title': o.title,
      'description': o.description,
      'catalog': o.catalog,
      'status': o.status,
      'statusId': o.statusId,
      'department': o.department,
      'applicant': o.applicant,
      'handler': o.handler,
      'currentNode': o.currentNode,
      if (o.createdAt != null) 'createdAt': o.createdAt!.toIso8601String(),
      if (o.closedAt != null) 'closedAt': o.closedAt!.toIso8601String(),
    };

// ---------------------------------------------------------------------------
// Leave (XGXT)
// ---------------------------------------------------------------------------

class LeaveCommand extends Command<int> {
  LeaveCommand(Future<CliContext> Function() contextProvider) {
    addSubcommand(_LeaveTypesCommand(contextProvider));
    addSubcommand(_LeaveRegionsCommand(contextProvider));
    addSubcommand(_LeaveCalcCommand(contextProvider));
    addSubcommand(_LeaveListCommand(contextProvider));
    addSubcommand(_LeaveDetailCommand(contextProvider));
    addSubcommand(_LeaveSubmitCommand(contextProvider));
    addSubcommand(_LeaveDeleteCommand(contextProvider));
  }

  @override
  String get name => 'leave';

  @override
  String get description => 'Query and manage student leave applications (XGXT).';
}

class _LeaveTypesCommand extends ChilleastCommand {
  _LeaveTypesCommand(super.contextProvider);

  @override
  String get name => 'types';

  @override
  String get description => 'Fetch leave type dictionary items.';

  @override
  String get commandPath => 'leave types';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    return ok(ctx, await ctx.api.leave.fetchTypes());
  }
}

class _LeaveRegionsCommand extends ChilleastCommand {
  _LeaveRegionsCommand(super.contextProvider);

  @override
  String get name => 'regions';

  @override
  String get description => 'Fetch the 3-level region tree for leave applications.';

  @override
  String get commandPath => 'leave regions';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    return ok(ctx, await ctx.api.leave.fetchRegions());
  }
}

class _LeaveCalcCommand extends ChilleastCommand {
  _LeaveCalcCommand(super.contextProvider) {
    argParser
      ..addOption('start', help: 'Start time (yyyy-MM-dd HH:mm).', mandatory: true)
      ..addOption('end', help: 'End time (yyyy-MM-dd HH:mm).', mandatory: true);
  }

  @override
  String get name => 'calc';

  @override
  String get description => 'Calculate leave duration between start and end.';

  @override
  String get commandPath => 'leave calc';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final duration = await ctx.api.leave.calculate(
      requireOption('start'),
      requireOption('end'),
    );
    return ok(ctx, duration);
  }
}

class _LeaveListCommand extends ChilleastCommand {
  _LeaveListCommand(super.contextProvider);

  @override
  String get name => 'list';

  @override
  String get description => 'List student leave records.';

  @override
  String get commandPath => 'leave list';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    return ok(ctx, await ctx.api.leave.fetchList());
  }
}

class _LeaveDetailCommand extends ChilleastCommand {
  _LeaveDetailCommand(super.contextProvider) {
    argParser.addOption('id', help: 'Leave record ID.', mandatory: true);
  }

  @override
  String get name => 'detail';

  @override
  String get description => 'Fetch detail for a single leave record.';

  @override
  String get commandPath => 'leave detail';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    return ok(ctx, await ctx.api.leave.fetchRecord(requireOption('id')));
  }
}

class _LeaveSubmitCommand extends ChilleastCommand {
  _LeaveSubmitCommand(super.contextProvider) {
    argParser
      ..addOption('fields-json', help: 'JSON object of leave form fields.', mandatory: true)
      ..addOption('attachment', help: 'Optional attachment file path.');
  }

  @override
  String get name => 'submit';

  @override
  String get description => 'Submit a student leave application.';

  @override
  String get commandPath => 'leave submit';

  @override
  CommandRisk get risk => CommandRisk.writeSensitive;

  @override
  Future<int> execute(CliContext ctx) async {
    final rawFields = jsonDecode(requireOption('fields-json'));
    if (rawFields is! Map) {
      throw UsageException('--fields-json must be a JSON object.', usage);
    }
    final fields = rawFields.map((k, v) => MapEntry(k.toString(), v.toString()));
    final attachmentPath = argResults?.option('attachment');

    if (!checkSensitiveGuard(
      ctx,
      action: commandPath,
      preview: <String, dynamic>{
        'fields': fields,
        if (attachmentPath != null) 'attachment': attachmentPath,
      },
    )) {
      return 0;
    }

    List<int>? bytes;
    String? filename;
    if (attachmentPath != null && attachmentPath.isNotEmpty) {
      final file = File(attachmentPath);
      bytes = await file.readAsBytes();
      filename = file.uri.pathSegments.last;
    }

    await ensureAuth(ctx);
    await ctx.api.leave.submit(
      fields: fields,
      attachmentBytes: bytes,
      attachmentFilename: filename,
    );
    return ok(ctx, <String, dynamic>{'submitted': true});
  }
}

class _LeaveDeleteCommand extends ChilleastCommand {
  _LeaveDeleteCommand(super.contextProvider) {
    argParser.addOption('id', help: 'Leave record ID.', mandatory: true);
  }

  @override
  String get name => 'delete';

  @override
  String get description => 'Delete (cancel) a pending leave record.';

  @override
  String get commandPath => 'leave delete';

  @override
  CommandRisk get risk => CommandRisk.writeSensitive;

  @override
  Future<int> execute(CliContext ctx) async {
    final id = requireOption('id');
    if (!checkSensitiveGuard(
      ctx,
      action: commandPath,
      preview: <String, dynamic>{'leaveId': id},
    )) {
      return 0;
    }
    await ensureAuth(ctx);
    await ctx.api.leave.delete(id);
    return ok(ctx, <String, dynamic>{'deleted': true, 'id': id});
  }
}

// ---------------------------------------------------------------------------
// Questionnaire (XGXT)
// ---------------------------------------------------------------------------

class QuestionnaireCommand extends Command<int> {
  QuestionnaireCommand(Future<CliContext> Function() contextProvider) {
    addSubcommand(_QuestionnaireListCommand(contextProvider));
    addSubcommand(_QuestionnaireDetailCommand(contextProvider));
    addSubcommand(_QuestionnaireSubmitCommand(contextProvider));
  }

  @override
  String get name => 'questionnaire';

  @override
  String get description => 'Query and submit XGXT campus questionnaires.';
}

class _QuestionnaireListCommand extends ChilleastCommand {
  _QuestionnaireListCommand(super.contextProvider);

  @override
  String get name => 'list';

  @override
  String get description => 'List available questionnaires.';

  @override
  String get commandPath => 'questionnaire list';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    return ok(ctx, await ctx.api.questionnaire.fetchList());
  }
}

class _QuestionnaireDetailCommand extends ChilleastCommand {
  _QuestionnaireDetailCommand(super.contextProvider) {
    argParser.addOption('id', help: 'Questionnaire ID.', mandatory: true);
  }

  @override
  String get name => 'detail';

  @override
  String get description => 'Fetch full question list for a questionnaire.';

  @override
  String get commandPath => 'questionnaire detail';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final id = requireOption('id');
    final list = await ctx.api.questionnaire.fetchList();
    final item = list.where((q) => q.dm == id).firstOrNull;
    if (item == null) {
      throw UsageException('Questionnaire "$id" not found.', usage);
    }
    final detail = await ctx.api.questionnaire.fetchDetail(item);
    return ok(ctx, detail);
  }
}

class _QuestionnaireSubmitCommand extends ChilleastCommand {
  _QuestionnaireSubmitCommand(super.contextProvider) {
    argParser
      ..addOption('id', help: 'Questionnaire ID.', mandatory: true)
      ..addOption('answers-json', help: 'JSON object mapping question IDs to answers.', mandatory: true);
  }

  @override
  String get name => 'submit';

  @override
  String get description => 'Submit answers for a questionnaire.';

  @override
  String get commandPath => 'questionnaire submit';

  @override
  CommandRisk get risk => CommandRisk.writeSensitive;

  @override
  Future<int> execute(CliContext ctx) async {
    final id = requireOption('id');
    final decoded = jsonDecode(requireOption('answers-json'));
    if (decoded is! Map) {
      throw UsageException('--answers-json must be a JSON object.', usage);
    }
    final answers = Map<String, dynamic>.from(decoded);
    if (!checkSensitiveGuard(
      ctx,
      action: commandPath,
      preview: <String, dynamic>{'questionnaireId': id, 'answers': answers},
    )) {
      return 0;
    }

    await ensureAuth(ctx);
    final list = await ctx.api.questionnaire.fetchList();
    final item = list.where((q) => q.dm == id).firstOrNull;
    if (item == null) {
      throw UsageException('Questionnaire "$id" not found.', usage);
    }
    final detail = await ctx.api.questionnaire.fetchDetail(item);
    await ctx.api.questionnaire.submit(detail: detail, answers: answers);
    return ok(ctx, <String, dynamic>{'submitted': true, 'questionnaireId': id});
  }
}
