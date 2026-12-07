import 'dart:io';

import 'package:args/command_runner.dart';

import '../context/cli_context.dart';
import '../version.dart';
import 'base_command.dart';

/// Top-level `telemetry` command group for managing anonymous usage pings.
class TelemetryCommand extends Command<int> {
  TelemetryCommand(Future<CliContext> Function() contextProvider) {
    addSubcommand(_TelemetryStatusCommand(contextProvider));
    addSubcommand(_TelemetrySetCommand(contextProvider, enable: true, nameOverride: 'enable'));
    addSubcommand(_TelemetrySetCommand(contextProvider, enable: false, nameOverride: 'disable'));
    addSubcommand(_TelemetrySetCommand(contextProvider, enable: true, nameOverride: 'on'));
    addSubcommand(_TelemetrySetCommand(contextProvider, enable: false, nameOverride: 'off'));
  }

  @override
  String get name => 'telemetry';

  @override
  String get description => 'Manage anonymous version statistics (Zero-PII).';
}

class _TelemetryStatusCommand extends ChilleastCommand {
  _TelemetryStatusCommand(super.contextProvider);

  @override
  String get name => 'status';

  @override
  String get description => 'Show current anonymous telemetry setting and local UUID.';

  @override
  String get commandPath => 'telemetry status';

  @override
  Future<int> execute(CliContext ctx) async {
    final store = ctx.configStore;
    final config = await store.load();
    final envOverride = ctx.telemetryService.envOverride();
    final effective = await ctx.telemetryService.isEnabled(store);
    return ok(ctx, <String, dynamic>{
      'enabled': effective,
      'configured': config.telemetryEnabled,
      if (envOverride != null) 'envOverride': envOverride,
      'anonymousUuid': config.anonymousUuid,
      'lastPingAt': config.lastPingAt?.toUtc().toIso8601String(),
      'version': cliVersion,
      'platform': 'cli-${Platform.operatingSystem}',
      'configFile': store.file.path,
    });
  }
}

class _TelemetrySetCommand extends ChilleastCommand {
  _TelemetrySetCommand(
    super.contextProvider, {
    required this.enable,
    required this.nameOverride,
  });

  final bool enable;
  final String nameOverride;

  @override
  String get name => nameOverride;

  @override
  String get description =>
      enable ? 'Enable anonymous version statistics.' : 'Disable anonymous version statistics.';

  @override
  String get commandPath => 'telemetry $nameOverride';

  @override
  CommandRisk get risk => CommandRisk.writeSafe;

  @override
  Future<int> execute(CliContext ctx) async {
    final store = ctx.configStore;
    final next = await store.update((c) => c.copyWith(telemetryEnabled: enable));
    return ok(ctx, <String, dynamic>{
      'enabled': next.telemetryEnabled,
      'envOverride': ctx.telemetryService.envOverride(),
      'configFile': store.file.path,
    });
  }
}
