import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucent/main.dart';
import 'package:lucent/theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('dark tokens are Fluorite on Obsidian', () {
    const c = LucentColors.dark;
    expect(c.bg, const Color(0xFF0D0E12));
    expect(c.accent, const Color(0xFF7DDBC4));
    expect(c.accentKeycap, const Color(0xFF2F8F7A));
    expect(c.onAccent, const Color(0xFF0D0E12));
    expect(c.keycap, const Color(0xFF050608));
    expect(c.lineStrong, const Color(0xFF6A7080));
  });

  test('light tokens are Fluorite on Quartz', () {
    const c = LucentColors.light;
    expect(c.bg, const Color(0xFFF2F3F5));
    expect(c.accent, const Color(0xFF0F7260));
    expect(c.onAccent, const Color(0xFFFFFFFF));
    expect(c.keycap, const Color(0xFFC3C8D2));
    expect(c.ink, const Color(0xFF16181E));
    expect(c.ink3, const Color(0xFF7D838F));
  });

  test('type roles use the three families', () {
    final t = LucentText.of(LucentColors.dark);
    expect(t.displayAmount.fontFamily, 'Geist Mono');
    expect(t.displayAmount.fontSize, 40);
    expect(t.displayAmount.fontWeight, FontWeight.w600);
    expect(t.displayAmount.fontFeatures, contains(const FontFeature.tabularFigures()));
    expect(t.displayAmount.height, 44 / 40);
    expect(t.label.fontFamily, 'Departure Mono');
    expect(t.label.fontSize, 11);
    expect(t.label.letterSpacing, 0.6);
    expect(t.label.color, LucentColors.dark.ink2);
    expect(t.body.fontFamily, 'Geist');
    expect(t.body.fontSize, 15);
    expect(t.caption.fontSize, 13);
    expect(t.caption.color, LucentColors.dark.ink2);
    expect(t.pixelDisplay.fontSize, 22);
  });

  test('font licences are registered', () async {
    registerFontLicences();
    final packages = <String>{};
    await for (final l in LicenseRegistry.licenses) {
      packages.addAll(l.packages);
    }
    expect(packages, containsAll(['Geist font', 'Departure Mono font']));
  });
}
