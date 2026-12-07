import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// Persisted local CLI configuration (`~/.chilleast/config.json`).
class CliConfig {
  const CliConfig({
    this.telemetryEnabled,
    this.anonymousUuid,
    this.lastPingAt,
    this.lastUpdateCheckAt,
    this.cachedLatestVersion,
    this.cachedReleaseUrl,
  });

  factory CliConfig.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(Object? raw) {
      if (raw is! String || raw.trim().isEmpty) return null;
      return DateTime.tryParse(raw.trim());
    }

    return CliConfig(
      telemetryEnabled: json['telemetryEnabled'] as bool?,
      anonymousUuid: json['anonymousUuid'] as String?,
      lastPingAt: parseDate(json['lastPingAt']),
      lastUpdateCheckAt: parseDate(json['lastUpdateCheckAt']),
      cachedLatestVersion: json['cachedLatestVersion'] as String?,
      cachedReleaseUrl: json['cachedReleaseUrl'] as String?,
    );
  }

  final bool? telemetryEnabled;
  final String? anonymousUuid;
  final DateTime? lastPingAt;
  final DateTime? lastUpdateCheckAt;
  final String? cachedLatestVersion;
  final String? cachedReleaseUrl;

  CliConfig copyWith({
    bool? telemetryEnabled,
    bool clearTelemetryEnabled = false,
    String? anonymousUuid,
    DateTime? lastPingAt,
    DateTime? lastUpdateCheckAt,
    String? cachedLatestVersion,
    String? cachedReleaseUrl,
  }) {
    return CliConfig(
      telemetryEnabled: clearTelemetryEnabled
          ? null
          : (telemetryEnabled ?? this.telemetryEnabled),
      anonymousUuid: anonymousUuid ?? this.anonymousUuid,
      lastPingAt: lastPingAt ?? this.lastPingAt,
      lastUpdateCheckAt: lastUpdateCheckAt ?? this.lastUpdateCheckAt,
      cachedLatestVersion: cachedLatestVersion ?? this.cachedLatestVersion,
      cachedReleaseUrl: cachedReleaseUrl ?? this.cachedReleaseUrl,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        if (telemetryEnabled != null) 'telemetryEnabled': telemetryEnabled,
        if (anonymousUuid != null) 'anonymousUuid': anonymousUuid,
        if (lastPingAt != null) 'lastPingAt': lastPingAt!.toUtc().toIso8601String(),
        if (lastUpdateCheckAt != null)
          'lastUpdateCheckAt': lastUpdateCheckAt!.toUtc().toIso8601String(),
        if (cachedLatestVersion != null)
          'cachedLatestVersion': cachedLatestVersion,
        if (cachedReleaseUrl != null) 'cachedReleaseUrl': cachedReleaseUrl,
      };
}

/// Atomic file-backed store for [CliConfig] (separate from `session.json`).
class CliConfigStore {
  CliConfigStore({required this.file});

  factory CliConfigStore.defaultLocation({String? home}) {
    final base = home ?? _homeDirectory();
    return CliConfigStore(file: File('$base/.chilleast/config.json'));
  }

  final File file;
  CliConfig? _cached;
  Future<void> _pendingOp = Future<void>.value();
  static int _tmpCounter = 0;

  Future<T> _synchronized<T>(Future<T> Function() action) {
    final prev = _pendingOp;
    final completer = Completer<void>();
    _pendingOp = completer.future;
    return prev.then((_) => action()).whenComplete(() {
      if (!completer.isCompleted) completer.complete();
    });
  }

  Future<CliConfig> load() async {
    if (_cached != null) return _cached!;
    try {
      if (!await file.exists()) {
        return _cached = const CliConfig();
      }
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) {
        return _cached = const CliConfig();
      }
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return _cached = CliConfig.fromJson(decoded);
      }
    } catch (_) {}
    return _cached = const CliConfig();
  }

  Future<void> save(CliConfig config) => _synchronized(() => _saveUnlocked(config));

  Future<void> _saveUnlocked(CliConfig config) async {
    _cached = config;
    final parent = file.parent;
    if (!await parent.exists()) {
      await parent.create(recursive: true);
      await _chmodIfPosix(parent.path, '700');
    }
    final tmp = File('${file.path}.tmp.$pid.${_tmpCounter++}');
    await tmp.writeAsString(
      '${const JsonEncoder.withIndent('  ').convert(config.toJson())}\n',
    );
    await _chmodIfPosix(tmp.path, '600');
    await tmp.rename(file.path);
  }

  Future<CliConfig> update(
    CliConfig Function(CliConfig current) transform,
  ) =>
      _synchronized(() async {
        final current = await load();
        final next = transform(current);
        await _saveUnlocked(next);
        return next;
      });

  /// Returns an existing RFC 4122 v4 UUID or generates and persists a new one.
  Future<String> getOrCreateUuid() => _synchronized(() async {
        final config = await load();
        final existing = config.anonymousUuid?.trim();
        if (existing != null && existing.isNotEmpty) {
          return existing;
        }
        final generated = generateUuid();
        await _saveUnlocked(config.copyWith(anonymousUuid: generated));
        return generated;
      });

  /// Generates a random RFC 4122 v4 UUID without any hardware identifiers.
  static String generateUuid() {
    final random = Random.secure();
    final values = List<int>.generate(16, (_) => random.nextInt(256));
    values[6] = (values[6] & 0x0f) | 0x40;
    values[8] = (values[8] & 0x3f) | 0x80;
    final hex = values.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20, 32)}';
  }

  static Future<void> _chmodIfPosix(String path, String mode) async {
    if (Platform.isWindows) return;
    try {
      await Process.run('chmod', <String>[mode, path]);
    } catch (_) {}
  }

  static String _homeDirectory() {
    final env = Platform.environment;
    final home = env['HOME'] ?? env['USERPROFILE'];
    if (home != null && home.isNotEmpty) return home;
    return Directory.current.path;
  }
}
