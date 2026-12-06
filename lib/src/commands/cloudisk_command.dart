import 'dart:convert';
import 'dart:io';

import 'package:args/command_runner.dart';

import '../context/cli_context.dart';
import 'base_command.dart';

/// Top-level `cloudisk` command group.
class CloudiskCommand extends Command<int> {
  CloudiskCommand(Future<CliContext> Function() contextProvider) {
    addSubcommand(_CloudiskListCommand(contextProvider));
    addSubcommand(_CloudiskUploadJsonCommand(contextProvider));
    addSubcommand(_CloudiskDownloadCommand(contextProvider));
    addSubcommand(_CloudiskDeleteCommand(contextProvider));
    addSubcommand(_CloudiskBackupCommand(contextProvider));
  }

  @override
  String get name => 'cloudisk';

  @override
  String get description => 'Interact with Chaoxing Cloudisk and cloud backup sync.';
}

class _CloudiskListCommand extends ChilleastCommand {
  _CloudiskListCommand(super.contextProvider) {
    argParser
      ..addOption('parent', defaultsTo: '-1', help: 'Parent folder ID (-1 for root).')
      ..addOption('page', defaultsTo: '1', help: 'Page number.')
      ..addOption('size', defaultsTo: '60', help: 'Page size.');
  }

  @override
  String get name => 'list';

  @override
  String get description => 'List files and folders in Chaoxing Cloudisk.';

  @override
  String get commandPath => 'cloudisk list';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final res = await ctx.api.cloudisk.listRes(
      parentId: argResults?.option('parent') ?? '-1',
      page: optionalIntOption('page') ?? 1,
      size: optionalIntOption('size') ?? 60,
    );
    return ok(ctx, res);
  }
}

class _CloudiskUploadJsonCommand extends ChilleastCommand {
  _CloudiskUploadJsonCommand(super.contextProvider) {
    argParser
      ..addOption('folder', defaultsTo: '-1', help: 'Target folder ID.')
      ..addOption('filename', help: 'Remote filename.', mandatory: true)
      ..addOption('file', help: 'Local file path to upload.')
      ..addOption('json', help: 'Inline JSON content to upload.');
  }

  @override
  String get name => 'upload-json';

  @override
  String get description => 'Upload JSON/byte content to Chaoxing Cloudisk.';

  @override
  String get commandPath => 'cloudisk upload-json';

  @override
  CommandRisk get risk => CommandRisk.writeSafe;

  @override
  Future<int> execute(CliContext ctx) async {
    final folder = argResults?.option('folder') ?? '-1';
    final filename = requireOption('filename');
    final filePath = argResults?.option('file');
    final inline = argResults?.option('json');

    final List<int> bytes;
    if (filePath != null && filePath.isNotEmpty) {
      bytes = await File(filePath).readAsBytes();
    } else if (inline != null && inline.isNotEmpty) {
      bytes = utf8.encode(inline);
    } else {
      throw UsageException('Provide either --file or --json.', usage);
    }

    await ensureAuth(ctx);
    final receipt = await ctx.api.cloudisk.uploadJson(
      folderId: folder,
      filename: filename,
      bytes: bytes,
    );
    return ok(ctx, receipt);
  }
}

class _CloudiskDownloadCommand extends ChilleastCommand {
  _CloudiskDownloadCommand(super.contextProvider) {
    argParser
      ..addOption('resid', help: 'Resource ID.', mandatory: true)
      ..addOption('encrypted-id', help: 'Encrypted ID.', mandatory: true)
      ..addOption('puid', help: 'PUID.', mandatory: true)
      ..addOption('folder', defaultsTo: '-1', help: 'Folder ID.')
      ..addOption('out', help: 'Optional local output file path.');
  }

  @override
  String get name => 'download';

  @override
  String get description => 'Download a file from Chaoxing Cloudisk.';

  @override
  String get commandPath => 'cloudisk download';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final bytes = await ctx.api.cloudisk.downloadBytes(
      resid: requireOption('resid'),
      encryptedId: requireOption('encrypted-id'),
      puid: requireOption('puid'),
      folderId: argResults?.option('folder') ?? '-1',
    );
    final outPath = argResults?.option('out');
    if (outPath != null && outPath.isNotEmpty) {
      await File(outPath).writeAsBytes(bytes);
      return ok(ctx, <String, dynamic>{
        'savedTo': outPath,
        'bytes': bytes.length,
      });
    }
    return ok(ctx, <String, dynamic>{
      'bytes': bytes.length,
      'utf8Preview': utf8.decode(bytes, allowMalformed: true),
    });
  }
}

class _CloudiskDeleteCommand extends ChilleastCommand {
  _CloudiskDeleteCommand(super.contextProvider) {
    argParser
      ..addOption('resid', help: 'Resource ID.', mandatory: true)
      ..addOption('encrypted-id', help: 'Encrypted ID.', mandatory: true)
      ..addOption('puid', help: 'PUID.', mandatory: true);
  }

  @override
  String get name => 'delete';

  @override
  String get description => 'Delete a resource from Chaoxing Cloudisk.';

  @override
  String get commandPath => 'cloudisk delete';

  @override
  CommandRisk get risk => CommandRisk.writeSensitive;

  @override
  Future<int> execute(CliContext ctx) async {
    final resid = requireOption('resid');
    final encryptedId = requireOption('encrypted-id');
    final puid = requireOption('puid');

    if (!checkSensitiveGuard(
      ctx,
      action: commandPath,
      preview: <String, dynamic>{'resid': resid, 'puid': puid},
    )) {
      return 0;
    }

    await ensureAuth(ctx);
    await ctx.api.cloudisk.deleteRes(
      resid: resid,
      encryptedId: encryptedId,
      puid: puid,
    );
    return ok(ctx, <String, dynamic>{'deleted': true, 'resid': resid});
  }
}

class _CloudiskBackupCommand extends Command<int> {
  _CloudiskBackupCommand(Future<CliContext> Function() contextProvider) {
    addSubcommand(_CloudiskBackupPeekCommand(contextProvider));
    addSubcommand(_CloudiskBackupReadCommand(contextProvider));
    addSubcommand(_CloudiskBackupWriteCommand(contextProvider));
  }

  @override
  String get name => 'backup';

  @override
  String get description => 'Manage ChillEast dual-track cloud backups.';
}

class _CloudiskBackupPeekCommand extends ChilleastCommand {
  _CloudiskBackupPeekCommand(super.contextProvider);

  @override
  String get name => 'peek';

  @override
  String get description => 'Peek latest cloud backup arbitration metadata.';

  @override
  String get commandPath => 'cloudisk backup peek';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final arb = await ctx.api.cloudiskBackup.peekLatestBackup();
    return ok(ctx, arb);
  }
}

class _CloudiskBackupReadCommand extends ChilleastCommand {
  _CloudiskBackupReadCommand(super.contextProvider);

  @override
  String get name => 'read';

  @override
  String get description => 'Read and arbitrate the latest cloud backup payload.';

  @override
  String get commandPath => 'cloudisk backup read';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final loaded = await ctx.api.cloudiskBackup.readLatestBackup();
    return ok(ctx, loaded);
  }
}

class _CloudiskBackupWriteCommand extends ChilleastCommand {
  _CloudiskBackupWriteCommand(super.contextProvider) {
    argParser.addOption('file', help: 'Path to backup JSON file.', mandatory: true);
  }

  @override
  String get name => 'write';

  @override
  String get description => 'Write a backup JSON payload to Chaoxing Cloudisk.';

  @override
  String get commandPath => 'cloudisk backup write';

  @override
  CommandRisk get risk => CommandRisk.writeSensitive;

  @override
  Future<int> execute(CliContext ctx) async {
    final filePath = requireOption('file');
    final decoded = jsonDecode(await File(filePath).readAsString());
    if (decoded is! Map) {
      throw UsageException('Backup file must contain a JSON object.', usage);
    }
    final payload = Map<String, dynamic>.from(decoded);
    if (!checkSensitiveGuard(
      ctx,
      action: commandPath,
      preview: <String, dynamic>{
        'file': filePath,
        'topLevelKeys': payload.keys.toList(),
      },
    )) {
      return 0;
    }
    await ensureAuth(ctx);
    final written = await ctx.api.cloudiskBackup.writeBackup(payload);
    return ok(ctx, written);
  }
}
