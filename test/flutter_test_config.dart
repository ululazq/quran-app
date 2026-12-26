import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Lays out with the fonts used on a phone; the default test font is a wide
/// square that reports overflows which cannot happen on a device.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final root = Platform.environment['FLUTTER_ROOT'];
  Future<ByteData> read(String path) async => ByteData.sublistView(await File(path).readAsBytes());

  final amiri = FontLoader('AmiriQuran')..addFont(read('assets/fonts/AmiriQuran-Regular.ttf'));
  await amiri.load();
  if (root != null) {
    for (final family in ['Roboto', 'FlutterTest']) {
      final loader = FontLoader(family);
      for (final weight in ['Regular', 'Medium', 'Bold']) {
        loader.addFont(read('$root/bin/cache/artifacts/material_fonts/Roboto-$weight.ttf'));
      }
      await loader.load();
    }
  }
  await testMain();
}
