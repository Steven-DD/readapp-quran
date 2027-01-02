import "package:al_furkan/src/screen/settings/settings_page.dart";
import "package:flutter/material.dart";

/// Legacy entry point redirected to the unified [SettingsPage] (`经书与外观设置`).
class QuranSettingsBottomSheet {
  const QuranSettingsBottomSheet._();

  static Future<void> show(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
    );
  }
}
