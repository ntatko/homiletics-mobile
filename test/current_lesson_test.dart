import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:homiletics/classes/language.dart';
import 'package:homiletics/classes/passage_schedule.dart';
import 'package:homiletics/classes/preferences.dart';
import 'package:homiletics/common/arrow_key_paging.dart';
import 'package:homiletics/components/current_lesson.dart';
import 'package:homiletics/l10n/generated/app_localizations.dart';
import 'package:homiletics/theme/app_theme.dart';

/// Three weeks, all rolled out, so the cards open on the last one.
final List<PassageSchedule> _weeks = [
  for (int i = 0; i < 3; i++)
    PassageSchedule(
      passage: 'John ${i + 1}',
      rollout: DateTime(2020, 1, 1 + 7 * i),
      lesson: 'Lesson ${i + 1}',
      study: 'https://example.org/john',
    ),
];

/// Ten weeks around today: five rolled out (the last, index 4, is this
/// week) and five still to come.
List<PassageSchedule> _aroundToday() {
  final DateTime now = DateTime.now();
  return [
    for (int i = 0; i < 10; i++)
      PassageSchedule(
        passage: 'Romans ${i + 1}',
        rollout: now.add(Duration(days: 7 * (i - 4) - 1)),
        lesson: 'Lesson ${i + 1}',
        study: 'https://example.org/romans',
      ),
  ];
}

Widget _app([List<PassageSchedule>? weeks]) => MaterialApp(
      locale: const Locale('en'),
      supportedLocales: [for (final l in Language.all) l.locale],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      theme: buildAppTheme(Brightness.light),
      builder: (context, child) => ArrowKeyPaging.wrap(child!),
      home: Scaffold(
        body: ListView(children: [
          CurrentLesson(schedules: weeks ?? _weeks),
          const TextField(key: ValueKey('field')),
        ]),
      ),
    );

int _page(WidgetTester tester) =>
    tester.widget<PageView>(find.byType(PageView)).controller!.page!.round();

void main() {
  setUpAll(() async {
    final Directory dir = await Directory.systemTemp.createTemp(
      'homiletics_current_lesson_test',
    );
    Hive.init(dir.path);
    await Preferences.init();
  });

  // Only the nudge test wants the first-run nudge.
  setUp(Preferences.markWeekCardsMoved);

  testWidgets('desktop shows arrows that page through the weeks', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    final Finder previous = find.byKey(const ValueKey('weekCardPrevious'));
    final Finder next = find.byKey(const ValueKey('weekCardNext'));
    expect(_page(tester), 2);
    expect(tester.widget<IconButton>(next).onPressed, isNull);

    await tester.tap(previous);
    await tester.pumpAndSettle();
    expect(_page(tester), 1);

    await tester.tap(previous);
    await tester.pumpAndSettle();
    expect(_page(tester), 0);
    expect(tester.widget<IconButton>(previous).onPressed, isNull);

    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(_page(tester), 1);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('a mouse can drag the cards', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(_page(tester), 2);

    await tester.drag(
      find.byType(PageView),
      const Offset(600, 0),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(_page(tester), 1);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('phones get the arrows too', (tester) async {
    await tester.pumpWidget(_app(_aroundToday()));
    await tester.pumpAndSettle();
    expect(_page(tester), 4);

    await tester.tap(find.byKey(const ValueKey('weekCardNext')));
    await tester.pumpAndSettle();
    expect(_page(tester), 5);

    await tester.tap(find.byKey(const ValueKey('weekCardPrevious')));
    await tester.tap(find.byKey(const ValueKey('weekCardPrevious')));
    await tester.pumpAndSettle();
    expect(_page(tester), 3);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('arrow keys flip the cards', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(_page(tester), 2);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(_page(tester), 1);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(_page(tester), 2);

    // Past the last card nothing happens.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(_page(tester), 2);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('arrow keys stay with a focused text field', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('field')));
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(_page(tester), 2);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('"This week" returns to the current week', (tester) async {
    await tester.pumpWidget(_app(_aroundToday()));
    await tester.pumpAndSettle();
    final Finder thisWeek = find.byKey(const ValueKey('weekCardThisWeek'));
    expect(_page(tester), 4);
    expect(thisWeek, findsNothing);

    // Ahead of this week: the button points back.
    for (int i = 0; i < 5; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
    }
    expect(_page(tester), 9);
    expect(
        find.descendant(
            of: thisWeek, matching: find.byIcon(Icons.arrow_back_rounded)),
        findsOneWidget);
    await tester.tap(thisWeek);
    await tester.pumpAndSettle();
    expect(_page(tester), 4);
    expect(thisWeek, findsNothing);

    // Behind it: the button points forward.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(
        find.descendant(
            of: thisWeek, matching: find.byIcon(Icons.arrow_forward_rounded)),
        findsOneWidget);
    await tester.tap(thisWeek);
    await tester.pumpAndSettle();
    expect(_page(tester), 4);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('arrow keys still work after clicking an arrow button',
      (tester) async {
    await tester.pumpWidget(_app(_aroundToday()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('weekCardPrevious')));
    await tester.pumpAndSettle();
    expect(_page(tester), 3);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(_page(tester), 2);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(_page(tester), 4);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  // People have long missed that the cards slide to other weeks.
  testWidgets('the next and previous weeks peek in at the sides',
      (tester) async {
    await tester.pumpWidget(_app(_aroundToday()));
    await tester.pumpAndSettle();
    final double width =
        tester.view.physicalSize.width / tester.view.devicePixelRatio;
    expect(find.text('Romans 5'), findsOneWidget);
    expect(tester.getRect(find.text('Romans 6')).left, lessThan(width));
    expect(tester.getRect(find.text('Romans 4')).right, greaterThan(0));
  });

  // Runs last: the nudge happens at most once per launch.
  testWidgets('nudges the cards until they have been moved once',
      (tester) async {
    await tester.runAsync(() => Hive.box('user').delete('hasMovedWeekCards'));
    expect(Preferences.shouldNudgeWeekCards, isTrue);

    await tester.pumpWidget(_app(_aroundToday()));
    await tester.pump();
    double page() =>
        tester.widget<PageView>(find.byType(PageView)).controller!.page!;
    expect(page(), 4);

    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 380));
    expect(page(), greaterThan(4.1), reason: 'slid toward next week');

    await tester.pumpAndSettle();
    expect(page(), 4, reason: 'and back');
    expect(Preferences.shouldNudgeWeekCards, isTrue,
        reason: "the nudge itself doesn't count");

    await tester.tap(find.byKey(const ValueKey('weekCardNext')));
    await tester.pumpAndSettle();
    // Hive writes the cache before the file; let it finish.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    expect(Preferences.shouldNudgeWeekCards, isFalse);
  });
}
