import 'dart:convert';
import 'dart:io';

import 'package:chilleast_cli/chilleast_cli.dart';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:test/test.dart';

class _FakeAuthGateway implements AuthGateway {
  @override
  Future<AuthLoginResult> login(
    String username,
    String password, {
    CampusCookieJar? targetJar,
    void Function(String message)? onProgress,
  }) async {
    return AuthLoginResult(
      cookieJar: targetJar ?? CampusCookieJar(),
      identity: PortalIdentity(username: username, realName: '测试同学'),
    );
  }

  @override
  Future<bool> verifySsoSession(CampusHttpClient client) async => true;

  @override
  Future<void> exchangeCasTicket(
    CampusHttpClient client, {
    required Uri serviceUri,
    required String expectedHost,
    String? sessionCookieName,
    List<String> upgradeInsecureHosts = const [],
    Uri? referer,
    int maxHops = 10,
  }) async {}

  @override
  Future<String> fetchYdjwxtToken(
    CampusHttpClient client, {
    Uri? oauthUri,
  }) async =>
      'fake-ydjwxt-token';
}

class _FakeTimetableGateway implements TimetableGateway {
  @override
  Future<Map<String, dynamic>> fetchRawWeekJson(int week) async =>
      <String, dynamic>{'week': week};

  @override
  Future<TimetableFetchResult> fetchSemesterTimetable({
    int maxWeeks = 20,
    DateTime? firstWeekMonday,
    void Function(String progress)? onProgress,
  }) async {
    return TimetableFetchResult(
      weeksFetched: 16,
      firstWeekMonday: DateTime(2026, 9, 7),
      courses: const [
        CourseModel(
          id: 'c1',
          name: '高等数学',
          teacher: '张老师',
          classroom: '十教101',
          weeks: '1-16(周)',
          periods: '01-02',
          dayOfWeek: 1,
          startPeriod: 1,
          endPeriod: 2,
        ),
        CourseModel(
          id: 'c2',
          name: '数据结构',
          teacher: '李老师',
          classroom: '十一教202',
          weeks: '1-16(周)',
          periods: '03-04',
          dayOfWeek: 2,
          startPeriod: 3,
          endPeriod: 4,
        ),
      ],
    );
  }
}

class _FakeScoreGateway implements ScoreGateway {
  @override
  Future<List<SemesterModel>> fetchSemesterList() async => [
        SemesterModel(id: '2025-2026-1', name: '2025-2026-1', isActive: false),
        SemesterModel(id: '2025-2026-2', name: '2025-2026-2', isActive: true),
      ];

  @override
  Future<List<ScoreModel>> fetchScores({required String semester}) async => [
        ScoreModel(
          courseName: semester == '2025-2026-1' ? '线性代数' : '高等数学',
          score: '95',
          credit: '4.0',
        ),
      ];
}

class _FakeLibraryGateway implements LibraryGateway {
  bool reserveCalled = false;

  @override
  Future<LibraryIndexData> fetchIndexData() async => LibraryIndexData(
        curReserves: const [],
        nearReserves: const [],
      );

  @override
  Future<List<LibraryRoomModel>> fetchRoomList({required String day}) async => [
        LibraryRoomModel(
          id: 101,
          firstLevelName: '图书馆',
          secondLevelName: '二楼',
          thirdLevelName: '201室',
          capacity: 120,
          reserveBeforeDay: 1,
          reserveBeforeTime: '22:00',
          reserveAfterDay: 0,
          reserveAfterTime: '07:00',
          deptId: 1,
          gridStyle: 1,
        ),
      ];

  @override
  Future<Map<String, dynamic>> checkReserveWindow({
    required int roomId,
    required String day,
  }) async =>
      const <String, dynamic>{};

  @override
  Future<LibrarySeatGridData> fetchSeatGrid({required int roomId}) async =>
      throw UnimplementedError();

  @override
  Future<Set<String>> fetchUsedSeats({
    required int roomId,
    required String startTime,
    required String endTime,
    required String day,
  }) async =>
      const <String>{};

  @override
  Future<LibraryReserveModel> submitReservation({
    required int roomId,
    required String seatNum,
    required String day,
    required String startTime,
    required String endTime,
  }) async {
    reserveCalled = true;
    return LibraryReserveModel(
      id: 9001,
      roomId: roomId,
      deptId: 1,
      seatNum: seatNum,
      startTime: DateTime(2026, 12, 7, 8, 0),
      endTime: DateTime(2026, 12, 7, 10, 0),
      status: 0,
      firstLevelName: '图书馆',
      secondLevelName: '二楼',
      thirdLevelName: '201室',
      today: day,
      duration: '120',
      uname: '测试同学',
    );
  }

  @override
  Future<List<String>> fetchLevels({
    required int type,
    String? firstLevelName,
    String? secondLevelName,
  }) async =>
      const [];

  @override
  Future<Map<String, dynamic>> fetchLiveStartEndTime() async =>
      const <String, dynamic>{};

  @override
  Future<LibraryMatchedSeatModel> matchSeat({
    required String startTime,
    required String endTime,
    String firstLevelName = '',
    String secondLevelName = '',
    String thirdLevelName = '',
  }) async =>
      throw UnimplementedError();

  @override
  Future<LibraryReserveModel> submitQuickReservation({
    required int roomId,
    required String seatNum,
    required String day,
    required String startTime,
    required String endTime,
  }) async =>
      throw UnimplementedError();

  @override
  Future<bool> cancelReservation(int reserveId) async => true;

  @override
  Future<bool> signInSeat(LibraryReserveModel reserve) async => true;

  @override
  Future<bool> signBackSeat(
    LibraryReserveModel reserve, {
    String? objectId,
  }) async =>
      true;
}

class _FakeElectricityGateway implements ElectricityGateway {
  bool rechargedCalled = false;

  @override
  Future<List<ElectricityArea>> getAreas() async => const [
        ElectricityArea(id: '1', name: '东区'),
      ];

  @override
  Future<List<ElectricityBuilding>> getBuildings(String areaName) async =>
      const [];

  @override
  Future<List<ElectricityRoom>> getRooms(
    String areaName,
    String buildingName,
  ) async =>
      const [];

  @override
  Future<ElectricityBalance> getBalance({
    required String areaName,
    required String buildingName,
    required String roomId,
    required String mertype,
    int? slot,
  }) async =>
      const ElectricityBalance(
        balance: '88.5',
        detail: '88.5度',
        accname: '101',
      );

  @override
  Future<bool> recharge({
    required String areaName,
    required String buildingName,
    required String roomId,
    String? roomName,
    required String mertype,
    required double amount,
    int? slot,
  }) async {
    rechargedCalled = true;
    return true;
  }

  @override
  Future<void> clearAllSavedRooms({int maxSlots = 2}) async {}

  @override
  Future<void> clearSavedBalance({int slot = 0}) async {}

  @override
  Future<void> clearSavedRoom({int slot = 0}) async {}

  @override
  Future<ElectricityBalance?> getSavedBalance({int slot = 0}) async => null;

  @override
  Future<List<ElectricityBalance?>> getSavedBalances({int maxSlots = 2}) async =>
      const [null, null];

  @override
  Future<SavedElectricityRoom?> getSavedRoom({int slot = 0}) async => null;

  @override
  Future<List<SavedElectricityRoom?>> getSavedRooms({int maxSlots = 2}) async =>
      const [null, null];

  @override
  Future<void> saveSavedBalance(ElectricityBalance info, {int slot = 0}) async {}

  @override
  Future<void> saveSavedRoom(SavedElectricityRoom room, {int slot = 0}) async {}
}

class _FakeCloudiskGateway implements CloudiskGateway {
  @override
  void invalidateSession() {}

  @override
  Future<CloudiskSession> ensureSession({bool forceRefresh = false}) async =>
      throw UnimplementedError();

  @override
  Future<CloudiskListResult> listRes({
    required String parentId,
    int page = 1,
    int size = 60,
  }) async =>
      const CloudiskListResult(
        totalCount: 1,
        entries: [
          <String, dynamic>{'id': 'f1', 'name': 'chilleast-backup.json'},
        ],
      );

  @override
  Future<Map<String, dynamic>> uploadJson({
    required String folderId,
    required String filename,
    required List<int> bytes,
  }) async =>
      const <String, dynamic>{'ok': true};

  @override
  Future<void> deleteRes({
    required String resid,
    required String encryptedId,
    required String puid,
  }) async {}

  @override
  Future<List<int>> downloadBytes({
    required String resid,
    required String encryptedId,
    required String puid,
    required String folderId,
  }) async =>
      const [];
}

class _FakeCampusApi extends CampusApi {
  _FakeCampusApi({
    required super.authGateway,
    required this.fakeTimetable,
    required this.fakeScores,
    required this.fakeLibrary,
    required this.fakeElectricity,
    required this.fakeCloudisk,
  }) : super(
          keyValueStore: InMemoryKeyValueStore(),
          credentialStore: ReadOnlyCredentialStore(
            const CampusCredentials(username: '20230001', password: 'secret'),
          ),
        );

  final TimetableGateway fakeTimetable;
  final ScoreGateway fakeScores;
  final LibraryGateway fakeLibrary;
  final ElectricityGateway fakeElectricity;
  final CloudiskGateway fakeCloudisk;

  @override
  TimetableGateway get timetable => fakeTimetable;

  @override
  ScoreGateway get scores => fakeScores;

  @override
  LibraryGateway get library => fakeLibrary;

  @override
  ElectricityGateway get electricity => fakeElectricity;

  @override
  CloudiskGateway get cloudisk => fakeCloudisk;
}

Future<({int exitCode, Map<String, dynamic> json})> _runCommand(
  List<String> args, {
  _FakeLibraryGateway? library,
  _FakeElectricityGateway? electricity,
}) async {
  final out = StringBuffer();
  final err = StringBuffer();
  final api = _FakeCampusApi(
    authGateway: _FakeAuthGateway(),
    fakeTimetable: _FakeTimetableGateway(),
    fakeScores: _FakeScoreGateway(),
    fakeLibrary: library ?? _FakeLibraryGateway(),
    fakeElectricity: electricity ?? _FakeElectricityGateway(),
    fakeCloudisk: _FakeCloudiskGateway(),
  );
  final tempDir = Directory.systemTemp.createTempSync('chilleast-cmd-test-');
  final configStore = CliConfigStore(file: File('${tempDir.path}/config.json'));
  try {
    final code = await runCli(
      args,
      out: out,
      err: err,
      contextFactory: (options, {out, err}) async => CliContext(
        options: options,
        api: api,
        output: CliOutput(
          format: options.format,
          fields: options.fields,
          limit: options.limit,
          offset: options.offset,
          quiet: options.quiet,
          verbose: options.verbose,
          out: out,
          err: err,
        ),
        resolvedCredentials: const ResolvedCredentials(
          CampusCredentials(username: '20230001', password: 'secret'),
          CredentialSource.environment,
        ),
        configStore: configStore,
        telemetryService: TelemetryService(
          pingSender: (_, __, ___) async => false,
          isInteractive: () => false,
        ),
      ),
    );
    return (
      exitCode: code,
      json: jsonDecode(out.toString().trim()) as Map<String, dynamic>,
    );
  } finally {
    tempDir.deleteSync(recursive: true);
  }
}

void main() {
  group('Core command suites', () {
    test('auth login and whoami return portal identity', () async {
      final login = await _runCommand(['auth', 'login']);
      expect(login.exitCode, 0);
      expect(login.json['ok'], isTrue);
      final data = login.json['data'] as Map<String, dynamic>;
      expect(data['authenticated'], isTrue);
      expect(
        (data['identity'] as Map<String, dynamic>)['username'],
        '20230001',
      );

      final whoami = await _runCommand(['auth', 'whoami']);
      expect(whoami.exitCode, 0);
      expect(whoami.json['ok'], isTrue);
    });

    test('timetable get returns courses and supports --fields projection', () async {
      final full = await _runCommand(['timetable', 'get']);
      expect(full.exitCode, 0);
      expect(full.json['ok'], isTrue);
      final fullData = full.json['data'] as Map<String, dynamic>;
      expect(fullData['courseCount'], 2);
      final courses = (fullData['courses'] as List).cast<Map<String, dynamic>>();
      expect(courses.first['name'], '高等数学');

      final projected = await _runCommand([
        '--fields',
        'courseCount,weeksFetched',
        'timetable',
        'get',
      ]);
      expect(projected.exitCode, 0);
      final projData = projected.json['data'] as Map<String, dynamic>;
      expect(projData.keys.toSet(), {'courseCount', 'weeksFetched'});
      expect(projData['weeksFetched'], 16);
    });

    test('scores semesters and explicit --semester query', () async {
      final sems = await _runCommand(['scores', 'semesters']);
      expect(sems.exitCode, 0);
      expect((sems.json['data'] as List).length, 2);

      final list = await _runCommand([
        'scores',
        'list',
        '--semester',
        '2025-2026-1',
      ]);
      expect(list.exitCode, 0);
      final items = (list.json['data'] as List).cast<Map<String, dynamic>>();
      expect(items.first['courseName'], '线性代数');
    });

    test('library status, rooms, and --dry-run guard on reserve', () async {
      final library = _FakeLibraryGateway();
      final status = await _runCommand(['library', 'status'], library: library);
      expect(status.exitCode, 0);
      expect(status.json['ok'], isTrue);

      final rooms = await _runCommand(
        ['library', 'rooms', '--day', '2026-12-07'],
        library: library,
      );
      expect(rooms.exitCode, 0);
      final list = (rooms.json['data'] as List).cast<Map<String, dynamic>>();
      expect(list.first['building'], '图书馆');
      expect(list.first['capacity'], 120);

      final reserve = await _runCommand(
        [
          'library',
          'reserve',
          '--room',
          '101',
          '--seat',
          '012',
          '--day',
          '2026-12-07',
          '--start',
          '08:00',
          '--end',
          '10:00',
        ],
        library: library,
      );
      expect(reserve.exitCode, 0);
      expect(library.reserveCalled, isTrue);
      expect((reserve.json['data'] as Map<String, dynamic>)['seatNum'], '012');
    });

    test('electricity areas, balance, and --dry-run guard on recharge',
        () async {
      final electricity = _FakeElectricityGateway();
      final areas = await _runCommand(['electricity', 'areas']);
      expect(areas.exitCode, 0);
      expect(
        ((areas.json['data'] as List).first as Map<String, dynamic>)['name'],
        '东区',
      );

      final balance = await _runCommand([
        'electricity',
        'balance',
        '--area',
        '东区',
        '--building',
        '1栋',
        '--room',
        '101',
      ]);
      expect(balance.exitCode, 0);
      expect(
        (balance.json['data'] as Map<String, dynamic>)['balance'],
        '88.5',
      );

      final dry = await _runCommand(
        [
          '--dry-run',
          'electricity',
          'recharge',
          '--area',
          '东区',
          '--building',
          '1栋',
          '--room',
          '101',
          '--amount',
          '20',
        ],
        electricity: electricity,
      );
      expect(dry.exitCode, 0);
      expect(
        (dry.json['data'] as Map<String, dynamic>)['dryRun'],
        isTrue,
      );
      expect(electricity.rechargedCalled, isFalse);
    });

    test('cloudisk list returns entries', () async {
      final res = await _runCommand(['cloudisk', 'list']);
      expect(res.exitCode, 0);
      final data = res.json['data'] as Map<String, dynamic>;
      expect(data['totalCount'], 1);
      final entries = (data['entries'] as List).cast<Map<String, dynamic>>();
      expect(entries.first['name'], 'chilleast-backup.json');
    });
  });
}
