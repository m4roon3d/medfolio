import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medfolio/brand.dart';

void main() {
  test('brand icon files are present', () {
    for (final f in [
      'logo.png',
      'app-icon-1024.png',
      'app-icon-background.png',
      'app-icon-foreground.png',
      'app-icon-monochrome.png',
    ]) {
      expect(File('assets/brand/$f').existsSync(), isTrue, reason: f);
    }
  });

  testWidgets('logo renders at the asked size', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Center(child: MedfolioLogo(size: 30)))));
    expect(tester.getSize(find.byType(Image)), const Size(30, 30));
    expect(tester.widget<Image>(find.byType(Image)).semanticLabel, 'medfolio');
  });
}
