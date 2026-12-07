import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:homiletics/classes/language.dart';
import 'package:homiletics/classes/passage_schedule.dart';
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

Widget _app() => MaterialApp(
      locale: const Locale('en'),
      supportedLocales: [for (final l in Language.all) l.locale],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      theme: buildAppTheme(Brightness.light),
      home: Scaffold(
          body: ListView(children: [CurrentLesson(schedules: _weeks)])),
    );

int _page(WidgetTester tester) =>
    tester.widget<PageView>(find.byType(PageView)).controller!.page!.round();

void main() {
  setUpAll(() async {
    final Directory dir = await Directory.systemTemp.createTemp(
      'homiletics_current_lesson_test',
    );
    Hive.init(dir.path);
  });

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

  testWidgets('phones keep just the dots', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('weekCardPrevious')), findsNothing);
    expect(find.byKey(const ValueKey('weekCardNext')), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
