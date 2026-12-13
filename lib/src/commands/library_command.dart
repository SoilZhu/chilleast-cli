import 'package:args/command_runner.dart';
import 'package:chilleast_core/chilleast_core.dart';

import '../context/cli_context.dart';
import 'base_command.dart';

// ---------------------------------------------------------------------------
// Library Seat Reservation
// ---------------------------------------------------------------------------

class LibraryCommand extends Command<int> {
  LibraryCommand(Future<CliContext> Function() contextProvider) {
    addSubcommand(_LibraryIndexCommand(contextProvider));
    addSubcommand(_LibraryRoomsCommand(contextProvider));
    addSubcommand(_LibrarySeatsCommand(contextProvider));
    addSubcommand(_LibraryMatchCommand(contextProvider));
    addSubcommand(_LibraryReserveCommand(contextProvider));
    addSubcommand(_LibraryQuickReserveCommand(contextProvider));
    addSubcommand(_LibraryCancelCommand(contextProvider));
    addSubcommand(_LibrarySignInCommand(contextProvider));
    addSubcommand(_LibrarySignBackCommand(contextProvider));
    addSubcommand(_LibraryHistoryCommand(contextProvider));
  }

  @override
  String get name => 'library';

  @override
  String get description => 'Query library rooms/seats and manage seat reservations.';
}

class _LibraryIndexCommand extends ChilleastCommand {
  _LibraryIndexCommand(super.contextProvider);

  @override
  String get name => 'status';

  @override
  String get description => 'Fetch current and recent library seat reservations.';

  @override
  String get commandPath => 'library status';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final index = await ctx.api.library.fetchIndexData();
    return ok(ctx, <String, dynamic>{
      'activeReservation': index.activeReservation?.toJson(),
      'curReserves': index.curReserves.map((r) => r.toJson()).toList(),
      'nearReserves': index.nearReserves.map((r) => r.toJson()).toList(),
    });
  }
}

class _LibraryRoomsCommand extends ChilleastCommand {
  _LibraryRoomsCommand(super.contextProvider) {
    argParser.addOption('day', help: 'Target date (yyyy-MM-dd).', mandatory: true);
  }

  @override
  String get name => 'rooms';

  @override
  String get description => 'List reading rooms available on the given day.';

  @override
  String get commandPath => 'library rooms';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final rooms = await ctx.api.library.fetchRoomList(day: requireOption('day'));
    return ok(
      ctx,
      rooms
          .map(
            (r) => <String, dynamic>{
              'id': r.id,
              'name': r.displayName,
              'building': r.firstLevelName,
              'floor': r.floorName,
              'capacity': r.capacity,
            },
          )
          .toList(),
    );
  }
}

class _LibrarySeatsCommand extends ChilleastCommand {
  _LibrarySeatsCommand(super.contextProvider) {
    argParser
      ..addOption('room', help: 'Reading room ID.', mandatory: true)
      ..addOption('day', help: 'Target date (yyyy-MM-dd).', mandatory: true)
      ..addOption('start', help: 'Start time (HH:mm).', mandatory: true)
      ..addOption('end', help: 'End time (HH:mm).', mandatory: true);
  }

  @override
  String get name => 'seats';

  @override
  String get description => 'Fetch occupied and available seats for a reading room.';

  @override
  String get commandPath => 'library seats';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final roomId = requireIntOption('room');
    final grid = await ctx.api.library.fetchSeatGrid(roomId: roomId);
    final used = await ctx.api.library.fetchUsedSeats(
      roomId: roomId,
      day: requireOption('day'),
      startTime: requireOption('start'),
      endTime: requireOption('end'),
    );
    return ok(ctx, <String, dynamic>{
      'roomId': roomId,
      'totalSeats': grid.seats.length,
      'usedSeats': used.toList()..sort(),
      'availableSeats': grid.seats
          .map((s) => s.seatNum)
          .where((seatNum) => !used.contains(seatNum))
          .toList(),
    });
  }
}

class _LibraryMatchCommand extends ChilleastCommand {
  _LibraryMatchCommand(super.contextProvider) {
    argParser
      ..addOption('start', help: 'Start time (HH:mm).', mandatory: true)
      ..addOption('end', help: 'End time (HH:mm).', mandatory: true)
      ..addOption('building', defaultsTo: '', help: 'First-level building name.')
      ..addOption('floor', defaultsTo: '', help: 'Second-level floor name.')
      ..addOption('room', defaultsTo: '', help: 'Third-level room name.');
  }

  @override
  String get name => 'match';

  @override
  String get description => 'Match an available seat for quick reservation.';

  @override
  String get commandPath => 'library match';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final matched = await ctx.api.library.matchSeat(
      startTime: requireOption('start'),
      endTime: requireOption('end'),
      firstLevelName: argResults?.option('building') ?? '',
      secondLevelName: argResults?.option('floor') ?? '',
      thirdLevelName: argResults?.option('room') ?? '',
    );
    return ok(ctx, matched);
  }
}

class _LibraryReserveCommand extends ChilleastCommand {
  _LibraryReserveCommand(super.contextProvider) {
    argParser
      ..addOption('room', help: 'Reading room ID.', mandatory: true)
      ..addOption('seat', help: 'Seat number.', mandatory: true)
      ..addOption('day', help: 'Date (yyyy-MM-dd).', mandatory: true)
      ..addOption('start', help: 'Start time (HH:mm).', mandatory: true)
      ..addOption('end', help: 'End time (HH:mm).', mandatory: true);
  }

  @override
  String get name => 'reserve';

  @override
  String get description => 'Submit a library seat reservation.';

  @override
  String get commandPath => 'library reserve';

  @override
  CommandRisk get risk => CommandRisk.writeSafe;

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final res = await ctx.api.library.submitReservation(
      roomId: requireIntOption('room'),
      seatNum: requireOption('seat'),
      day: requireOption('day'),
      startTime: requireOption('start'),
      endTime: requireOption('end'),
    );
    return ok(ctx, res);
  }
}

class _LibraryQuickReserveCommand extends ChilleastCommand {
  _LibraryQuickReserveCommand(super.contextProvider) {
    argParser
      ..addOption('room', help: 'Reading room ID.', mandatory: true)
      ..addOption('seat', help: 'Seat number.', mandatory: true)
      ..addOption('day', help: 'Date (yyyy-MM-dd).', mandatory: true)
      ..addOption('start', help: 'Start time (HH:mm).', mandatory: true)
      ..addOption('end', help: 'End time (HH:mm).', mandatory: true);
  }

  @override
  String get name => 'quick-reserve';

  @override
  String get description => 'Submit a quick-matched library seat reservation.';

  @override
  String get commandPath => 'library quick-reserve';

  @override
  CommandRisk get risk => CommandRisk.writeSafe;

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final res = await ctx.api.library.submitQuickReservation(
      roomId: requireIntOption('room'),
      seatNum: requireOption('seat'),
      day: requireOption('day'),
      startTime: requireOption('start'),
      endTime: requireOption('end'),
    );
    return ok(ctx, res);
  }
}

class _LibraryCancelCommand extends ChilleastCommand {
  _LibraryCancelCommand(super.contextProvider) {
    argParser.addOption('id', help: 'Reservation ID.', mandatory: true);
  }

  @override
  String get name => 'cancel';

  @override
  String get description => 'Cancel an active library seat reservation.';

  @override
  String get commandPath => 'library cancel';

  @override
  CommandRisk get risk => CommandRisk.writeSensitive;

  @override
  Future<int> execute(CliContext ctx) async {
    final reserveId = requireIntOption('id');
    if (!checkSensitiveGuard(
      ctx,
      action: commandPath,
      preview: <String, dynamic>{'reserveId': reserveId},
    )) {
      return 0;
    }
    await ensureAuth(ctx);
    final cancelled = await ctx.api.library.cancelReservation(reserveId);
    return ok(ctx, <String, dynamic>{
      'cancelled': cancelled,
      'reserveId': reserveId,
    });
  }
}

class _LibrarySignInCommand extends ChilleastCommand {
  _LibrarySignInCommand(super.contextProvider) {
    argParser.addOption('id', help: 'Optional reservation ID (defaults to active).');
  }

  @override
  String get name => 'sign-in';

  @override
  String get description => 'Sign in to an active library seat reservation.';

  @override
  String get commandPath => 'library sign-in';

  @override
  CommandRisk get risk => CommandRisk.writeSafe;

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final index = await ctx.api.library.fetchIndexData();
    final targetId = optionalIntOption('id');
    final target = targetId != null
        ? index.curReserves.where((r) => r.id == targetId).firstOrNull
        : index.activeReservation;
    if (target == null) {
      throw UsageException('No matching active seat reservation found.', usage);
    }
    final signedIn = await ctx.api.library.signInSeat(target);
    return ok(ctx, <String, dynamic>{
      'signedIn': signedIn,
      'reserveId': target.id,
      'seatNum': target.seatNum,
    });
  }
}

class _LibrarySignBackCommand extends ChilleastCommand {
  _LibrarySignBackCommand(super.contextProvider) {
    argParser
      ..addOption('id', help: 'Optional reservation ID (defaults to active).')
      ..addOption('object-id', help: 'Optional Chaoxing objectId.');
  }

  @override
  String get name => 'sign-back';

  @override
  String get description => 'Release (sign back) a seated library reservation.';

  @override
  String get commandPath => 'library sign-back';

  @override
  CommandRisk get risk => CommandRisk.writeSensitive;

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final index = await ctx.api.library.fetchIndexData();
    final targetId = optionalIntOption('id');
    final target = targetId != null
        ? index.curReserves.where((r) => r.id == targetId).firstOrNull
        : index.activeReservation;
    if (target == null) {
      throw UsageException('No matching active seat reservation found.', usage);
    }
    if (!checkSensitiveGuard(
      ctx,
      action: commandPath,
      preview: <String, dynamic>{
        'reserveId': target.id,
        'seatNum': target.seatNum,
        'roomName': target.thirdLevelName,
      },
    )) {
      return 0;
    }
    final released = await ctx.api.library.signBackSeat(
      target,
      objectId: argResults?.option('object-id'),
    );
    return ok(ctx, <String, dynamic>{
      'released': released,
      'reserveId': target.id,
    });
  }
}

class _LibraryHistoryCommand extends ChilleastCommand {
  _LibraryHistoryCommand(super.contextProvider) {
    argParser
      ..addOption('since', help: 'Optional ISO-8601 date/time cutoff (e.g. 2026-12-01).')
      ..addOption('page-size', defaultsTo: '20', help: 'Page size (default 20).')
      ..addOption('type', defaultsTo: '-1', help: 'Reservation type filter (default -1).')
      ..addOption('max-pages', defaultsTo: '50', help: 'Max pages to fetch when --index-id is omitted.')
      ..addOption('index-id', help: 'Optional cursor ID to fetch a single page.');
  }

  @override
  String get name => 'history';

  @override
  String get description => 'Fetch paginated library seat reservation history.';

  @override
  String get commandPath => 'library history';

  @override
  List<CommandParamSpec> get params => const <CommandParamSpec>[
        CommandParamSpec(
          name: 'since',
          type: 'string',
          description: 'Optional ISO-8601 date/time cutoff (e.g. 2026-12-01).',
        ),
        CommandParamSpec(
          name: 'page-size',
          type: 'integer',
          description: 'Page size.',
          defaultValue: 20,
        ),
        CommandParamSpec(
          name: 'type',
          type: 'integer',
          description: 'Reservation type filter.',
          defaultValue: -1,
        ),
        CommandParamSpec(
          name: 'max-pages',
          type: 'integer',
          description: 'Maximum pages to fetch when --index-id is omitted.',
          defaultValue: 50,
        ),
        CommandParamSpec(
          name: 'index-id',
          type: 'integer',
          description: 'Cursor ID for single-page fetch.',
        ),
      ];

  @override
  Future<int> execute(CliContext ctx) async {
    final sinceRaw = argResults?.option('since')?.trim();
    DateTime? since;
    if (sinceRaw != null && sinceRaw.isNotEmpty) {
      since = DateTime.tryParse(sinceRaw);
      if (since == null) {
        throw UsageException('Invalid ISO-8601 date/time for --since: $sinceRaw', usage);
      }
    }
    final pageSize = optionalIntOption('page-size') ?? 20;
    final type = optionalIntOption('type') ?? -1;
    final maxPages = optionalIntOption('max-pages') ?? 50;
    final indexId = optionalIntOption('index-id');

    await ensureAuth(ctx);
    if (indexId != null) {
      final page = await ctx.api.library.fetchReserveHistoryPage(
        indexId: indexId,
        pageSize: pageSize,
        type: type,
      );
      return ok(ctx, <String, dynamic>{
        'records': page.records.map((r) => r.toJson()).toList(),
        'hasNextPage': page.hasNextPage,
        'nextIndexId': page.nextIndexId,
      });
    }

    final records = await ctx.api.library.fetchReserveHistory(
      since: since,
      pageSize: pageSize,
      type: type,
      maxPages: maxPages,
    );
    return ok(ctx, records);
  }
}

// ---------------------------------------------------------------------------
// OPAC Books
// ---------------------------------------------------------------------------

class BooksCommand extends Command<int> {
  BooksCommand(Future<CliContext> Function() contextProvider) {
    addSubcommand(_BooksSearchCommand(contextProvider));
    addSubcommand(_BooksDetailCommand(contextProvider));
    addSubcommand(_BooksBorrowingCommand(contextProvider));
    addSubcommand(_BooksRenewCommand(contextProvider));
  }

  @override
  String get name => 'books';

  @override
  String get description => 'Search HUNAU OPAC library holdings and manage borrowed books.';
}

class _BooksSearchCommand extends ChilleastCommand {
  _BooksSearchCommand(super.contextProvider) {
    argParser
      ..addOption('keyword', help: 'Search keyword.', mandatory: true)
      ..addOption(
        'type',
        defaultsTo: 'title',
        allowed: const <String>['title', 'author', 'isbn', 'callNumber', 'all'],
        help: 'Search field type.',
      );
  }

  @override
  String get name => 'search';

  @override
  String get description => 'Search library OPAC catalog.';

  @override
  String get commandPath => 'books search';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final res = await ctx.api.libraryBooks.searchBooks(
      keyword: requireOption('keyword'),
      searchType: argResults?.option('type') ?? 'title',
    );
    return ok(ctx, <String, dynamic>{
      'totalCount': res.totalCount,
      'totalPages': res.totalPages,
      'books': res.books
          .map(
            (b) => <String, dynamic>{
              'title': b.title,
              'author': b.author,
              'callNumber': b.callNumber,
              'isbn': b.isbn,
              'publisher': b.publisher,
              'publishYear': b.publishYear,
              'detailParam': b.detailParam,
              'mainKey': b.mainKey,
            },
          )
          .toList(),
    });
  }
}

class _BooksDetailCommand extends ChilleastCommand {
  _BooksDetailCommand(super.contextProvider) {
    argParser
      ..addOption('detail-param', help: 'Book detailParam from search results.', mandatory: true)
      ..addOption('title', defaultsTo: '', help: 'Optional book title.')
      ..addOption('main-key', defaultsTo: '', help: 'Optional mainKey.');
  }

  @override
  String get name => 'detail';

  @override
  String get description => 'Fetch physical holdings and metadata for a library book.';

  @override
  String get commandPath => 'books detail';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final detail = await ctx.api.libraryBooks.fetchBookDetail(
      LibraryBook(
        detailParam: requireOption('detail-param'),
        title: argResults?.option('title') ?? '',
        mainKey: argResults?.option('main-key') ?? '',
      ),
    );
    return ok(ctx, <String, dynamic>{
      'title': detail.title,
      'author': detail.author,
      'isbn': detail.isbn,
      'callNumber': detail.callNumber,
      'totalCount': detail.totalCount,
      'holdings': detail.holdings
          .map(
            (h) => <String, dynamic>{
              'barcode': h.barcode,
              'location': h.location,
              'status': h.status,
              'volume': h.volume,
              'isAvailable': h.isAvailable,
            },
          )
          .toList(),
    });
  }
}

class _BooksBorrowingCommand extends ChilleastCommand {
  _BooksBorrowingCommand(super.contextProvider);

  @override
  String get name => 'borrowing';

  @override
  String get description => 'List currently borrowed OPAC books.';

  @override
  String get commandPath => 'books borrowing';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final status = await ctx.api.libraryBooks.getBorrowingRecords();
    return ok(ctx, <String, dynamic>{
      'totalCount': status.totalCount,
      'statusTitle': status.statusTitle,
      'sn': status.sn,
      'token': status.token,
      'records': status.records
          .map(
            (r) => <String, dynamic>{
              'title': r.title,
              'author': r.author,
              'barcode': r.barcode,
              'callNumber': r.callNumber,
              'location': r.location,
              'borrowDate': r.borrowDate,
              'dueDate': r.dueDate,
              'renewCount': r.renewCount,
              'canRenew': r.canRenew,
              if (r.renewParam.isNotEmpty) 'renewParam': r.renewParam,
            },
          )
          .toList(),
    });
  }
}

class _BooksRenewCommand extends ChilleastCommand {
  _BooksRenewCommand(super.contextProvider) {
    argParser
      ..addOption('sn', help: 'Borrowing status sn.', mandatory: true)
      ..addOption('token', help: 'Borrowing status token.', mandatory: true)
      ..addOption('renew-param', help: 'Record renewParam.', mandatory: true);
  }

  @override
  String get name => 'renew';

  @override
  String get description => 'Renew a borrowed book via OPAC.';

  @override
  String get commandPath => 'books renew';

  @override
  CommandRisk get risk => CommandRisk.writeSafe;

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final res = await ctx.api.libraryBooks.renewBook(
      sn: requireOption('sn'),
      token: requireOption('token'),
      renewParam: requireOption('renew-param'),
    );
    return ok(ctx, <String, dynamic>{
      'success': res.success,
      'message': res.message,
      if (res.dueDate != null) 'dueDate': res.dueDate,
      if (res.renewDate != null) 'renewDate': res.renewDate,
      if (res.renewTimes != null) 'renewTimes': res.renewTimes,
    });
  }
}
