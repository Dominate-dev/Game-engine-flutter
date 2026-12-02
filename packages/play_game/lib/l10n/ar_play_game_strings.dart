import 'play_game_strings.dart';

class ArPlayGameStrings extends PlayGameStrings {
  const ArPlayGameStrings();

  @override
  String get waitingTitle => 'الانتظار';

  @override
  String get searchingPlayers => 'جاري البحث عن لاعب، انتظر قليلا من فضلك…';

  @override
  String get exitTheGame => 'خروج من اللعبة';

  @override
  String get areYouSureYouWantToGoOut =>
      'هل أنت متأكد من أنك تريد الخروج؟';

  @override
  String get generalGame => 'لعبة عامة';

  @override
  String get playerVersusPlayer => 'لاعب ضد لاعب';

  @override
  String get iAmReady => 'أنا مستعد';

  @override
  String get playerReplaceHint => 'سيتم استبدال اللاعب\nإذا لم يضغط زر أنا مستعد';

  @override
  String get readyCountdownHint => 'اضغط زر أنا مستعد\nقبل انتهاء العد التنازلي';

  @override
  String get pitchNumber => 'رقم الملعب';

  @override
  String get waitingForPlayer => 'بانتظار دخول\nاللاعب';

  @override
  String get roundPrefix => 'الجولة';

  @override
  String get codeCopied => 'تم نسخ الرمز';

  @override
  String shareGameMessage(String code) {
    return '⚽🔥 أنا في الملعب بانتظارك!\n'
        '😍⚽🎮 يلا ندخل الملعب ونستمتع بأقوى مباراة!\n'
        'استخدم هذا الكود وانضم إلي الآن:\n'
        '🔹 [$code] 🔹\n'
        'أو اضغط على الرابط:';
  }

  @override
  String get shareSheetTitle => 'مشاركة عبر';

  @override
  String get pass => 'باس';

  @override
  String get passAlert => 'انتبه! يمكنك استعمال زر باس مرة واحدة فقط';

  @override
  String get report => 'إبلاغ';

  @override
  String reportEmailSubject(String questionId) {
    return 'يوجد خطأ في السؤال رقم: $questionId';
  }

  @override
  String get result => 'النتيجة';

  @override
  String get roundHeading => 'جولة: ماذا تعرف؟';

  @override
  String get auctionRoundHeading => 'جولة: المزاد';

  @override
  String get bellRoundHeading => 'جولة: الجرس';

  @override
  String get comeBackRoundHeading => 'جولة: التعويض';

  @override
  String get breakerRoundHeading => 'جولة: كسر التعادل';

  @override
  String get bidding => 'مزاودة';

  @override
  String get takeTheTurn => 'خذ الدور';

  @override
  String get chooseTheNumberOfAnswers => 'اختر عدد الإجابات';

  @override
  String get choose => 'اختر';

  @override
  String get howManyAnswersPrefix => 'كم إجابة تستطيع أن تذكر خلال';

  @override
  String get secondAuction => 'ثانية؟';

  @override
  String get numberOfAttempts => 'عدد محاولاتك: ';

  @override
  String get strike => 'سترايك';

  @override
  String get timeout => 'انتهى الوقت';

  @override
  String get startTimer => 'بدأ الوقت';

  @override
  @override
  String get startIncreasing => 'ابدأ المزايدة';

  @override
  String get skip => 'تخطي';

  @override
  String get correctAnswer => 'إجابة صحيحة';

  @override
  String correctAnswerMessage(String playerName) =>
      'أجاب $playerName إجابة صحيحة';

  @override
  String get wrongAnswer => 'إجابة خاطئة';

  @override
  String get youAreFastest => 'أنت الأسرع!';

  @override
  String get opponentIsFastest => 'منافسك هو الأسرع!';

  @override
  String get yourTurnNowLabel => 'دورك\nالآن';

  @override
  String get turnLabel => 'دور';

  @override
  String attemptsWarning(int count) {
    if (count == 1) {
      return 'انتبه! لديك محاولة واحدة فقط للإجابة';
    }
    if (count == 2) {
      return 'انتبه! لديك محاولتان فقط للإجابة';
    }
    return 'انتبه! لديك $count محاولات فقط للإجابة';
  }

  @override
  String get lobbyPlayTitle => 'لوبي اللعب';

  @override
  String get lobbyPrivateTitle => 'لوبي خاص';

  @override
  String get wdykRoundTitle => 'ماذا تعرف';

  @override
  String get auctionRoundTitle => 'المزاد';

  @override
  String get bellRoundTitle => 'الجرس';

  @override
  String get comeBackRoundTitle => 'جولة التعويض';

  @override
  String get breakerRoundTitle => 'جولة كسر التعادل';

  @override
  String get finishRoundTitle => 'انتهت الجولة';

  @override
  String get readyGameTitle => 'استعد، ستبدأ الجولة التالية بعد قليل';

  @override
  String get winTitle => 'أنت الفائز!';

  @override
  String get winMessage => 'تهانينا! لقد فزت في التحدي';

  @override
  String get rewards => 'المكافآت';

  @override
  String get collectRewards => 'اجمع المكافآت';

  @override
  String get lossTitle => 'لقد خسرت';

  @override
  String get lossMessage => 'حظاً أوفر في المرة القادمة.';

  @override
  String get goodLuck => 'حظاً أوفر';

  @override
  String get theGameIsOver => 'تم إنهاء اللعبة';

  @override
  String get back => 'رجوع';

  @override
  String get soundEffects => 'المؤثرات الصوتية';

  @override
  String get music => 'الموسيقى';

  @override
  String get save => 'حفظ';

  @override
  String get owned => 'أملكها';

  @override
  String get buying => 'الشراء';

  @override
  String get buy => 'شراء';

  @override
  String get areYouSureYouWantToBuy => 'هل أنت متأكد من أنك تريد الشراء؟';

  @override
  String get confirm => 'تأكيد';

  @override
  String get interests => 'الاهتمامات';

  @override
  String get wrongGameCode => 'هذه اللعبة غير موجودة';

  @override
  String get creatorTerminatedGame => 'قام مُنشئ الملعب بإنهاء اللعبة';
}
