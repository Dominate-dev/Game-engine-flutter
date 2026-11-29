// The judge's controls between questions and between rounds.
//
// On staging (29 Nov) the "Who takes the bid?" panel came back for a few
// seconds after the last Auction question was settled, until the Bell round
// started: the round's end clears the Auction step, and the screen treated
// "no step" as "bidding". The "Did Ali make the bid?" buttons also stayed up
// after the judge answered them. What Do You Know did the same: its last
// question's "Start timer" came back after the round ended, until Auction
// began. A round that is over, and a question that is settled, show nothing to
// tap until the server opens the next step.

import 'dart:async';

import 'package:coreapp/coreapp.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:play_game/play_game.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSignalRService extends SignalRService {
  @override
  bool get isConnected => true;

  @override
  bool get hasLiveConnection => true;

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

  final _events = StreamController<GameHubEvent>.broadcast(sync: true);

  @override
  Stream<GameHubEvent> get stream => _events.stream;

  @override
  void bindAll() {}

  @override
  void bindEvents(Iterable<String> eventNames) {}

  void emit(String name, [Map<String, dynamic>? data]) =>
      _events.add(GameHubEvent(name: name, data: data));

  @override
  void dispose() {
    _events.close();
  }
}

class _FakeNetworkInfo implements NetworkInfo {
  @override
  bool get isOnline => true;
  @override
  Future<bool> get isConnected async => true;
  @override
  Stream<bool> get onStatusChange => const Stream<bool>.empty();
  @override
  void dispose() {}
}

class _FakeAudioService extends AudioService {
  @override
  Future<void> start(
    String asset, {
    AudioSourceType type = AudioSourceType.sfx,
    String? package,
    bool? loop = true,
    double? volume,
  }) async {}

  @override
  Future<void> playSfx(String asset, {String? package, double? volume}) async {}
}

const _gameId = '11111111-2222-3333-4444-555555555555';
const _p1 = '471';
const _p2 = '472';

Map<String, dynamic> _question(int id) => {
      'id': id,
      'text': 'سؤال $id',
      'textEn': 'Question $id',
      'type': 1,
      'answers': [
        for (final a in [1, 2, 3])
          {'id': id * 10 + a, 'text': 'ج$a', 'textEn': 'A$a'},
      ],
      'maxCorrectAnswersCount': 100,
      'questionNumber': 2,
      'roundTotalQuestionsCount': 2,
      HubEventPayload.gameIdKey: _gameId,
    };

Map<String, dynamic> _game({int status = 1, bool withPlayers = false}) => {
      'id': _gameId,
      'mode': 3,
      'status': status,
      'type': 1,
      'groupId': 'grp',
      'players': withPlayers
          ? [
              {'id': _p1, 'playerName': 'Ali', 'isReady': true},
              {'id': _p2, 'playerName': 'Sara', 'isReady': true},
            ]
          : <Object>[],
      if (withPlayers) 'currentQuestion': _question(10),
      if (withPlayers) 'currentTurn': _p1,
      HubEventPayload.gameIdKey: _gameId,
    };

Map<String, dynamic> _args(List<Object?> values) => {
      for (var i = 0; i < values.length; i++) 'arg$i': values[i],
      HubEventPayload.gameIdKey: _gameId,
    };

void main() {
  late ProviderContainer container;
  late _FakeHubBindings hub;
  late JudgeStrings strings;

  Future<void> pumpJudge(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'user_id': '47',
      'app_language': AppLanguage.english,
    });
    final prefs = await SharedPrefsService.init();
    final signalR = _FakeSignalRService();
    hub = _FakeHubBindings(signalR);
    container = ProviderContainer(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        signalRServiceProvider.overrideWithValue(signalR),
        playGameHubBindingsProvider.overrideWithValue(hub),
        audioServiceProvider.overrideWithValue(_FakeAudioService()),
        networkInfoProvider.overrideWithValue(_FakeNetworkInfo()),
        hasInternetProvider.overrideWith((ref) => Stream<bool>.value(true)),
        signalRStatusProvider.overrideWith(
          (ref) => Stream<SignalRStatus>.value(SignalRStatus.connected),
        ),
      ],
    );
    addTearDown(container.dispose);
    strings = container.read(judgeStringsProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: JudgeScreen()),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  /// A Judge game in the Auction round, on its last question, with Ali
  /// answering a bid of 2 and the server asking the judge whether he made it.
  Future<void> toConfirmation(WidgetTester tester) async {
    final judge = container.read(judgeControllerProvider.notifier);
    hub.emit(PlayGameHubEvents.gameCreated, _game());
    await judge.start('Ali', 'Sara', const []);
    hub.emit(
      PlayGameHubEvents.gameStarted,
      _game(status: 3, withPlayers: true),
    );
    hub.emit(PlayGameHubEvents.nextRoundStarted, _args([2]));
    hub.emit(PlayGameHubEvents.nextQuestion, _question(20));
    hub.emit(PlayGameHubEvents.auctionBiddingPhaseStarted, _args([]));
    await tester.pump();
    expect(find.text(strings.whoBids), findsOneWidget,
        reason: 'the bidding phase shows the bid controls');

    hub.emit(PlayGameHubEvents.auctionAnswerPhaseStarted, {
      'playerId': _p1,
      'bidValue': 2,
      HubEventPayload.gameIdKey: _gameId,
    });
    hub.emit(
      PlayGameHubEvents.showAuctionConfirmationDialog,
      _args([]),
    );
    await tester.pump();
    expect(find.text(strings.didMakeIt('Ali')), findsOneWidget);
  }

  testWidgets('a settled auction question leaves nothing to tap',
      (tester) async {
    await pumpJudge(tester);
    await toConfirmation(tester);

    hub.emit(PlayGameHubEvents.playerWonAuctionRound, _args([_p1]));
    await tester.pump();

    expect(find.text(strings.didMakeIt('Ali')), findsNothing);
    expect(find.text(strings.whoBids), findsNothing);
  });

  testWidgets('the bid panel does not come back after the round ends',
      (tester) async {
    await pumpJudge(tester);
    await toConfirmation(tester);

    hub.emit(PlayGameHubEvents.playerWonAuctionRound, _args([_p1]));
    hub.emit(PlayGameHubEvents.roundFinished, _args([]));
    await tester.pump();

    expect(find.text(strings.whoBids), findsNothing,
        reason: 'the Auction round is over; Bell has not started yet');
  });

  testWidgets('a new auction question waits for the server to open bidding',
      (tester) async {
    await pumpJudge(tester);
    await toConfirmation(tester);

    hub.emit(PlayGameHubEvents.playerWonAuctionRound, _args([_p1]));
    hub.emit(PlayGameHubEvents.nextQuestion, _question(21));
    await tester.pump();
    expect(find.text(strings.whoBids), findsNothing,
        reason: 'a bid sent before the server opens bidding is refused');

    hub.emit(PlayGameHubEvents.auctionBiddingPhaseStarted, _args([]));
    await tester.pump();
    expect(find.text(strings.whoBids), findsOneWidget);
  });

  group('a finished round offers nothing until the next one starts', () {
    /// Button labels may be drawn in capitals.
    Finder label(String text) => find.textContaining(
          RegExp('^${RegExp.escape(text)}\$', caseSensitive: false),
        );

    Future<void> started(WidgetTester tester) async {
      final judge = container.read(judgeControllerProvider.notifier);
      hub.emit(PlayGameHubEvents.gameCreated, _game());
      await judge.start('Ali', 'Sara', const []);
      hub.emit(
        PlayGameHubEvents.gameStarted,
        _game(status: 3, withPlayers: true),
      );
      await tester.pump();
    }

    testWidgets('What Do You Know', (tester) async {
      await pumpJudge(tester);
      await started(tester);
      expect(label(strings.startTimer), findsOneWidget,
          reason: 'a question in play offers its timer');

      hub.emit(PlayGameHubEvents.roundFinished, _args([]));
      await tester.pump();
      expect(label(strings.startTimer), findsNothing,
          reason: 'the question is over; Auction has not started');

      hub.emit(PlayGameHubEvents.nextRoundStarted, _args([2]));
      hub.emit(PlayGameHubEvents.nextQuestion, _question(20));
      hub.emit(PlayGameHubEvents.auctionBiddingPhaseStarted, _args([]));
      await tester.pump();
      expect(find.text(strings.whoBids), findsOneWidget,
          reason: 'the next round brings its controls back');
    });

    testWidgets('Bell', (tester) async {
      await pumpJudge(tester);
      await started(tester);
      hub.emit(PlayGameHubEvents.nextRoundStarted, _args([3]));
      hub.emit(PlayGameHubEvents.nextQuestion, _question(30));
      await tester.pump();
      expect(find.text(strings.whoRang), findsOneWidget);

      hub.emit(PlayGameHubEvents.roundFinished, _args([]));
      await tester.pump();
      expect(find.text(strings.whoRang), findsNothing);
    });

    testWidgets('Comeback', (tester) async {
      await pumpJudge(tester);
      await started(tester);
      hub.emit(PlayGameHubEvents.nextRoundStarted, _args([4]));
      hub.emit(PlayGameHubEvents.nextQuestion, _question(40));
      await tester.pump();
      expect(label(strings.startTimer), findsOneWidget);

      hub.emit(PlayGameHubEvents.roundFinished, _args([]));
      await tester.pump();
      expect(label(strings.startTimer), findsNothing,
          reason: 'a tie goes to Breaker; nothing to start in the gap');
    });
  });
}
