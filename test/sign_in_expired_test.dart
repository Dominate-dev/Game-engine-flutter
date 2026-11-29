// A hub that cannot connect because the sign-in is gone.
//
// When the token is empty, or the server refuses it (401) and the refresh /
// fallback login cannot replace it, no number of reconnects will help. The
// overlay used to say "checking the internet connection" and keep retrying
// in the background, which sent players looking for a network fault that did
// not exist. These pin the clearer end state: the service reports that a
// sign-in is needed, stops retrying, and the overlay says so.

import 'dart:async';

import 'package:coreapp/coreapp.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:signalr_core/signalr_core.dart'
    show
        ClosedCallback,
        HubConnection,
        HubConnectionState,
        JsonHubProtocol,
        MethodInvocationFunc,
        ReconnectedCallback,
        ReconnectingCallback;

const _url = 'ws://fake.test/hub';

class _Hub extends HubConnection {
  _Hub(this.startError) : super(protocol: JsonHubProtocol());

  final Object? startError;
  HubConnectionState _state = HubConnectionState.disconnected;

  @override
  HubConnectionState? get state => _state;

  @override
  String? get connectionId => 'fake';

  @override
  Future<void>? start() async {
    final error = startError;
    if (error != null) {
      throw error;
    }
    _state = HubConnectionState.connected;
  }

  @override
  Future<void> stop() async => _state = HubConnectionState.disconnected;

  @override
  void on(String methodName, MethodInvocationFunc newMethod) {}

  @override
  void off(String methodName, {MethodInvocationFunc? method}) {}

  @override
  void onclose(ClosedCallback callback) {}

  @override
  void onreconnecting(ReconnectingCallback callback) {}

  @override
  void onreconnected(ReconnectedCallback callback) {}
}

/// A service whose every connect attempt meets [errorFor] (null connects).
({SignalRService service, List<_Hub> hubs}) _service(
  SharedPrefsService prefs,
  Object? Function(int attempt) errorFor,
) {
  final hubs = <_Hub>[];
  final service = SignalRService(
    headersBuilder: ApiHeadersBuilder(prefs),
    hubConnectionFactory: (url, tokenFactory) {
      final hub = _Hub(errorFor(hubs.length));
      hubs.add(hub);
      return hub;
    },
  );
  return (service: service, hubs: hubs);
}

Future<SharedPrefsService> _prefs(Map<String, Object> values) async {
  SharedPreferences.setMockInitialValues(values);
  return SharedPrefsService.init();
}

void main() {
  group('the service', () {
    test('a refused sign-in needs a new sign-in and is not retried', () async {
      final prefs = await _prefs({'auth_token': 'dead'});
      final h = _service(prefs, (_) => Exception('upgrade rejected (401)'));
      addTearDown(h.service.dispose);

      fakeAsync((async) {
        unawaited(h.service.connect(
          url: _url,
          accessTokenFactory: () async => prefs.getToken() ?? '',
        ));
        async.flushMicrotasks();
        async.elapse(const Duration(minutes: 10));

        expect(h.service.checkConnectionStatus(), SignalRStatus.failed);
        expect(h.service.needsSignIn, isTrue);
        expect(h.hubs, hasLength(1),
            reason: 'the same refused token is not sent again and again');
      });
    });

    test('no token at all needs a sign-in', () async {
      final prefs = await _prefs({});
      final h = _service(prefs, (_) => null);
      addTearDown(h.service.dispose);

      await h.service.connect(url: _url, accessTokenFactory: () async => '');

      expect(h.service.checkConnectionStatus(), SignalRStatus.failed);
      expect(h.service.needsSignIn, isTrue);
    });

    test('a network failure is not a sign-in problem, and is retried',
        () async {
      final prefs = await _prefs({'auth_token': 'fine'});
      final h = _service(
        prefs,
        (attempt) => attempt == 0 ? Exception('connection reset') : null,
      );
      addTearDown(h.service.dispose);

      fakeAsync((async) {
        unawaited(h.service.connect(
          url: _url,
          accessTokenFactory: () async => prefs.getToken() ?? '',
        ));
        async.flushMicrotasks();
        expect(h.service.needsSignIn, isFalse);

        async.elapse(const Duration(minutes: 1));
        expect(h.service.checkConnectionStatus(), SignalRStatus.connected);
      });
    });

    test('a later sign-in clears it', () async {
      final prefs = await _prefs({'auth_token': 'dead'});
      final h = _service(
        prefs,
        (attempt) => attempt == 0 ? Exception('upgrade rejected (401)') : null,
      );
      addTearDown(h.service.dispose);

      await h.service.connect(
        url: _url,
        accessTokenFactory: () async => prefs.getToken() ?? '',
      );
      expect(h.service.needsSignIn, isTrue);

      await h.service.connect(url: _url, accessTokenFactory: () async => 'new');
      expect(h.service.checkConnectionStatus(), SignalRStatus.connected);
      expect(h.service.needsSignIn, isFalse);
    });
  });

  group('the overlay', () {
    Future<void> pumpOverlay(
      WidgetTester tester,
      SignalRService service,
    ) async {
      final prefs = await _prefs({'app_language': AppLanguage.english});
      final container = ProviderContainer(
        overrides: [
          sharedPrefsProvider.overrideWithValue(prefs),
          signalRServiceProvider.overrideWithValue(service),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: LoaderOverlay(child: SizedBox.expand()),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('says the sign-in expired, with Retry at once',
        (tester) async {
      final prefs = await _prefs({'auth_token': 'dead'});
      final h = _service(prefs, (_) => Exception('upgrade rejected (401)'));
      unawaited(h.service.connect(
        url: _url,
        accessTokenFactory: () async => 'dead',
      ));

      await pumpOverlay(tester, h.service);

      final strings = AppStrings.forLanguage(AppLanguage.english);
      expect(find.text(strings.signInExpired), findsOneWidget);
      expect(find.text(strings.reconnectNetworkGame), findsNothing);
      expect(find.text(strings.reconnect), findsOneWidget);
      unawaited(h.service.dispose());
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a network failure still says it is checking the connection',
        (tester) async {
      final prefs = await _prefs({'auth_token': 'fine'});
      final h = _service(prefs, (_) => Exception('connection reset'));
      unawaited(h.service.connect(
        url: _url,
        accessTokenFactory: () async => 'fine',
      ));

      await pumpOverlay(tester, h.service);

      final strings = AppStrings.forLanguage(AppLanguage.english);
      expect(find.text(strings.reconnectNetworkGame), findsOneWidget);
      expect(find.text(strings.signInExpired), findsNothing);
      unawaited(h.service.dispose());
      await tester.pumpWidget(const SizedBox());
    });
  });
}
