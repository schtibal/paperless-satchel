import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

const _res = 'android/app/src/main/res';
const _iosIcons = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';

// Pixels per dp.
const _densities = {
  'mdpi': 1.0,
  'hdpi': 1.5,
  'xhdpi': 2.0,
  'xxhdpi': 3.0,
  'xxxhdpi': 4.0,
};

/// The size and transparency in the header of the PNG at [path].
({int width, int height, bool hasAlpha}) _png(String path) {
  final bytes = File(path).readAsBytesSync();
  final header = ByteData.sublistView(bytes);
  final colorType = header.getUint8(25);
  return (
    width: header.getUint32(16),
    height: header.getUint32(20),
    hasAlpha: colorType == 4 || colorType == 6,
  );
}

/// The distance in dp from the center to the farthest visible pixel of the
/// 108 dp layer at [path].
Future<double> _radius(String path) async {
  final codec = await ui.instantiateImageCodec(File(path).readAsBytesSync());
  final image = (await codec.getNextFrame()).image;
  final pixels = (await image.toByteData())!;
  final size = image.width;
  var farthest = 0.0;
  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      if (pixels.getUint8((y * size + x) * 4 + 3) < 128) continue;
      final dx = x + 0.5 - size / 2;
      final dy = y + 0.5 - size / 2;
      farthest = max(farthest, sqrt(dx * dx + dy * dy));
    }
  }
  return farthest * 108 / size;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Android', () {
    for (final MapEntry(key: density, value: scale) in _densities.entries) {
      for (final (name, dp) in [
        ('ic_launcher', 48),
        ('ic_launcher_foreground', 108),
        ('ic_launcher_monochrome', 108),
      ]) {
        test('$name is $dp dp at $density', () {
          final png = _png('$_res/mipmap-$density/$name.png');

          expect(png.width, dp * scale);
          expect(png.height, dp * scale);
        });
      }
    }

    test('adaptive icon has every layer', () {
      final xml = File('$_res/mipmap-anydpi-v26/ic_launcher.xml')
          .readAsStringSync();

      expect(xml, contains('<background android:drawable="@color/'));
      expect(xml, contains('"@mipmap/ic_launcher_foreground"'));
      expect(xml, contains('"@mipmap/ic_launcher_monochrome"'));
    });

    for (final layer in ['foreground', 'monochrome']) {
      test('$layer stays inside the 66 dp safe zone', () async {
        final path = '$_res/mipmap-xxxhdpi/ic_launcher_$layer.png';
        final radius = await _radius(path);

        expect(radius, inInclusiveRange(25, 33));
      });
    }
  });

  group('iOS', () {
    final contents = jsonDecode(
      File('$_iosIcons/Contents.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    for (final entry in contents['images'] as List<dynamic>) {
      final image = entry as Map<String, dynamic>;
      final file = image['filename'] as String;

      test('$file has the listed size and no transparency', () {
        final points = double.parse((image['size'] as String).split('x').first);
        final scale = int.parse((image['scale'] as String).replaceAll('x', ''));
        final png = _png('$_iosIcons/$file');

        expect(png.width, points * scale);
        expect(png.height, points * scale);
        expect(png.hasAlpha, isFalse);
      });
    }
  });

  test('Windows icon has every size', () {
    final bytes = File('windows/runner/resources/app_icon.ico')
        .readAsBytesSync();
    final header = ByteData.sublistView(bytes);
    final count = header.getUint16(4, Endian.little);
    final sizes = [
      // A width of 0 means 256.
      for (var i = 0; i < count; i++)
        bytes[6 + i * 16] == 0 ? 256 : bytes[6 + i * 16],
    ];

    expect(sizes, [16, 24, 32, 48, 64, 128, 256]);
  });
}
