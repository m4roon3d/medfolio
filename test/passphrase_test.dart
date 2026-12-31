import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:medfolio/screens/settings.dart';
import 'package:medfolio/theme.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  testWidgets('both passphrase boxes take typing and must match', (t) async {
    FlutterError.onError = (_) {};
    String? got = 'unset';
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Builder(
        builder: (c) => Scaffold(
          body: TextButton(
            onPressed: () async => got = await showDialog<String>(context: c, builder: (_) => const PassphraseDialog(confirm: true)),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await t.tap(find.text('open'));
    await t.pump(const Duration(milliseconds: 400));
    await t.enterText(find.widgetWithText(TextField, 'Passphrase'), 'longpass1');
    await t.testTextInput.receiveAction(TextInputAction.next);
    await t.pump();
    final repeat = find.widgetWithText(TextField, 'Repeat passphrase');
    expect(t.widget<TextField>(repeat).focusNode!.hasFocus, isTrue);
    await t.tap(repeat);
    t.testTextInput.enterText('longpass2');
    await t.pump();
    await t.tap(find.text('Protect and save'));
    await t.pump();
    expect(find.textContaining("don't match"), findsOneWidget);
    await t.enterText(repeat, 'longpass1');
    await t.tap(find.text('Protect and save'));
    await t.pump(const Duration(milliseconds: 400));
    expect(got, 'longpass1');
  });
}
