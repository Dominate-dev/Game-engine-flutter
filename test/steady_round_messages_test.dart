// Fast pacing, made steady.
//
// Fast pacing replaced the blocking dialog queue with banners that never take
// a tap, the newest replacing the last at once. In play that read as hurried:
// a turn change, a timer message and a result could flash past within a
// second, each one cut off mid-sentence and gone without an exit. These pin
// the steadier presentation:
//
// - every banner stays up for a minimum before another may replace it, and of
//   several that arrive meanwhile only the newest is shown (the game never
//   falls behind);
// - banners slide and fade in, and fade out, instead of popping;
// - the "start timer" banner is not raised over a turn change in What Do You
//   Know or Auction, where it only repeated what the running timer shows.

import 'dart:async';

import 'package:coreapp/coreapp.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:play_game/play_game.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _localId = '47';
const _opponentId = '211403';

class _FakeSignalRService extends SignalRService {
  @override
  Future<bool> invoke(String methodName, {List<Object?>? args}) async => true;

  @override
  void Function() addEventListener(
    String eventName,
    void Function(List<Object?>?) handler,
  ) =>
      () {};

  @override
  void reattachEventHandlers() {}
}

class _FakeHubBindings extends PlayGameHubBindings {
  _FakeHubBindings(super.signalR);

  final _events = StreamController<GameHubEvent>.broadcast();

  @override
  Stream<GameHubEvent> get stream => _events.stream;

  @override
  void bindAll() {}

  @override
  void bindEvents(Iterable<String> eventNames) {}

  @override
  void dispose() {
    _events.close();
  }
}

class _Recorder {
  final shown = <Widget>[];

  Future<void> show({required Widget child, bool barrierDismissible = true}) {
    shown.add(child);
    return Completer<void>().future;
  }
}

Map<String, dynamic> _gameJson({required int type}) => {
      'id': 'g1',
      'status': 3,
      'type': type,
      'groupId': 'grp',
      'currentTurn': _localId,
      'players': [
        {'id': _localId, 'playerName': 'me', 'passes': 1, 'penalty': 0},
        {'id': _opponentId, 'playerName': 'them', 'passes': 1, 'penalty': 0},
      ],
    };

/// Opacity the banner layer is drawing [text] at, through every fade above it.
double _opacityOf(WidgetTester tester, String text) {
  var opacity = 1.0;
  for (final fade in tester.widgetList<FadeTransition>(
    find.ancestor(of: find.text(text), matching: find.byType(FadeTransition)),
  )) {
    opacity *= fade.opacity.value;
  }
  return opacity;
}

void main() {
  setUp(() => GamePace.fast = true);

  group('banner layer', () {
    late ProviderContainer scope;

    RoundSubPanelController panel() =>
        scope.read(roundSubPanelProvider.notifier);

    Future<void> pumpLayer(WidgetTester tester) async {
      scope = ProviderContainer();
      addTearDown(scope.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: scope,
          child: const MaterialApp(
            home: Scaffold(body: Stack(children: [RoundSubPanelLayer()])),
          ),
        ),
      );
    }

    testWidgets('a banner stays up for its minimum before the next replaces it',
        (tester) async {
      await pumpLayer(tester);

      unawaited(panel().show(const Text('your turn')));
      await tester.pump(const Duration(milliseconds: 300));
      unawaited(panel().show(const Text('correct')));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('your turn'), findsOneWidget);
      expect(find.text('correct'), findsNothing,
          reason: 'the first banner has only been up 400ms');

      await tester.pump(RoundSubPanelController.minVisible);
      await tester.pumpAndSettle();
      expect(find.text('correct'), findsOneWidget);
      expect(find.text('your turn'), findsNothing);
    });

    testWidgets('of several waiting banners only the newest is shown',
        (tester) async {
      await pumpLayer(tester);

      unawaited(panel().show(const Text('your turn')));
      await tester.pump(const Duration(milliseconds: 100));
      var skippedClosed = false;
      unawaited(panel()
          .show(const Text('start timer'))
          .then((_) => skippedClosed = true));
      unawaited(panel().show(const Text('correct')));
      await tester.pump();

      expect(skippedClosed, isTrue,
          reason: 'a banner that will never show must not leave a caller waiting');

      await tester.pump(RoundSubPanelController.minVisible);
      await tester.pumpAndSettle();
      expect(find.text('correct'), findsOneWidget);
      expect(find.text('start timer'), findsNothing);
    });

    testWidgets('a banner that closes early lets the waiting one in at once',
        (tester) async {
      await pumpLayer(tester);

      unawaited(panel().show(const Text('your turn')));
      await tester.pump(const Duration(milliseconds: 100));
      unawaited(panel().show(const Text('correct')));
      panel().dismiss(scope.read(roundSubPanelProvider)!.token);
      await tester.pumpAndSettle();

      expect(find.text('correct'), findsOneWidget);
    });

    testWidgets('a banner fades in rather than appearing at full strength',
        (tester) async {
      await pumpLayer(tester);

      unawaited(panel().show(const Text('your turn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(_opacityOf(tester, 'your turn'), lessThan(1));

      await tester.pump(RoundSubPanelLayer.enterDuration);
      expect(_opacityOf(tester, 'your turn'), 1);
    });

    testWidgets('a closed banner fades out rather than vanishing',
        (tester) async {
      await pumpLayer(tester);

      unawaited(panel().show(const Text('your turn')));
      await tester.pumpAndSettle();
      panel().dismiss(scope.read(roundSubPanelProvider)!.token);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));

      expect(find.text('your turn'), findsOneWidget);
      expect(_opacityOf(tester, 'your turn'), lessThan(1));

      await tester.pump(RoundSubPanelLayer.exitDuration);
      expect(find.text('your turn'), findsNothing);
    });
  });

  group('no timer banner over a turn change', () {
    late ProviderContainer container;
    late _Recorder recorder;

    GameController notifier() =>
        container.read(gameControllerProvider.notifier);

    Future<void> enterRound(WidgetTester tester, {required int type}) async {
      SharedPreferences.setMockInitialValues({
        'user_id': _localId,
        'app_language': AppLanguage.english,
      });
      final prefs = await SharedPrefsService.init();
      final signalR = _FakeSignalRService();
      container = ProviderContainer(
        overrides: [
          sharedPrefsProvider.overrideWithValue(prefs),
          signalRServiceProvider.overrideWithValue(signalR),
          playGameHubBindingsProvider
              .overrideWithValue(_FakeHubBindings(signalR)),
        ],
      );
      addTearDown(container.dispose);
      final sub = container.listen(gameControllerProvider, (_, __) {});
      addTearDown(sub.close);
      recorder = _Recorder();
      await tester.pumpWidget(const SizedBox());
      notifier().applySessionEvent(
        PlayGameHubEvents.gameStarted,
        _gameJson(type: type),
      );
      await tester.pump();
    }

    testWidgets('What Do You Know', (tester) async {
      await enterRound(tester, type: 1);
      notifier().onTimeStarted(const {}, recorder.show);
      await tester.pump();
      expect(recorder.shown, isEmpty);
    });

    testWidgets('Auction', (tester) async {
      await enterRound(tester, type: 2);
      notifier().onTimeStarted(const {}, recorder.show);
      await tester.pump();
      expect(recorder.shown, isEmpty);
    });

    testWidgets('classic pacing keeps it', (tester) async {
      GamePace.fast = false;
      addTearDown(() => GamePace.fast = true);
      await enterRound(tester, type: 1);
      notifier().onTimeStarted(const {}, recorder.show);
      await tester.pump();
      expect(recorder.shown, hasLength(1));
    });
  });
}
