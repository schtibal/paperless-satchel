import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/domain/document_tag.dart';
import 'package:paperless_satchel/features/tags/domain/cloud_size.dart';
import 'package:paperless_satchel/features/tags/presentation/tag_cloud.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_tags.dart';
import '../../../support/fake_tags_server.dart';
import '../../../support/pump_app.dart';
import '../../../support/window_size.dart';

final _l10n = AppLocalizationsEn();

void main() {
  late ScrollController controller;

  setUp(() => controller = ScrollController());
  tearDown(() => controller.dispose());

  Future<void> pump(WidgetTester tester, List<DocumentTag> tags) {
    tester.setWindow(phone);
    return tester.pumpApp(
      Scaffold(
        body: TagCloud(tags: tags, controller: controller, onOpen: (_) {}),
      ),
    );
  }

  double size(WidgetTester tester, String name) =>
      tester.widget<Text>(find.text(name)).style!.fontSize!;

  testWidgets('sizes follow the number of documents', (tester) async {
    await pump(tester, fakeTagList);
    expect(size(tester, 'Tax'), maxCloudSize);
    expect(size(tester, 'empty'), minCloudSize);
    expect(size(tester, 'old'), minCloudSize);
    expect(size(tester, 'Health'), cloudSize(1, fewest: 0, most: 1200));
    expect(
      tester.getSize(find.text('Tax')).height,
      greaterThan(tester.getSize(find.text('Health')).height),
    );
  });

  testWidgets('if all have the same, none stands out', (tester) async {
    await pump(tester, const [
      DocumentTag(id: 1, name: 'One', documentCount: 4),
      DocumentTag(id: 2, name: 'Two', documentCount: 4),
    ]);
    expect(size(tester, 'One'), (minCloudSize + maxCloudSize) / 2);
    expect(size(tester, 'Two'), size(tester, 'One'));
  });

  testWidgets('follows the text size of the device', (tester) async {
    await pump(tester, fakeTagList);
    final before = tester.getSize(find.text('Tax')).height;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.text('Tax')).height, greaterThan(1.5 * before));
  });

  testWidgets('a long name is shown completely', (tester) async {
    await pump(tester, fakeTagList);
    final text = find.text(fakeTagList[2].name);
    expect(tester.widget<Text>(text).maxLines, isNull);
    expect(tester.getRect(text).right, lessThanOrEqualTo(phone.width));
    expect(tester.takeException(), isNull);
  });

  testWidgets('can be scrolled to the end', (tester) async {
    await pump(tester, manyTags(300));
    expect(controller.position.maxScrollExtent, greaterThan(0));
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pump();
    expect(
      tester.getRect(find.text('Tag 0300')).bottom,
      lessThanOrEqualTo(phone.height),
    );
  });

  testWidgets('the number of documents is read out', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, fakeTagList);
    for (final (tag, label) in [
      (fakeTagList[0], _l10n.tagWithCount('Tax', 1200)),
      (fakeTagList[3], _l10n.tagWithCount('empty', 0)),
      // It is not known.
      (fakeTagList[4], 'old'),
    ]) {
      expect(
        tester.getSemantics(find.bySemanticsLabel(label)),
        isSemantics(label: label, isButton: true, hasTapAction: true),
        reason: tag.name,
      );
    }
    semantics.dispose();
  });
}
