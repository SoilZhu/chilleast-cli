import 'package:args/command_runner.dart';
import 'package:chilleast_core/chilleast_core.dart';

import '../context/cli_context.dart';
import 'base_command.dart';

class EmailApplyCommand extends Command<int> {
  EmailApplyCommand(Future<CliContext> Function() contextProvider) {
    addSubcommand(_EmailApplyFormCommand(contextProvider));
    addSubcommand(_EmailApplySubmitCommand(contextProvider));
  }

  @override
  String get name => 'email-apply';

  @override
  String get description => 'Query and submit campus email applications (ehall).';
}

class _EmailApplyFormCommand extends ChilleastCommand {
  _EmailApplyFormCommand(super.contextProvider);

  @override
  String get name => 'form';

  @override
  String get description => 'Load campus email application form state, purpose lookup, and user info.';

  @override
  String get commandPath => 'email-apply form';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final formState = await ctx.api.emailApply.loadFormState();
    return ok(ctx, <String, dynamic>{
      'realName': formState.realName,
      'username': formState.username,
      'phone': formState.phone,
      'college': formState.college,
      'purposes': formState.purposes.map((p) => <String, dynamic>{
            'id': p.id,
            'name': p.name,
            'code': p.code,
          }).toList(),
    });
  }
}

class _EmailApplySubmitCommand extends ChilleastCommand {
  _EmailApplySubmitCommand(super.contextProvider) {
    argParser
      ..addOption('account', help: 'Desired email account prefix.', mandatory: true)
      ..addOption('password', help: 'Desired email password.', mandatory: true)
      ..addOption('purpose', defaultsTo: 'personal', help: 'Purpose name/code.');
  }

  @override
  String get name => 'submit';

  @override
  String get description => 'Submit a campus email application.';

  @override
  String get commandPath => 'email-apply submit';

  @override
  CommandRisk get risk => CommandRisk.writeSensitive;

  @override
  Future<int> execute(CliContext ctx) async {
    final account = requireOption('account');
    final password = requireOption('password');
    final purpose = argResults?.option('purpose') ?? 'personal';

    if (!checkSensitiveGuard(
      ctx,
      action: commandPath,
      preview: <String, dynamic>{
        'account': account,
        'purpose': purpose,
      },
    )) {
      return 0;
    }

    await ensureAuth(ctx);
    final formState = await ctx.api.emailApply.loadFormState();
    final result = await ctx.api.emailApply.submitApplication(
      formState: formState,
      accountPrefix: account,
      password: password,
      purposeName: purpose,
    );

    return ok(ctx, <String, dynamic>{
      'success': result.success,
      'message': result.message,
    });
  }
}
