import 'dart:convert';
import 'dart:io';

import 'package:chilleast_cli/chilleast_cli.dart';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:test/test.dart';

class _TestAuthGateway implements AuthGateway {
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
      'fake-token';
}

class _TestCampusApi extends CampusApi {
  _TestCampusApi()
      : super(
          authGateway: _TestAuthGateway(),
          keyValueStore: InMemoryKeyValueStore(),
          credentialStore: ReadOnlyCredentialStore(
            const CampusCredentials(username: '20230001', password: 'secret'),
          ),
        );
}

Future<({int exitCode, Map<String, dynamic> json, String stderrText})>
    _runWithServices(
  List<String> args, {
  required CliConfigStore configStore,
  TelemetryService? telemetryService,
  UpdateService? updateService,
}) async {
  final out = StringBuffer();
  final err = StringBuffer();
  final api = _TestCampusApi();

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
      telemetryService: telemetryService ??
          TelemetryService(
            pingSender: (_, __, ___) async => true,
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

  final decoded = jsonDecode(out.toString().trim()) as Map<String, dynamic>;
  return (exitCode: code, json: decoded, stderrText: err.toString());
}

void main() {
  late Directory tempDir;
  late CliConfigStore configStore;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('chilleast-telemetry-test-');
    configStore = CliConfigStore(file: File('${tempDir.path}/config.json'));
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('Telemetry & First-login Consent', () {
    test('interactive prompt before first login persists user choice (no)',
        () async {
      var promptCount = 0;
      var pingCount = 0;
      final telemetry = TelemetryService(
        isInteractive: () => true,
        readLine: () {
          promptCount++;
          return 'n';
        },
        pingSender: (_, __, ___) async {
          pingCount++;
          return true;
        },
      );

      final res = await _runWithServices(
        ['auth', 'login'],
        configStore: configStore,
        telemetryService: telemetry,
      );
      expect(res.exitCode, 0);
      expect(promptCount, 1);
      expect(pingCount, 0);
      expect(res.stderrText, contains('是否允许匿名统计使用版本'));
      expect((await configStore.load()).telemetryEnabled, isFalse);

      // Second login must not prompt again.
      await _runWithServices(
        ['auth', 'login'],
        configStore: configStore,
        telemetryService: telemetry,
      );
      expect(promptCount, 1);
      expect(pingCount, 0);
    });

    test('non-interactive first login defaults to enabled with stderr notice',
        () async {
      final payloads = <Map<String, dynamic>>[];
      final telemetry = TelemetryService(
        isInteractive: () => false,
        pingSender: (_, payload, __) async {
          payloads.add(payload);
          return true;
        },
      );

      final res = await _runWithServices(
        ['auth', 'login'],
        configStore: configStore,
        telemetryService: telemetry,
      );
      expect(res.exitCode, 0);
      expect(res.json['ok'], isTrue);
      expect(res.stderrText, contains('已默认开启匿名版本统计'));
      expect(payloads.length, 1);
      expect(payloads.first['version'], cliVersion);
      expect(
        payloads.first['platform'],
        'cli-${Platform.operatingSystem}',
      );
      expect(payloads.first['uuid'], isNotEmpty);

      // Second run within 24h is throttled.
      await _runWithServices(
        ['auth', 'login'],
        configStore: configStore,
        telemetryService: telemetry,
      );
      expect(payloads.length, 1);
    });

    test('telemetry disable / enable / status commands work', () async {
      final disableRes = await _runWithServices(
        ['telemetry', 'disable'],
        configStore: configStore,
      );
      expect(disableRes.exitCode, 0);
      expect((disableRes.json['data'] as Map)['enabled'], isFalse);

      final statusOff = await _runWithServices(
        ['telemetry', 'status'],
        configStore: configStore,
      );
      expect((statusOff.json['data'] as Map)['enabled'], isFalse);

      final enableRes = await _runWithServices(
        ['telemetry', 'enable'],
        configStore: configStore,
      );
      expect((enableRes.json['data'] as Map)['enabled'], isTrue);
    });

    test('DO_NOT_TRACK=1 overrides config and skips ping', () async {
      var pinged = false;
      final telemetry = TelemetryService(
        environment: const <String, String>{'DO_NOT_TRACK': '1'},
        isInteractive: () => false,
        pingSender: (_, __, ___) async {
          pinged = true;
          return true;
        },
      );

      final res = await _runWithServices(
        ['auth', 'login'],
        configStore: configStore,
        telemetryService: telemetry,
      );
      expect(res.exitCode, 0);
      expect(pinged, isFalse);
      expect(res.stderrText, isEmpty);
    });
  });

  group('Update Check & Version', () {
    test('isNewerVersion compares semver correctly', () {
      expect(UpdateService.isNewerVersion('v0.2.0', '0.1.0'), isTrue);
      expect(UpdateService.isNewerVersion('0.1.1', '0.1.0'), isTrue);
      expect(UpdateService.isNewerVersion('v0.1.0', '0.1.0'), isFalse);
      expect(UpdateService.isNewerVersion('0.0.9', '0.1.0'), isFalse);
    });

    test('passive update check emits notice only on stderr and caches 24h',
        () async {
      var fetchCount = 0;
      final updateService = UpdateService(
        releaseFetcher: (_, __) async {
          fetchCount++;
          return <String, dynamic>{
            'tag_name': 'v9.9.9',
            'html_url': 'https://github.com/SoilZhu/chilleast-cli/releases/tag/v9.9.9',
          };
        },
      );

      final first = await _runWithServices(
        ['doctor'],
        configStore: configStore,
        updateService: updateService,
      );
      expect(first.exitCode, 0);
      expect(first.json['ok'], isTrue);
      expect(fetchCount, 1);
      expect(first.stderrText, contains('发现新版本 v9.9.9'));

      // Second run within 24h uses cached version without hitting GitHub API.
      final second = await _runWithServices(
        ['doctor'],
        configStore: configStore,
        updateService: updateService,
      );
      expect(fetchCount, 1);
      expect(second.stderrText, contains('发现新版本 v9.9.9'));

      // --quiet suppresses stderr notice.
      final quietRes = await _runWithServices(
        ['--quiet', 'doctor'],
        configStore: configStore,
        updateService: updateService,
      );
      expect(quietRes.stderrText, isEmpty);
    });

    test('update --check returns latest release details', () async {
      final updateService = UpdateService(
        releaseFetcher: (_, __) async => <String, dynamic>{
          'tag_name': 'v1.2.3',
          'html_url': 'https://github.com/SoilZhu/chilleast-cli/releases/tag/v1.2.3',
          'body': 'Bug fixes',
          'assets': <Map<String, dynamic>>[
            <String, dynamic>{
              'name': 'chilleast-linux-x64.tar.gz',
              'browser_download_url':
                  'https://github.com/SoilZhu/chilleast-cli/releases/download/v1.2.3/chilleast-linux-x64.tar.gz',
            },
          ],
        },
      );

      final res = await _runWithServices(
        ['update', '--check'],
        configStore: configStore,
        updateService: updateService,
      );
      expect(res.exitCode, 0);
      final data = res.json['data'] as Map<String, dynamic>;
      expect(data['currentVersion'], cliVersion);
      expect(data['latestVersion'], '1.2.3');
      expect(data['hasUpdate'], isTrue);
      expect(data['releaseNotes'], 'Bug fixes');
    });

    test('--version prints CLI version and exits 0', () async {
      final res = await _runWithServices(
        ['--version'],
        configStore: configStore,
      );
      expect(res.exitCode, 0);
      expect(res.json['ok'], isTrue);
      expect((res.json['data'] as Map)['version'], cliVersion);
    });
  });
}
