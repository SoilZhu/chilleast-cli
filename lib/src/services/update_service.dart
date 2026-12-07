import 'dart:convert';
import 'dart:io';

import '../context/cli_config_store.dart';
import '../output/cli_output.dart';
import '../version.dart';

class ReleaseAssetInfo {
  const ReleaseAssetInfo({
    required this.name,
    required this.downloadUrl,
  });

  final String name;
  final String downloadUrl;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'downloadUrl': downloadUrl,
      };
}

class UpdateCheckResult {
  const UpdateCheckResult({
    required this.currentVersion,
    required this.latestVersion,
    required this.hasUpdate,
    required this.releaseUrl,
    this.releaseNotes = '',
    this.assets = const <ReleaseAssetInfo>[],
    this.recommendedAsset,
  });

  final String currentVersion;
  final String latestVersion;
  final bool hasUpdate;
  final String releaseUrl;
  final String releaseNotes;
  final List<ReleaseAssetInfo> assets;
  final ReleaseAssetInfo? recommendedAsset;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'currentVersion': currentVersion,
        'latestVersion': latestVersion,
        'hasUpdate': hasUpdate,
        'releaseUrl': releaseUrl,
        if (releaseNotes.isNotEmpty) 'releaseNotes': releaseNotes,
        if (recommendedAsset != null)
          'recommendedAsset': recommendedAsset!.toJson(),
      };
}

class SelfUpdateResult {
  const SelfUpdateResult({
    required this.updated,
    required this.check,
    this.executablePath,
    this.reason,
  });

  final bool updated;
  final UpdateCheckResult check;
  final String? executablePath;
  final String? reason;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'updated': updated,
        ...check.toJson(),
        if (executablePath != null) 'executablePath': executablePath,
        if (reason != null) 'reason': reason,
      };
}

typedef ReleaseJsonFetcher = Future<Map<String, dynamic>> Function(
  Uri uri,
  Duration timeout,
);

typedef FileDownloader = Future<void> Function(
  Uri uri,
  File destination,
  Duration timeout,
);

/// Checks GitHub Releases for newer CLI versions and optionally self-updates.
class UpdateService {
  UpdateService({
    ReleaseJsonFetcher? releaseFetcher,
    FileDownloader? fileDownloader,
    DateTime Function()? clock,
  })  : _releaseFetcher = releaseFetcher ?? _defaultReleaseFetcher,
        _fileDownloader = fileDownloader ?? _defaultFileDownloader,
        _clock = clock ?? DateTime.now;

  static final Uri latestReleaseApiUri = Uri.parse(
    'https://api.github.com/repos/SoilZhu/chilleast-cli/releases/latest',
  );
  static const String releasesPageUrl =
      'https://github.com/SoilZhu/chilleast-cli/releases/latest';
  static const Duration defaultThrottle = Duration(hours: 24);
  static const Duration passiveTimeout = Duration(milliseconds: 2000);
  static const Duration activeTimeout = Duration(seconds: 10);

  final ReleaseJsonFetcher _releaseFetcher;
  final FileDownloader _fileDownloader;
  final DateTime Function() _clock;

  /// Compares two semantic version strings (`v0.2.0` vs `0.1.0`).
  static bool isNewerVersion(String latest, String current) {
    String clean(String v) =>
        v.replaceFirst(RegExp(r'^v', caseSensitive: false), '').split('+')[0].split('-')[0].trim();

    final latestParts = clean(latest)
        .split('.')
        .map((e) => int.tryParse(e) ?? 0)
        .toList();
    final currentParts = clean(current)
        .split('.')
        .map((e) => int.tryParse(e) ?? 0)
        .toList();

    final maxLen = latestParts.length > currentParts.length
        ? latestParts.length
        : currentParts.length;
    for (var i = 0; i < maxLen; i++) {
      final l = i < latestParts.length ? latestParts[i] : 0;
      final c = i < currentParts.length ? currentParts[i] : 0;
      if (l > c) return true;
      if (l < c) return false;
    }
    return false;
  }

  /// Expected release archive filename for the current OS.
  static String? expectedAssetNameForCurrentPlatform() {
    if (Platform.isLinux) return 'chilleast-linux-x64.tar.gz';
    if (Platform.isMacOS) return 'chilleast-macos-arm64.tar.gz';
    if (Platform.isWindows) return 'chilleast-windows-x64.zip';
    return null;
  }

  /// Passive background-style update check with 24h local cache throttling.
  ///
  /// Never throws and never writes to `stdout`; prints a one-line notice to
  /// `stderr` when a newer version is available.
  Future<void> passiveCheck(
    CliConfigStore store,
    CliOutput output, {
    Duration throttle = defaultThrottle,
    Duration timeout = passiveTimeout,
  }) async {
    try {
      final config = await store.load();
      final now = _clock().toUtc();
      String? latest = config.cachedLatestVersion;

      final cacheFresh = config.lastUpdateCheckAt != null &&
          now.difference(config.lastUpdateCheckAt!.toUtc()) < throttle;

      if (!cacheFresh) {
        final result = await checkLatest(timeout: timeout);
        latest = result.latestVersion;
        await store.update(
          (c) => c.copyWith(
            lastUpdateCheckAt: now,
            cachedLatestVersion: result.latestVersion,
            cachedReleaseUrl: result.releaseUrl,
          ),
        );
      }

      if (latest != null && isNewerVersion(latest, cliVersion)) {
        output.writeNotice(
          '发现新版本 v$latest（当前 v$cliVersion），运行 chilleast update 升级。',
        );
      }
    } catch (_) {
      // Never let passive update check break normal CLI commands.
    }
  }

  /// Queries GitHub Releases API for the latest CLI release.
  Future<UpdateCheckResult> checkLatest({
    Duration timeout = activeTimeout,
  }) async {
    final data = await _releaseFetcher(latestReleaseApiUri, timeout);
    final rawTag = (data['tag_name'] ?? data['name'] ?? '').toString();
    final latestVersion = rawTag
        .replaceFirst(RegExp(r'^v', caseSensitive: false), '')
        .trim();
    if (latestVersion.isEmpty) {
      throw const FormatException('GitHub release response missing tag_name.');
    }

    final releaseUrl =
        (data['html_url'] as String?)?.trim().isNotEmpty == true
            ? (data['html_url'] as String).trim()
            : releasesPageUrl;
    final releaseNotes = (data['body'] as String? ?? '').trim();

    final assets = <ReleaseAssetInfo>[];
    final rawAssets = data['assets'];
    if (rawAssets is List) {
      for (final item in rawAssets) {
        if (item is Map<String, dynamic>) {
          final name = (item['name'] as String?)?.trim() ?? '';
          final url = (item['browser_download_url'] as String?)?.trim() ?? '';
          if (name.isNotEmpty && url.isNotEmpty) {
            assets.add(ReleaseAssetInfo(name: name, downloadUrl: url));
          }
        }
      }
    }

    final expectedName = expectedAssetNameForCurrentPlatform();
    ReleaseAssetInfo? recommended;
    if (expectedName != null) {
      for (final asset in assets) {
        if (asset.name == expectedName) {
          recommended = asset;
          break;
        }
      }
    }

    return UpdateCheckResult(
      currentVersion: cliVersion,
      latestVersion: latestVersion,
      hasUpdate: isNewerVersion(latestVersion, cliVersion),
      releaseUrl: releaseUrl,
      releaseNotes: releaseNotes,
      assets: assets,
      recommendedAsset: recommended,
    );
  }

  /// Downloads and replaces the current compiled `chilleast` executable.
  Future<SelfUpdateResult> selfUpdate(
    UpdateCheckResult check, {
    Duration downloadTimeout = const Duration(seconds: 60),
    String? executablePathOverride,
  }) async {
    if (!check.hasUpdate) {
      return SelfUpdateResult(
        updated: false,
        check: check,
        reason: 'already_latest',
      );
    }

    final exePath = executablePathOverride ?? Platform.resolvedExecutable;
    if (executablePathOverride == null && _isRunningFromDartVm(exePath)) {
      return SelfUpdateResult(
        updated: false,
        check: check,
        executablePath: exePath,
        reason: 'running_from_source',
      );
    }

    final asset = check.recommendedAsset;
    if (asset == null) {
      return SelfUpdateResult(
        updated: false,
        check: check,
        executablePath: exePath,
        reason: 'no_matching_asset',
      );
    }

    final tempDir = await Directory.systemTemp.createTemp('chilleast-update-');
    try {
      final archiveFile = File('${tempDir.path}/${asset.name}');
      await _fileDownloader(
        Uri.parse(asset.downloadUrl),
        archiveFile,
        downloadTimeout,
      );

      final extractDir = Directory('${tempDir.path}/extract');
      await extractDir.create(recursive: true);

      if (asset.name.endsWith('.tar.gz')) {
        final proc = await Process.run(
          'tar',
          <String>['-xzf', archiveFile.path, '-C', extractDir.path],
        );
        if (proc.exitCode != 0) {
          throw ProcessException(
            'tar',
            <String>['-xzf', archiveFile.path],
            proc.stderr.toString(),
            proc.exitCode,
          );
        }
      } else if (asset.name.endsWith('.zip')) {
        final proc = await Process.run(
          'powershell',
          <String>[
            '-NoProfile',
            '-Command',
            'Expand-Archive -Force "${archiveFile.path}" "${extractDir.path}"',
          ],
        );
        if (proc.exitCode != 0) {
          throw ProcessException(
            'powershell',
            const <String>['Expand-Archive'],
            proc.stderr.toString(),
            proc.exitCode,
          );
        }
      } else {
        return SelfUpdateResult(
          updated: false,
          check: check,
          executablePath: exePath,
          reason: 'unsupported_archive',
        );
      }

      final binName = Platform.isWindows ? 'chilleast.exe' : 'chilleast';
      final extractedBin = File('${extractDir.path}/$binName');
      if (!await extractedBin.exists()) {
        throw FileSystemException(
          'Extracted archive did not contain $binName',
          extractedBin.path,
        );
      }

      if (Platform.isWindows) {
        final backupPath = '$exePath.old';
        final backupFile = File(backupPath);
        if (await backupFile.exists()) {
          await backupFile.delete();
        }
        await File(exePath).rename(backupPath);
        await extractedBin.copy(exePath);
      } else {
        final targetFile = File(exePath);
        final stagedFile = File('${targetFile.parent.path}/.chilleast.new.$pid');
        await extractedBin.copy(stagedFile.path);
        await Process.run('chmod', <String>['755', stagedFile.path]);
        await stagedFile.rename(exePath);
      }

      return SelfUpdateResult(
        updated: true,
        check: check,
        executablePath: exePath,
      );
    } finally {
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {}
    }
  }

  static bool _isRunningFromDartVm(String exePath) {
    final lower = exePath.toLowerCase();
    return lower.endsWith('/dart') ||
        lower.endsWith('\\dart.exe') ||
        lower.endsWith('/dart.exe');
  }

  static Future<Map<String, dynamic>> _defaultReleaseFetcher(
    Uri uri,
    Duration timeout,
  ) async {
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final request = await client.getUrl(uri).timeout(timeout);
      request.headers.set(HttpHeaders.userAgentHeader, 'chilleast-cli/$cliVersion');
      request.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      final response = await request.close().timeout(timeout);
      final body = await utf8.decodeStream(response).timeout(timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException(
          'GitHub API returned HTTP ${response.statusCode}',
          uri: uri,
        );
      }
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Unexpected GitHub release JSON payload.');
      }
      return decoded;
    } finally {
      client.close(force: true);
    }
  }

  static Future<void> _defaultFileDownloader(
    Uri uri,
    File destination,
    Duration timeout,
  ) async {
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final request = await client.getUrl(uri).timeout(timeout);
      request.headers.set(HttpHeaders.userAgentHeader, 'chilleast-cli/$cliVersion');
      final response = await request.close().timeout(timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException(
          'Download failed with HTTP ${response.statusCode}',
          uri: uri,
        );
      }
      final sink = destination.openWrite();
      await response.pipe(sink).timeout(timeout);
    } finally {
      client.close(force: true);
    }
  }
}
