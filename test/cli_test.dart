import 'dart:convert';
import 'dart:io';

import 'package:chilleast_cli/chilleast_cli.dart';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:test/test.dart';

class _FakeAuthGateway implements AuthGateway {
  _FakeAuthGateway({this.failWith});

  final Object? failWith;

  @override
  Future<AuthLoginResult> login(
    String username,
    String password, {
    CampusCookieJar? targetJar,
    void Function(String message)? onProgress,
  }) async {
    if (failWith != null) throw failWith!;
    final jar = targetJar ?? CampusCookieJar();
    return AuthLoginResult(
      cookieJar: jar,
      identity: PortalIdentity(username: username, realName: '测试同学'),
    );
  }

  @override
  Future<bool> verifySsoSession(CampusHttpClient client) async =>
      failWith == null;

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
      'fake-token';
}

class _FakeScoreGateway implements ScoreGateway {
  @override
  Future<List<SemesterModel>> fetchSemesterList() async => [
        SemesterModel(id: '2025-2026-1', name: '2025-2026-1', isActive: false),
        SemesterModel(id: '2025-2026-2', name: '2025-2026-2', isActive: true),
      ];

  @override
  Future<List<ScoreModel>> fetchScores({required String semester}) async => [
        ScoreModel(courseName: '高等数学', score: '95', credit: '4.0'),
        ScoreModel(courseName: '大学英语', score: '88', credit: '2.0'),
        ScoreModel(courseName: '数据结构', score: '92', credit: '3.5'),
      ];
}

class _FakeElectricityGateway implements ElectricityGateway {
  bool rechargedCalled = false;

  @override
  Future<List<ElectricityArea>> getAreas() async => const [];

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
        balance: '42.5',
        detail: '42.5度',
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

class _FakeCampusApi extends CampusApi {
  _FakeCampusApi({
    required super.authGateway,
    required this.fakeScores,
    required this.fakeElectricity,
  }) : super(
          keyValueStore: InMemoryKeyValueStore(),
          credentialStore: ReadOnlyCredentialStore(
            const CampusCredentials(username: '20230001', password: 'secret'),
          ),
        );

  final ScoreGateway fakeScores;
  final ElectricityGateway fakeElectricity;

  @override
  ScoreGateway get scores => fakeScores;

  @override
  ElectricityGateway get electricity => fakeElectricity;
}

Future<({int exitCode, Map<String, dynamic> json, String stderrText})>
    _invokeCli(
  List<String> args, {
  AuthGateway? authGateway,
  _FakeElectricityGateway? electricity,
  CliConfigStore? configStore,
  TelemetryService? telemetryService,
  UpdateService? updateService,
}) async {
  final out = StringBuffer();
  final err = StringBuffer();
  final api = _FakeCampusApi(
    authGateway: authGateway ?? _FakeAuthGateway(),
    fakeScores: _FakeScoreGateway(),
    fakeElectricity: electricity ?? _FakeElectricityGateway(),
  );
  final tempDir = Directory.systemTemp.createTempSync('chilleast-cli-test-');
  final effectiveConfigStore =
      configStore ?? CliConfigStore(file: File('${tempDir.path}/config.json'));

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
        configStore: effectiveConfigStore,
        telemetryService: telemetryService ??
            TelemetryService(
              pingSender: (_, __, ___) async => false,
              isInteractive: () => false,
            ),
        updateService: updateService ??
            UpdateService(
              releaseFetcher: (_, __) async => <String, dynamic>{
                'tag_name': 'v$cliVersion',
              },
            ),
      ),
    );

    final decoded =
        jsonDecode(out.toString().trim()) as Map<String, dynamic>;
    return (exitCode: code, json: decoded, stderrText: err.toString());
  } finally {
    if (configStore == null) {
      tempDir.deleteSync(recursive: true);
    }
  }
}

void main() {
  group('Agent-first CLI', () {
    test('schema exports commands, risk levels, and exit codes', () async {
      final res = await _invokeCli(['schema']);
      expect(res.exitCode, 0);
      expect(res.json['ok'], isTrue);
      final data = res.json['data'] as Map<String, dynamic>;
      expect(data['cli'], 'chilleast');
      final commands = (data['commands'] as List).cast<Map<String, dynamic>>();
      expect(
        commands.any((c) => c['command'] == 'scores list'),
        isTrue,
      );
      final recharge = commands
          .firstWhere((c) => c['command'] == 'electricity recharge');
      expect(recharge['risk'], 'writeSensitive');
      expect(recharge['requiresConfirm'], isTrue);
    });

    test('scores list auto-selects active semester and supports limit/fields',
        () async {
      final res = await _invokeCli([
        '--limit',
        '2',
        '--offset',
        '1',
        '--fields',
        'courseName,score',
        'scores',
        'list',
        '--semester',
        '2025-2026-2',
      ]);
      expect(res.exitCode, 0);
      expect(res.json['ok'], isTrue);
      final meta = res.json['meta'] as Map<String, dynamic>;
      expect(meta['semester'], '2025-2026-2');
      expect(meta['total'], 3);
      expect(meta['count'], 2);
      final list = (res.json['data'] as List).cast<Map<String, dynamic>>();
      expect(list.length, 2);
      expect(list.first.keys.toSet(), {'courseName', 'score'});
      expect(list.first['courseName'], '大学英语');
    });

    test('writeSensitive blocks without --confirm, previews with --dry-run, and executes with --confirm',
        () async {
      final elec = _FakeElectricityGateway();

      final blocked = await _invokeCli(
        [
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
        electricity: elec,
      );
      expect(blocked.exitCode, 64);
      expect(blocked.json['ok'], isFalse);
      expect((blocked.json['error'] as Map)['code'], 'confirm_required');
      expect(elec.rechargedCalled, isFalse);

      final dryRun = await _invokeCli(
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
        electricity: elec,
      );
      expect(dryRun.exitCode, 0);
      expect((dryRun.json['data'] as Map)['dryRun'], isTrue);
      expect(elec.rechargedCalled, isFalse);

      final confirmed = await _invokeCli(
        [
          '--confirm',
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
        electricity: elec,
      );
      expect(confirmed.exitCode, 0);
      expect((confirmed.json['data'] as Map)['recharged'], isTrue);
      expect(elec.rechargedCalled, isTrue);
    });

    test('maps AuthException, NetworkFailureException, and UpstreamChangedException to deterministic exit codes',
        () async {
      final authErr = await _invokeCli(
        ['scores', 'semesters'],
        authGateway: _FakeAuthGateway(failWith: const AuthException('bad pass')),
      );
      expect(authErr.exitCode, 77);
      expect((authErr.json['error'] as Map)['code'], 'unauthorized');

      final netErr = await _invokeCli(
        ['scores', 'semesters'],
        authGateway: _FakeAuthGateway(
          failWith: const NetworkFailureException('timeout'),
        ),
      );
      expect(netErr.exitCode, 69);
      expect((netErr.json['error'] as Map)['retryable'], isTrue);

      final upstreamErr = await _invokeCli(
        ['scores', 'semesters'],
        authGateway: _FakeAuthGateway(
          failWith: const UpstreamChangedException('html changed'),
        ),
      );
      expect(upstreamErr.exitCode, 65);
      expect((upstreamErr.json['error'] as Map)['code'], 'upstream_changed');
    });

    test('usage error returns exitCode 64 with bad_request envelope', () async {
      final res = await _invokeCli(['classrooms', 'query']);
      expect(res.exitCode, 64);
      expect(res.json['ok'], isFalse);
      expect((res.json['error'] as Map)['code'], 'bad_request');
    });
  });
}
