import 'package:args/command_runner.dart';

import '../context/cli_context.dart';
import 'base_command.dart';

class ProfileCommand extends Command<int> {
  ProfileCommand(Future<CliContext> Function() contextProvider) {
    addSubcommand(_ProfileGetCommand(contextProvider));
  }

  @override
  String get name => 'profile';

  @override
  String get description => 'Query student profile and academic identity info.';
}

class _ProfileGetCommand extends ChilleastCommand {
  _ProfileGetCommand(super.contextProvider);

  @override
  String get name => 'get';

  @override
  String get description => 'Fetch student profile (學號, 姓名, 班級, 专业, 学院, 年级等).';

  @override
  String get commandPath => 'profile get';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final profile = await ctx.api.studentProfile.fetchStudentProfile();
    return ok(ctx, profile.toJson());
  }
}
