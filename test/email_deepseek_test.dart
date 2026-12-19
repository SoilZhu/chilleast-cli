import 'dart:convert';
import 'dart:io';

import 'package:chilleast_cli/chilleast_cli.dart';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:test/test.dart';

class _FakeEmailApplyGateway implements EmailApplyGateway {
  @override
  Future<EmailApplyFormState> loadFormState({bool forceRefresh = false}) async {
    return EmailApplyFormState(
      realName: '测试同学',
      username: '20230001',
      phone: '13800138000',
      college: '计算机学院',
      purposes: const [
        EmailApplyPurpose(id: '1', name: '个人申请', code: 'personal'),
      ],
    );
  }

  @override
  Future<EmailApplySubmitResult> submitApplication({
    required EmailApplyFormState formState,
    required String accountPrefix,
    required String password,
    String purposeName = 'personal',
  }) async {
    return EmailApplySubmitResult(success: true, message: 'Submitted successfully');
  }
}

class _FakeDeepSeekGateway implements DeepSeekGateway {
  @override
  Future<String> ensureToken({bool forceRefresh = false}) async => 'fake-token';

  @override
  Future<DeepSeekSiteInfo> fetchSiteInfo() async {
    return const DeepSeekSiteInfo(
      title: 'DeepSeek Campus',
      description: 'Campus AI assistant',
      prompt: 'You are helpful',
      openingStatement: 'Hello!',
    );
  }

  @override
  Future<List<DeepSeekConversation>> listConversations({int limit = 100}) async {
    return const [
      DeepSeekConversation(id: 'c1', name: 'Chat 1', inputs: {}, updatedAt: 12345678),
    ];
  }

  @override
  Future<List<DeepSeekMessage>> listMessages({
    required String conversationId,
    int limit = 20,
    String lastId = '',
  }) async {
    return const [
      DeepSeekMessage(id: 'm1', query: 'Hello', answer: 'Hi there!', createdAt: 12345679),
    ];
  }

  @override
  Future<DeepSeekConversation> renameConversation({
    required String conversationId,
    required String name,
  }) async {
    return DeepSeekConversation(id: conversationId, name: name, inputs: {}, updatedAt: 12345680);
  }

  @override
  Stream<DeepSeekStreamEvent> sendMessageStream({
    required String query,
    String conversationId = '',
    String? parentMessageId,
  }) async* {
    yield const DeepSeekStreamEvent(answer: 'Response for: ', conversationId: 'c1', taskId: 't1');
    yield DeepSeekStreamEvent(answer: query, conversationId: 'c1', taskId: 't1');
  }

  @override
  Future<void> stopMessage({required String taskId}) async {}
}

void main() {
  group('EmailApply & DeepSeek CLI Tests', () {
    late StringSink stdoutBuffer;
    late StringSink stderrBuffer;

    setUp(() {
      stdoutBuffer = StringBuffer();
      stderrBuffer = StringBuffer();
    });

    test('email-apply form outputs form state JSON', () async {
      final code = await runCli(
        ['email-apply', 'form'],
        contextFactory: (globalOpts, {out, err}) async {
          return CliContext(
            globalOptions: globalOpts,
            out: stdoutBuffer,
            err: stderrBuffer,
            api: CampusApi(
              keyValueStore: MemoryKeyValueStore(),
              authGateway: _FakeAuthGatewayStub(),
            ),
          );
        },
        out: stdoutBuffer,
        err: stderrBuffer,
      );

      expect(code, 0);
      final output = stdoutBuffer.toString();
      final decoded = jsonDecode(output) as Map<String, dynamic>;
      expect(decoded['success'], isTrue);
      expect(decoded['data']['realName'], '测试同学');
      expect(decoded['data']['purposes'], isNotEmpty);
    });

    test('deepseek site outputs site info JSON', () async {
      final code = await runCli(
        ['deepseek', 'site'],
        contextFactory: (globalOpts, {out, err}) async {
          return CliContext(
            globalOptions: globalOpts,
            out: stdoutBuffer,
            err: stderrBuffer,
            api: CampusApi(
              keyValueStore: MemoryKeyValueStore(),
              authGateway: _FakeAuthGatewayStub(),
            ),
          );
        },
        out: stdoutBuffer,
        err: stderrBuffer,
      );

      expect(code, 0);
      final output = stdoutBuffer.toString();
      final decoded = jsonDecode(output) as Map<String, dynamic>;
      expect(decoded['success'], isTrue);
      expect(decoded['data']['title'], 'DeepSeek Campus');
    });
  });
}

class _FakeAuthGatewayStub implements AuthGateway {
  @override
  Future<AuthLoginResult> login(String u, String p, {CampusCookieJar? targetJar, void Function(String)? onProgress}) async {
    return AuthLoginResult(cookieJar: targetJar ?? CampusCookieJar(), identity: PortalIdentity(username: u, realName: '测试'));
  }
  @override
  Future<bool> verifySsoSession(CampusHttpClient client) async => true;
  @override
  Future<void> exchangeCasTicket(CampusHttpClient client, {required Uri serviceUri, required String expectedHost, String? sessionCookieName, List<String> upgradeInsecureHosts = const [], Uri? referer, int maxHops = 10}) async {}
  @override
  Future<String> fetchYdjwxtToken(CampusHttpClient client, {Uri? oauthUri}) async => 'token';
}
