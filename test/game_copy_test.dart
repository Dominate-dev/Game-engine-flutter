import 'package:coreapp/coreapp.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:play_game/play_game.dart';

/// The wording players read during a game, in both languages. Each case was
/// a mistake found in the copy sweep of 2 Dec 2026; the reason is beside it.
void main() {
  final en = PlayGameStrings.english;
  final ar = PlayGameStrings.arabic;

  group('English game copy', () {
    test('the auction button is a command: Bid', () {
      // Same word as the native app's button ("مزاودة" = "Bid").
      expect(en.bidding, 'Bid');
    });

    test('the auction question does not say "answers ... answer"', () {
      expect(
        en.howManyAnswersPrompt('30'),
        'How many answers can you give in 30 seconds?',
      );
    });

    test('the clock-start overlay announces, it does not instruct', () {
      // Shown when the server starts the clock (Arabic: "بدأ الوقت").
      expect(en.startTimer, 'Timer started');
    });

    test('the auction opening says what starts', () {
      expect(en.startIncreasing, 'Start\nbidding');
    });

    test('the opponent is not assumed to be a man', () {
      expect(en.opponentIsFastest, 'Your opponent\nis the fastest!');
    });

    test('phones are tapped, and the button name is quoted', () {
      expect(en.readyCountdownHint, 'Tap "I\'m ready" before\nthe countdown ends');
      expect(
        en.playerReplaceHint,
        'The player will be replaced if they don\'t tap "I\'m ready"',
      );
    });

    test('round names are spelled one way', () {
      expect(en.comeBackRoundTitle, 'Comeback');
    });

    test('the overlay at the end of an auction says the round is over', () {
      expect(en.finishRoundTitle, 'Round over');
    });

    test('running out of time reads naturally', () {
      expect(en.timeout, "Time's up");
    });

    test('the loss banner does not wish good luck', () {
      expect(en.goodLuck, 'Hard luck!');
    });

    test('the host ending a game is a full sentence', () {
      expect(en.creatorTerminatedGame, 'The host ended the game');
    });
  });

  group('Arabic game copy', () {
    test('hamza on إ/أ where the word needs it', () {
      expect(ar.report, 'إبلاغ');
      expect(ar.correctAnswer, 'إجابة صحيحة');
      expect(ar.correctAnswerMessage('سارة'), 'أجاب سارة إجابة صحيحة');
      expect(ar.chooseTheNumberOfAnswers, 'اختر عدد الإجابات');
      expect(ar.youAreFastest, 'أنت الأسرع!');
      expect(ar.winTitle, 'أنت الفائز!');
      expect(ar.theGameIsOver, 'تم إنهاء اللعبة');
      expect(ar.areYouSureYouWantToGoOut, 'هل أنت متأكد من أنك تريد الخروج؟');
      expect(ar.areYouSureYouWantToBuy, 'هل أنت متأكد من أنك تريد الشراء؟');
    });

    test('no hamza on انتهى and استعد (hamzat wasl)', () {
      expect(ar.timeout, 'انتهى الوقت');
      expect(ar.readyGameTitle, 'استعد، ستبدأ الجولة التالية بعد قليل');
    });

    test('the button that confirms the count is a command', () {
      expect(ar.choose, 'اختر');
    });

    test('the auction question reads naturally', () {
      expect(ar.howManyAnswersPrompt('30'), 'كم إجابة تستطيع أن تذكر خلال 30 ثانية؟');
    });

    test('the opponent is named as the opponent', () {
      expect(ar.opponentIsFastest, 'منافسك هو الأسرع!');
    });

    test('attempts agree in number and are spelled with ة', () {
      expect(ar.attemptsWarning(1), 'انتبه! لديك محاولة واحدة فقط للإجابة');
      expect(ar.attemptsWarning(2), 'انتبه! لديك محاولتان فقط للإجابة');
      expect(ar.attemptsWarning(3), 'انتبه! لديك 3 محاولات فقط للإجابة');
    });

    test('the button is named without quotes, which misplace in RTL', () {
      // Straight quotes at the edge of a right-to-left line were drawn at
      // the wrong end (seen on iOS: "اضغط "أنا مستعد). "زر" names the button.
      expect(ar.readyCountdownHint, 'اضغط زر أنا مستعد\nقبل انتهاء العد التنازلي');
      expect(ar.playerReplaceHint, 'سيتم استبدال اللاعب\nإذا لم يضغط زر أنا مستعد');
    });

    test('no stray punctuation or spaces', () {
      expect(ar.winMessage, 'تهانينا! لقد فزت في التحدي');
      expect(ar.reportEmailSubject('12'), 'يوجد خطأ في السؤال رقم: 12');
      expect(
        AppStrings.forLanguage(AppLanguage.arabic).reconnectNetworkGame,
        'يرجى الانتظار، يتم\nالآن التحقق من اتصال\nالإنترنت…',
      );
    });

    test('the bid button keeps the product word', () {
      // Both native apps use "مزاودة" for this button; it stays.
      expect(ar.bidding, 'مزاودة');
    });
  });

  group('Judge copy', () {
    test('the tiebreaker is spelled as in the rest of the game', () {
      expect(JudgeStrings.english.roundName(5), 'Tiebreaker');
    });

    test('the all-answers notice is a sentence', () {
      expect(JudgeStrings.english.noAnswersLeft, 'All listed answers were given');
    });
  });
}
