import 'package:args/command_runner.dart';
import 'package:chilleast_core/chilleast_core.dart';

import '../context/cli_context.dart';
import '../output/error_mapper.dart';
import 'base_command.dart';

/// Top-level `auth` command group.
class AuthCommand extends Command<int> {
  AuthCommand(Future<CliContext> Function() contextProvider) {
    addSubcommand(_AuthLoginCommand(contextProvider));
    addSubcommand(_AuthStatusCommand(contextProvider));
    addSubcommand(_AuthWhoamiCommand(contextProvider));
    addSubcommand(_AuthLogoutCommand(contextProvider));
  }

  @override
  String get name => 'auth';

  @override
  String get description => 'Manage campus authentication and session state.';
}

class _AuthLoginCommand extends ChilleastCommand {
  _AuthLoginCommand(super.contextProvider) {
    argParser.addFlag(
      'force',
      defaultsTo: true,
      help: 'Force a fresh SSO login even if cached cookies exist.',
    );
  }

  @override
  String get name => 'login';

  @override
  String get description => 'Authenticate against campus CAS/portal and persist session cookies.';

  @override
  String get commandPath => 'auth login';

  @override
  CommandRisk get risk => CommandRisk.writeSafe;

  @override
  List<CommandParamSpec> get params => const <CommandParamSpec>[
        CommandParamSpec(
          name: 'force',
          type: 'boolean',
          description: 'Force a fresh SSO login.',
          defaultValue: true,
        ),
      ];

  @override
  Future<int> execute(CliContext ctx) async {
    final force = argResults?.flag('force') ?? true;
    final creds = ctx.resolvedCredentials;
    if (creds == null && force) {
      throw MissingCredentialsException();
    }
    await ensureAuth(ctx, force: force);
    final identity = ctx.api.sessionManager.identity;
    return ok(ctx, <String, dynamic>{
      'authenticated': true,
      'credentialSource': creds?.source.name,
      'identity': _identityToJson(identity),
      if (ctx.fileStore != null) 'sessionFile': ctx.fileStore!.file.path,
    });
  }
}

class _AuthStatusCommand extends ChilleastCommand {
  _AuthStatusCommand(super.contextProvider);

  @override
  String get name => 'status';

  @override
  String get description => 'Inspect local session and credential availability without network calls.';

  @override
  String get commandPath => 'auth status';

  @override
  Future<int> execute(CliContext ctx) async {
    final identity = ctx.api.sessionManager.identity;
    final sessionExists =
        ctx.fileStore != null && await ctx.fileStore!.file.exists();
    return ok(ctx, <String, dynamic>{
      'hasResolvedCredentials': ctx.resolvedCredentials != null,
      'credentialSource': ctx.resolvedCredentials?.source.name,
      'username': ctx.resolvedCredentials?.credentials.username ?? identity?.username,
      'hasCachedIdentity': identity != null,
      'identity': _identityToJson(identity),
      'sessionFile': ctx.fileStore?.file.path,
      'sessionFileExists': sessionExists,
    });
  }
}

class _AuthWhoamiCommand extends ChilleastCommand {
  _AuthWhoamiCommand(super.contextProvider);

  @override
  String get name => 'whoami';

  @override
  String get description => 'Verify session and return the authenticated portal identity.';

  @override
  String get commandPath => 'auth whoami';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final identity = ctx.api.sessionManager.identity;
    return ok(ctx, _identityToJson(identity));
  }
}

class _AuthLogoutCommand extends ChilleastCommand {
  _AuthLogoutCommand(super.contextProvider);

  @override
  String get name => 'logout';

  @override
  String get description => 'Clear persisted local session cookies and state.';

  @override
  String get commandPath => 'auth logout';

  @override
  CommandRisk get risk => CommandRisk.writeSafe;

  @override
  Future<int> execute(CliContext ctx) async {
    await ctx.api.logout();
    return ok(ctx, <String, dynamic>{'loggedOut': true});
  }
}

Map<String, dynamic>? _identityToJson(PortalIdentity? identity) {
  if (identity == null) return null;
  return <String, dynamic>{
    'username': identity.username,
    'realName': identity.realName,
    if (identity.userId != null) 'userId': identity.userId,
  };
}
