import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sajadah/ui/tracing.dart';

/// Each separate piece of a letter (its body and each dot) must be traced before the star, so the pieces must be
/// found: a dot close to the body, as in jim, is still a piece of its own. Dots that touch each other in the font
/// (the two of ta; two of the three of tsa) are one piece, and this font draws a lone ya without dots, as the mushaf does.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final font = File('assets/fonts/madina.otf').readAsBytesSync();
    await (FontLoader('Madina')..addFont(Future.value(ByteData.view(Uint8List.fromList(font).buffer)))).load();
  });

  int pieces(LetterInk ink) => ink.parts.toSet().length;

  for (final (letter, want) in [('ا', 1), ('ب', 2), ('ج', 2), ('ت', 2), ('ث', 3), ('خ', 2), ('ي', 1)]) {
    testWidgets('$letter has $want pieces', (tester) async {
      final ink = (await tester.runAsync(() => LetterInk.make(letter, 400)))!;
      expect(pieces(ink), want);
      expect(ink.points.length, greaterThan(20));
    });
  }
}
