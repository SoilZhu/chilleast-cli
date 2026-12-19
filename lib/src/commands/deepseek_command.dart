import 'package:args/command_runner.dart';
import 'package:chilleast_core/chilleast_core.dart';

import '../context/cli_context.dart';
import 'base_command.dart';

class DeepSeekCommand extends Command<int> {
  DeepSeekCommand(Future<CliContext> Function() contextProvider) {
    addSubcommand(_DeepSeekSiteCommand(contextProvider));
    addSubcommand(_DeepSeekConversationsCommand(contextProvider));
    addSubcommand(_DeepSeekMessagesCommand(contextProvider));
    addSubcommand(_DeepSeekSendCommand(contextProvider));
    addSubcommand(_DeepSeekRenameCommand(contextProvider));
    addSubcommand(_DeepSeekStopCommand(contextProvider));
  }

  @override
  String get name => 'deepseek';

  @override
  String get description => 'Interact with campus DeepSeek (Dify Web App) service.';
}

class _DeepSeekSiteCommand extends ChilleastCommand {
  _DeepSeekSiteCommand(super.contextProvider);

  @override
  String get name => 'site';

  @override
  String get description => 'Fetch DeepSeek site metadata and opening statement.';

  @override
  String get commandPath => 'deepseek site';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final site = await ctx.api.deepseek.fetchSiteInfo();
    return ok(ctx, <String, dynamic>{
      'title': site.title,
      'description': site.description,
      'prompt': site.prompt,
      'openingStatement': site.openingStatement,
    });
  }
}

class _DeepSeekConversationsCommand extends ChilleastCommand {
  _DeepSeekConversationsCommand(super.contextProvider) {
    argParser.addOption('limit', defaultsTo: '100', help: 'Maximum conversations to list.');
  }

  @override
  String get name => 'conversations';

  @override
  String get description => 'List DeepSeek conversations.';

  @override
  String get commandPath => 'deepseek conversations';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final limit = optionalIntOption('limit') ?? 100;
    final convs = await ctx.api.deepseek.listConversations(limit: limit);
    return ok(
      ctx,
      convs
          .map((c) => <String, dynamic>{
                'id': c.id,
                'name': c.name,
                'inputs': c.inputs,
                'updatedAt': c.updatedAt,
              })
          .toList(),
    );
  }
}

class _DeepSeekMessagesCommand extends ChilleastCommand {
  _DeepSeekMessagesCommand(super.contextProvider) {
    argParser
      ..addOption('conversation-id', help: 'Conversation ID.', mandatory: true)
      ..addOption('limit', defaultsTo: '20', help: 'Maximum messages to list.')
      ..addOption('last-id', defaultsTo: '', help: 'Pagination last message ID.');
  }

  @override
  String get name => 'messages';

  @override
  String get description => 'List messages in a DeepSeek conversation.';

  @override
  String get commandPath => 'deepseek messages';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final convId = requireOption('conversation-id');
    final limit = optionalIntOption('limit') ?? 20;
    final lastId = argResults?.option('last-id') ?? '';

    final messages = await ctx.api.deepseek.listMessages(
      conversationId: convId,
      limit: limit,
      lastId: lastId,
    );
    return ok(
      ctx,
      messages
          .map((m) => <String, dynamic>{
                'id': m.id,
                'query': m.query,
                'answer': m.answer,
                'createdAt': m.createdAt,
              })
          .toList(),
    );
  }
}

class _DeepSeekSendCommand extends ChilleastCommand {
  _DeepSeekSendCommand(super.contextProvider) {
    argParser
      ..addOption('query', help: 'Chat query text.', mandatory: true)
      ..addOption('conversation-id', defaultsTo: '', help: 'Conversation ID (optional).')
      ..addOption('parent-message-id', help: 'Parent message ID (optional).');
  }

  @override
  String get name => 'send';

  @override
  String get description => 'Send a chat query to DeepSeek and stream response.';

  @override
  String get commandPath => 'deepseek send';

  @override
  CommandRisk get risk => CommandRisk.writeSensitive;

  @override
  Future<int> execute(CliContext ctx) async {
    final query = requireOption('query');
    final convId = argResults?.option('conversation-id') ?? '';
    final parentMsgId = argResults?.option('parent-message-id');

    if (!checkSensitiveGuard(
      ctx,
      action: commandPath,
      preview: <String, dynamic>{'query': query, 'conversationId': convId},
    )) {
      return 0;
    }

    await ensureAuth(ctx);
    final stream = ctx.api.deepseek.sendMessageStream(
      query: query,
      conversationId: convId,
      parentMessageId: parentMsgId,
    );

    var fullAnswer = '';
    String? finalConversationId;
    String? finalTaskId;

    await for (final event in stream) {
      if (event.answer != null) {
        fullAnswer += event.answer!;
      }
      if (event.conversationId != null) {
        finalConversationId = event.conversationId;
      }
      if (event.taskId != null) {
        finalTaskId = event.taskId;
      }
    }

    return ok(ctx, <String, dynamic>{
      'answer': fullAnswer,
      if (finalConversationId != null) 'conversationId': finalConversationId,
      if (finalTaskId != null) 'taskId': finalTaskId,
    });
  }
}

class _DeepSeekRenameCommand extends ChilleastCommand {
  _DeepSeekRenameCommand(super.contextProvider) {
    argParser
      ..addOption('conversation-id', help: 'Conversation ID.', mandatory: true)
      ..addOption('name', help: 'New conversation name.', mandatory: true);
  }

  @override
  String get name => 'rename';

  @override
  String get description => 'Rename a DeepSeek conversation.';

  @override
  String get commandPath => 'deepseek rename';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final convId = requireOption('conversation-id');
    final name = requireOption('name');

    final updated = await ctx.api.deepseek.renameConversation(
      conversationId: convId,
      name: name,
    );
    return ok(ctx, <String, dynamic>{
      'id': updated.id,
      'name': updated.name,
    });
  }
}

class _DeepSeekStopCommand extends ChilleastCommand {
  _DeepSeekStopCommand(super.contextProvider) {
    argParser.addOption('task-id', help: 'Task ID to stop.', mandatory: true);
  }

  @override
  String get name => 'stop';

  @override
  String get description => 'Request to stop an in-flight DeepSeek streaming task.';

  @override
  String get commandPath => 'deepseek stop';

  @override
  Future<int> execute(CliContext ctx) async {
    await ensureAuth(ctx);
    final taskId = requireOption('task-id');
    await ctx.api.deepseek.stopMessage(taskId: taskId);
    return ok(ctx, <String, dynamic>{'stopped': true, 'taskId': taskId});
  }
}
