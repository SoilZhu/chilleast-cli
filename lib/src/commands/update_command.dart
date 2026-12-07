import '../context/cli_context.dart';
import 'base_command.dart';

/// Top-level `update` command to check for or install newer CLI releases.
class UpdateCommand extends ChilleastCommand {
  UpdateCommand(super.contextProvider) {
    argParser.addFlag(
      'check',
      defaultsTo: false,
      help: 'Only check for updates without downloading or replacing the binary.',
    );
  }

  @override
  String get name => 'update';

  @override
  String get description => 'Check GitHub Releases for a newer version and optionally self-update.';

  @override
  String get commandPath => 'update';

  @override
  CommandRisk get risk => CommandRisk.writeSafe;

  @override
  List<CommandParamSpec> get params => const <CommandParamSpec>[
        CommandParamSpec(
          name: 'check',
          type: 'boolean',
          description: 'Only check for updates without downloading.',
          defaultValue: false,
        ),
      ];

  @override
  Future<int> execute(CliContext ctx) async {
    final checkOnly = argResults?.flag('check') ?? false;
    final result = await ctx.updateService.checkLatest();

    await ctx.configStore.update(
      (c) => c.copyWith(
        lastUpdateCheckAt: DateTime.now().toUtc(),
        cachedLatestVersion: result.latestVersion,
        cachedReleaseUrl: result.releaseUrl,
      ),
    );

    if (checkOnly || !result.hasUpdate) {
      return ok(ctx, result.toJson());
    }

    final updateResult = await ctx.updateService.selfUpdate(result);
    return ok(ctx, updateResult.toJson());
  }
}
