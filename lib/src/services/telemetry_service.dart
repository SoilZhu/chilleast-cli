import 'dart:convert';
import 'dart:io';

import '../context/cli_config_store.dart';
import '../output/cli_output.dart';
import '../version.dart';

typedef PingSender = Future<bool> Function(
  Uri uri,
  Map<String, dynamic> payload,
  Duration timeout,
);

/// Anonymous active-user heartbeat service (Zero-PII).
///
/// Mirrors the mobile/desktop app's `AnalyticsService`:
/// - Sends a single anonymous ping to `analysis.soilzhu.su` at most once per
///   [throttle] window (24h by default).
/// - Only includes a locally generated RFC 4122 v4 UUID, CLI version, and
///   `cli-<os>` platform identifier.
class TelemetryService {
  TelemetryService({
    PingSender? pingSender,
    DateTime Function()? clock,
    bool Function()? isInteractive,
    String? Function()? readLine,
    Map<String, String>? environment,
  })  : _pingSender = pingSender ?? _defaultPingSender,
        _clock = clock ?? DateTime.now,
        _isInteractive = isInteractive ?? _defaultIsInteractive,
        _readLine = readLine ?? stdin.readLineSync,
        _environment = environment ?? Platform.environment;

  static final Uri pingUri = Uri.parse('https://analysis.soilzhu.su/api/v1/ping');
  static const Duration defaultThrottle = Duration(hours: 24);
  static const Duration defaultTimeout = Duration(milliseconds: 1500);

  final PingSender _pingSender;
  final DateTime Function() _clock;
  final bool Function() _isInteractive;
  final String? Function() _readLine;
  final Map<String, String> _environment;

  /// Returns `false` if disabled by env (`DO_NOT_TRACK` / `CHILLEAST_TELEMETRY`),
  /// `true` if forced on by env, or `null` if no env override is present.
  bool? envOverride() {
    final doNotTrack = (_environment['DO_NOT_TRACK'] ?? '').trim().toLowerCase();
    if (doNotTrack == '1' || doNotTrack == 'true') {
      return false;
    }
    final raw = (_environment['CHILLEAST_TELEMETRY'] ?? '').trim().toLowerCase();
    if (raw == '0' || raw == 'false' || raw == 'off' || raw == 'no') {
      return false;
    }
    if (raw == '1' || raw == 'true' || raw == 'on' || raw == 'yes') {
      return true;
    }
    return null;
  }

  /// Resolves whether telemetry is currently enabled (env override > config > true).
  Future<bool> isEnabled(CliConfigStore store) async {
    final override = envOverride();
    if (override != null) return override;
    final config = await store.load();
    return config.telemetryEnabled ?? true;
  }

  /// Prompts the user before their first login if telemetry has not been
  /// configured yet.
  ///
  /// In non-interactive environments (e.g. AI Agents / pipes), never blocks
  /// `stdin`: defaults to enabled (`true`) and emits a one-line notice on
  /// `stderr` explaining how to opt out.
  Future<void> ensureConsentBeforeFirstLogin(
    CliConfigStore store,
    CliOutput output,
  ) async {
    if (envOverride() != null) return;
    final config = await store.load();
    if (config.telemetryEnabled != null) return;

    if (_isInteractive()) {
      output.writePrompt(
        '是否允许匿名统计使用版本？（仅上报随机 UUID、版本号与平台，不含任何个人信息，'
        '后续可用 chilleast telemetry disable 关闭）[Y/n]: ',
      );
      final answer = (_readLine() ?? '').trim().toLowerCase();
      final enabled = answer.isEmpty || answer == 'y' || answer == 'yes';
      await store.update(
        (c) => c.copyWith(telemetryEnabled: enabled),
      );
      output.writeNotice(
        enabled
            ? '已开启匿名版本统计（可随时运行 chilleast telemetry disable 关闭）。'
            : '已关闭匿名版本统计（可随时运行 chilleast telemetry enable 开启）。',
      );
      return;
    }

    await store.update((c) => c.copyWith(telemetryEnabled: true));
    output.writeNotice(
      '已默认开启匿名版本统计，可通过 chilleast telemetry disable 或 DO_NOT_TRACK=1 关闭。',
    );
  }

  /// Sends an anonymous heartbeat if enabled and outside the [throttle] window.
  Future<void> maybePing(
    CliConfigStore store, {
    Duration throttle = defaultThrottle,
    Duration timeout = defaultTimeout,
  }) async {
    try {
      if (!await isEnabled(store)) return;
      final config = await store.load();
      final now = _clock().toUtc();
      if (config.lastPingAt != null &&
          now.difference(config.lastPingAt!.toUtc()) < throttle) {
        return;
      }

      final uuid = await store.getOrCreateUuid();
      final ok = await _pingSender(
        pingUri,
        <String, dynamic>{
          'uuid': uuid,
          'version': cliVersion,
          'platform': 'cli-${Platform.operatingSystem}',
        },
        timeout,
      );
      if (ok) {
        await store.update((c) => c.copyWith(lastPingAt: now));
      }
    } catch (_) {
      // Never let telemetry failures affect CLI execution.
    }
  }

  static bool _defaultIsInteractive() =>
      stdin.hasTerminal && stderr.hasTerminal;

  static Future<bool> _defaultPingSender(
    Uri uri,
    Map<String, dynamic> payload,
    Duration timeout,
  ) async {
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final request = await client.postUrl(uri).timeout(timeout);
      request.headers.contentType = ContentType.json;
      request.headers.set(HttpHeaders.userAgentHeader, 'chilleast-cli/$cliVersion');
      request.write(jsonEncode(payload));
      final response = await request.close().timeout(timeout);
      await response.drain<void>().timeout(timeout);
      return response.statusCode >= 200 && response.statusCode < 300;
    } finally {
      client.close(force: true);
    }
  }
}
