import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:medfolio/main.dart';
import 'package:medfolio/screens/marker_detail.dart';
import 'package:medfolio/screens/overview.dart';
import 'package:medfolio/screens/result_edit.dart';
import 'package:medfolio/screens/settings.dart';
import 'package:medfolio/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> show(WidgetTester t, Widget Function() w, Size size) async {
    FlutterError.onError = (d) {
      final e = d.exceptionAsString();
      if (e.contains('GoogleFonts') || e.contains('google_fonts') || e.contains('Schibsted')) return;
      FlutterError.dumpErrorToConsole(d);
      throw d.exception;
    };
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    await t.runAsync(() async {
      await store.load();
      await store.wipe();
      await store.importJson(File('test/fixtures/demo.json').readAsStringSync());
    });
    await t.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: w()));
    await t.pump(const Duration(milliseconds: 500));
  }

  for (final size in const [Size(400, 860), Size(1400, 900)]) {
    final w = size.width.toInt();
    testWidgets('overview with tests due at $w', (t) async {
      await show(t, () => const Scaffold(body: OverviewScreen()), size);
      expect(find.textContaining('Doctor visit summary'), findsWidgets);
      await t.scrollUntilVisible(find.text('Tests due'), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text('Tests due'), findsOneWidget);
      addTearDown(t.view.reset);
    });
    testWidgets('marker with converted units at $w', (t) async {
      await show(t, () => const MarkerDetail(markerKey: 'fasting-glucose'), size);
      expect(find.textContaining('Report: 6.2 mmol/L'), findsOneWidget);
      addTearDown(t.view.reset);
    });
    testWidgets('results editor and edit dialog at $w', (t) async {
      await show(t, () => ResultsEditor(store.labs.last), size);
      await t.tap(find.byTooltip('Edit HbA1c'));
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('Edit result'), findsOneWidget);
      addTearDown(t.view.reset);
    });
    testWidgets('settings at $w', (t) async {
      await show(t, () => const SettingsScreen(), size);
      expect(find.textContaining('passphrase'), findsWidgets);
      addTearDown(t.view.reset);
    });
  }
}
