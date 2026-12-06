import 'package:args/command_runner.dart';

import '../context/cli_context.dart';
import 'base_command.dart';

// ---------------------------------------------------------------------------
// Scores
// ---------------------------------------------------------------------------

class ScoresCommand extends Command<int> {
  ScoresCommand(Future<CliContext> Function() contextProvider) {
    addSubcommand(_ScoresSemestersCommand(contextProvider));
    addSubcommand(_ScoresListCommand(contextProvider));
  }

  @override
  String get name => 'scores';

  @override
  String get description => 'Query semesters and course grades.';
}

class _ScoresSemestersCommand extends ChilleastCommand {
  _ScoresSemestersCommand(super.contextProvider);

  @override
  String get name => 'semesters';

  @override
  String get description => 'List available semesters from YDJWXT.';

  @override
  String get commandPath => 'scores semesters';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final semesters = await ctx.api.scores.fetchSemesterList();
    return ok(
      ctx,
      semesters
          .map(
            (s) => <String, dynamic>{
              'id': s.id,
              'name': s.name,
              'isActive': s.isActive,
            },
          )
          .toList(),
    );
  }
}

class _ScoresListCommand extends ChilleastCommand {
  _ScoresListCommand(super.contextProvider) {
    argParser.addOption(
      'semester',
      help: 'Semester ID (e.g. 2025-2026-1). Defaults to the active semester.',
    );
  }

  @override
  String get name => 'list';

  @override
  String get description => 'Fetch course scores for a semester.';

  @override
  String get commandPath => 'scores list';

  @override
  List<CommandParamSpec> get params => const <CommandParamSpec>[
        CommandParamSpec(
          name: 'semester',
          type: 'string',
          description: 'Semester ID (defaults to active semester).',
        ),
      ];

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    var semester = argResults?.option('semester')?.trim();
    if (semester == null || semester.isEmpty) {
      final semesters = await ctx.api.scores.fetchSemesterList();
      if (semesters.isEmpty) {
        return ok(ctx, const <Map<String, dynamic>>[]);
      }
      final active = semesters.where((s) => s.isActive).firstOrNull;
      semester = (active ?? semesters.first).id;
    }

    final scores = await ctx.api.scores.fetchScores(semester: semester);
    return ok(
      ctx,
      scores
          .map(
            (s) => <String, dynamic>{
              'courseName': s.courseName,
              'score': s.score,
              if (s.credit != null) 'credit': s.credit,
              if (s.dailyScore != null) 'dailyScore': s.dailyScore,
              if (s.examType != null) 'examType': s.examType,
              if (s.curriculumAttributes != null)
                'curriculumAttributes': s.curriculumAttributes,
              if (s.courseNature != null) 'courseNature': s.courseNature,
              if (s.courseCode != null) 'courseCode': s.courseCode,
              if (s.id != null) 'id': s.id,
            },
          )
          .toList(),
      meta: <String, dynamic>{'semester': semester},
    );
  }
}

// ---------------------------------------------------------------------------
// Exams
// ---------------------------------------------------------------------------

class ExamsCommand extends Command<int> {
  ExamsCommand(Future<CliContext> Function() contextProvider) {
    addSubcommand(_ExamsListCommand(contextProvider));
  }

  @override
  String get name => 'exams';

  @override
  String get description => 'Query upcoming exam schedules.';
}

class _ExamsListCommand extends ChilleastCommand {
  _ExamsListCommand(super.contextProvider);

  @override
  String get name => 'list';

  @override
  String get description => 'List upcoming exams with resolved time and seat details.';

  @override
  String get commandPath => 'exams list';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final exams = await ctx.api.exams.fetchExams();
    return ok(ctx, exams);
  }
}

// ---------------------------------------------------------------------------
// Classrooms
// ---------------------------------------------------------------------------

class ClassroomsCommand extends Command<int> {
  ClassroomsCommand(Future<CliContext> Function() contextProvider) {
    addSubcommand(_ClassroomsOptionsCommand(contextProvider));
    addSubcommand(_ClassroomsBuildingsCommand(contextProvider));
    addSubcommand(_ClassroomsQueryCommand(contextProvider));
    addSubcommand(_ClassroomsBorrowCommand(contextProvider));
  }

  @override
  String get name => 'classrooms';

  @override
  String get description => 'Query empty classrooms and manage classroom borrow applications.';
}

class _ClassroomsOptionsCommand extends ChilleastCommand {
  _ClassroomsOptionsCommand(super.contextProvider) {
    argParser.addOption('campus', defaultsTo: '', help: 'Optional campus ID.');
  }

  @override
  String get name => 'options';

  @override
  String get description => 'Fetch available campuses, buildings, nodes, and room types.';

  @override
  String get commandPath => 'classrooms options';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final campusId = argResults?.option('campus') ?? '';
    final options = await ctx.api.classrooms.fetchOptions(campusId: campusId);
    return ok(ctx, <String, dynamic>{
      'campuses': options.campuses
          .map((e) => {'id': e.campusId, 'name': e.campusName})
          .toList(),
      'buildings': options.buildings
          .map((e) => {'id': e.buildingId, 'name': e.buildingName})
          .toList(),
      'nodes': options.nodes
          .map((e) => {'id': e.nodeId, 'name': e.nodeName})
          .toList(),
      'roomTypes':
          options.roomTypes.map((e) => {'code': e.code, 'name': e.name}).toList(),
      if (options.dateRange != null)
        'dateRange': <String, dynamic>{
          'startDate': options.dateRange!.startDate,
          'endDate': options.dateRange!.endDate,
        },
    });
  }
}

class _ClassroomsBuildingsCommand extends ChilleastCommand {
  _ClassroomsBuildingsCommand(super.contextProvider) {
    argParser.addOption('campus', defaultsTo: '', help: 'Optional campus ID.');
  }

  @override
  String get name => 'buildings';

  @override
  String get description => 'List teaching buildings.';

  @override
  String get commandPath => 'classrooms buildings';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final campusId = argResults?.option('campus') ?? '';
    final buildings = await ctx.api.classrooms.fetchBuildings(campusId: campusId);
    return ok(
      ctx,
      buildings
          .map((b) => <String, dynamic>{'id': b.buildingId, 'name': b.buildingName})
          .toList(),
    );
  }
}

class _ClassroomsQueryCommand extends ChilleastCommand {
  _ClassroomsQueryCommand(super.contextProvider) {
    argParser
      ..addOption('date', help: 'Target date (yyyy-MM-dd).', mandatory: true)
      ..addOption('node', help: 'Node/period ID.', mandatory: true)
      ..addOption('building', defaultsTo: '', help: 'Optional building ID.')
      ..addOption('type', defaultsTo: '', help: 'Optional room type code.');
  }

  @override
  String get name => 'query';

  @override
  String get description => 'Query available empty classrooms.';

  @override
  String get commandPath => 'classrooms query';

  @override
  List<CommandParamSpec> get params => const <CommandParamSpec>[
        CommandParamSpec(
          name: 'date',
          type: 'string',
          description: 'Date in yyyy-MM-dd.',
          required: true,
        ),
        CommandParamSpec(
          name: 'node',
          type: 'string',
          description: 'Time node ID from `classrooms options`.',
          required: true,
        ),
        CommandParamSpec(
          name: 'building',
          type: 'string',
          description: 'Optional building ID filter.',
        ),
        CommandParamSpec(
          name: 'type',
          type: 'string',
          description: 'Optional room type code filter.',
        ),
      ];

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final rooms = await ctx.api.classrooms.queryClassrooms(
      date: requireOption('date'),
      nodeId: requireOption('node'),
      buildingId: argResults?.option('building') ?? '',
      roomTypeCode: argResults?.option('type') ?? '',
    );
    return ok(ctx, rooms);
  }
}

class _ClassroomsBorrowCommand extends Command<int> {
  _ClassroomsBorrowCommand(Future<CliContext> Function() contextProvider) {
    addSubcommand(_ClassroomsBorrowConfigCommand(contextProvider));
    addSubcommand(_ClassroomsBorrowReviewersCommand(contextProvider));
    addSubcommand(_ClassroomsBorrowListCommand(contextProvider));
    addSubcommand(_ClassroomsBorrowRevokeCommand(contextProvider));
  }

  @override
  String get name => 'borrow';

  @override
  String get description => 'Classroom borrow configuration, records, and revocation.';
}

class _ClassroomsBorrowConfigCommand extends ChilleastCommand {
  _ClassroomsBorrowConfigCommand(super.contextProvider);

  @override
  String get name => 'config';

  @override
  String get description => 'Fetch classroom borrow rules and constraints.';

  @override
  String get commandPath => 'classrooms borrow config';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final cfg = await ctx.api.classrooms.fetchBorrowConfig();
    return ok(ctx, cfg);
  }
}

class _ClassroomsBorrowReviewersCommand extends ChilleastCommand {
  _ClassroomsBorrowReviewersCommand(super.contextProvider) {
    argParser.addOption('classroom', help: 'Classroom ID.', mandatory: true);
  }

  @override
  String get name => 'reviewers';

  @override
  String get description => 'List available reviewers for a classroom.';

  @override
  String get commandPath => 'classrooms borrow reviewers';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final reviewers = await ctx.api.classrooms.fetchBorrowReviewers(
      classroomId: requireOption('classroom'),
    );
    return ok(
      ctx,
      reviewers
          .map(
            (r) => <String, dynamic>{
              'id': r.userId,
              'name': r.userRealName,
              'account': r.userAccount,
            },
          )
          .toList(),
    );
  }
}

class _ClassroomsBorrowListCommand extends ChilleastCommand {
  _ClassroomsBorrowListCommand(super.contextProvider);

  @override
  String get name => 'list';

  @override
  String get description => 'List the current user classroom borrow applications.';

  @override
  String get commandPath => 'classrooms borrow list';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final records = await ctx.api.classrooms.fetchBorrowRecords();
    return ok(ctx, records);
  }
}

class _ClassroomsBorrowRevokeCommand extends ChilleastCommand {
  _ClassroomsBorrowRevokeCommand(super.contextProvider) {
    argParser
      ..addOption('shid', help: 'Approval/review ID (shid).', mandatory: true)
      ..addOption('jyid', help: 'Borrow application ID (jyid).', mandatory: true);
  }

  @override
  String get name => 'revoke';

  @override
  String get description => 'Revoke a pending classroom borrow application.';

  @override
  String get commandPath => 'classrooms borrow revoke';

  @override
  CommandRisk get risk => CommandRisk.writeSensitive;

  @override
  Future<int> execute(CliContext ctx) async {
    final shid = requireOption('shid');
    final jyid = requireOption('jyid');
    if (!checkSensitiveGuard(
      ctx,
      action: commandPath,
      preview: <String, dynamic>{'shid': shid, 'jyid': jyid},
    )) {
      return 0;
    }
    await ensureAuth(ctx);
    await ctx.api.classrooms.revokeBorrowApplication(shid: shid, jyid: jyid);
    return ok(ctx, <String, dynamic>{'revoked': true, 'shid': shid, 'jyid': jyid});
  }
}

// ---------------------------------------------------------------------------
// Homework
// ---------------------------------------------------------------------------

class HomeworkCommand extends Command<int> {
  HomeworkCommand(Future<CliContext> Function() contextProvider) {
    addSubcommand(_HomeworkListCommand(contextProvider));
  }

  @override
  String get name => 'homework';

  @override
  String get description => 'Query Chaoxing course homework.';
}

class _HomeworkListCommand extends ChilleastCommand {
  _HomeworkListCommand(super.contextProvider) {
    argParser.addOption(
      'student-id',
      help: 'Student ID (defaults to authenticated portal username).',
    );
  }

  @override
  String get name => 'list';

  @override
  String get description => 'Fetch homework items for the student.';

  @override
  String get commandPath => 'homework list';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final studentId = argResults?.option('student-id')?.trim();
    final resolvedId = (studentId != null && studentId.isNotEmpty)
        ? studentId
        : (ctx.api.sessionManager.identity?.username ??
            ctx.resolvedCredentials?.credentials.username ??
            '');
    if (resolvedId.isEmpty) {
      throw UsageException(
        'Cannot infer student ID; pass --student-id explicitly.',
        usage,
      );
    }
    final items = await ctx.api.homework.fetchHomeworkList(studentId: resolvedId);
    return ok(ctx, items, meta: <String, dynamic>{'studentId': resolvedId});
  }
}

// ---------------------------------------------------------------------------
// Notices
// ---------------------------------------------------------------------------

class NoticesCommand extends Command<int> {
  NoticesCommand(Future<CliContext> Function() contextProvider) {
    addSubcommand(_NoticesListCommand(contextProvider));
    addSubcommand(_NoticesDetailCommand(contextProvider));
    addSubcommand(_NoticesReadCommand(contextProvider));
  }

  @override
  String get name => 'notices';

  @override
  String get description => 'Query campus notices and mark notices as read.';
}

class _NoticesListCommand extends ChilleastCommand {
  _NoticesListCommand(super.contextProvider) {
    argParser
      ..addOption('last', help: 'Pagination cursor (lastValue).')
      ..addOption('year', help: 'Optional year filter.');
  }

  @override
  String get name => 'list';

  @override
  String get description => 'Fetch a page of campus notices.';

  @override
  String get commandPath => 'notices list';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final res = await ctx.api.notices.fetchMessageList(
      lastValue: argResults?.option('last'),
      year: optionalIntOption('year'),
    );
    return ok(ctx, <String, dynamic>{
      'hasMore': res.hasMore,
      'nextLastValue': res.nextLastValue,
      'notices': res.messages.map((n) => n.toJson()).toList(),
    });
  }
}

class _NoticesDetailCommand extends ChilleastCommand {
  _NoticesDetailCommand(super.contextProvider) {
    argParser.addOption('uuid', help: 'Notice UUID.', mandatory: true);
  }

  @override
  String get name => 'detail';

  @override
  String get description => 'Fetch detailed notice payload by UUID.';

  @override
  String get commandPath => 'notices detail';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final detail = await ctx.api.notices.fetchNoticeDetail(requireOption('uuid'));
    return ok(ctx, detail);
  }
}

class _NoticesReadCommand extends ChilleastCommand {
  _NoticesReadCommand(super.contextProvider) {
    argParser.addOption('id', help: 'Notice ID.', mandatory: true);
  }

  @override
  String get name => 'read';

  @override
  String get description => 'Mark a notice as read.';

  @override
  String get commandPath => 'notices read';

  @override
  CommandRisk get risk => CommandRisk.writeSafe;

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final id = requireOption('id');
    await ctx.api.notices.setNoticeRead(id);
    return ok(ctx, <String, dynamic>{'markedRead': true, 'id': id});
  }
}
