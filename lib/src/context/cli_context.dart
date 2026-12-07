import 'dart:io';

import 'package:chilleast_core/chilleast_core.dart';

import '../services/telemetry_service.dart';
import '../services/update_service.dart';
import 'cli_config_store.dart';
import '../output/cli_output.dart';

/// Parsed global options shared across all CLI commands.
class CliGlobalOptions {
  const CliGlobalOptions({
    this.format = OutputFormat.json,
    this.sessionFile,
    this.username,
    this.password,
    this.verbose = false,
    this.quiet = false,
    this.fields,
    this.limit,
    this.offset,
    this.confirm = false,
    this.dryRun = false,
  });

  final OutputFormat format;
  final String? sessionFile;
  final String? username;
  final String? password;
  final bool verbose;
  final bool quiet;
  final List<String>? fields;
  final int? limit;
  final int? offset;
  final bool confirm;
  final bool dryRun;
}

/// Factory signature for constructing a [CliContext] (overrideable in tests).
typedef CliContextFactory = Future<CliContext> Function(
  CliGlobalOptions options, {
  StringSink? out,
  StringSink? err,
});

/// Runtime context holding the [CampusApi] instance, session store, and [CliOutput].
class CliContext {
  CliContext({
    required this.options,
    required this.api,
    required this.output,
    this.fileStore,
    this.resolvedCredentials,
    CliConfigStore? configStore,
    TelemetryService? telemetryService,
    UpdateService? updateService,
  })  : configStore = configStore ?? CliConfigStore.defaultLocation(),
        telemetryService = telemetryService ?? TelemetryService(),
        updateService = updateService ?? UpdateService();

  final CliGlobalOptions options;
  final CampusApi api;
  final CliOutput output;
  final FileKeyValueStore? fileStore;
  final ResolvedCredentials? resolvedCredentials;
  final CliConfigStore configStore;
  final TelemetryService telemetryService;
  final UpdateService updateService;

  /// Creates the default production [CliContext] backed by [FileKeyValueStore]
  /// and [TieredCredentialSource].
  static Future<CliContext> createDefault(
    CliGlobalOptions options, {
    StringSink? out,
    StringSink? err,
    KeyringReader? keyringReader,
    Map<String, String>? environment,
  }) async {
    final output = CliOutput(
      format: options.format,
      fields: options.fields,
      limit: options.limit,
      offset: options.offset,
      quiet: options.quiet,
      verbose: options.verbose,
      out: out,
      err: err,
    );

    final fileStore = options.sessionFile != null
        ? FileKeyValueStore(file: File(options.sessionFile!))
        : FileKeyValueStore.defaultLocation();
    final configStore = options.sessionFile != null
        ? CliConfigStore(
            file: File('${File(options.sessionFile!).parent.path}/config.json'),
          )
        : CliConfigStore.defaultLocation();

    final cliCredentials = (options.username != null &&
            options.username!.trim().isNotEmpty &&
            options.password != null &&
            options.password!.isNotEmpty)
        ? CampusCredentials(
            username: options.username!.trim(),
            password: options.password!,
          )
        : null;

    final credentialSource = TieredCredentialSource(
      cli: cliCredentials,
      environment: environment,
      keyring: keyringReader ?? const CommandKeyringReader(),
    );
    final resolved = await credentialSource.resolve();
    if (resolved != null) {
      output.log('Resolved credentials from ${resolved.source.name}');
    }

    final api = CampusApi(
      keyValueStore: fileStore,
      credentialStore: ReadOnlyCredentialStore(resolved?.credentials),
      authGateway: HunauAuthGateway(
        clientFactory: (jar) => CampusHttpClient(cookieJar: jar),
      ),
      logger: options.verbose
          ? (level, message, [error, stackTrace]) {
              output.log('[${level.name}] $message');
            }
          : null,
    );

    return CliContext(
      options: options,
      api: api,
      output: output,
      fileStore: fileStore,
      resolvedCredentials: resolved,
      configStore: configStore,
      telemetryService: TelemetryService(environment: environment),
      updateService: UpdateService(),
    );
  }

  /// Ensures buffered session state is flushed to disk before process exit.
  Future<void> dispose() async {
    await fileStore?.flush();
  }
}
