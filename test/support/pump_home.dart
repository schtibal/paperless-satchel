import 'package:flutter/widgets.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:paperless_satchel/app.dart';
import 'package:paperless_satchel/app_router.dart';
import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/accounts/start_state.dart';
import 'package:paperless_satchel/core/lock/device_auth.dart';
import 'package:paperless_satchel/core/lock/lock_notifier.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/core/routing/app_paths.dart';

import 'fake_accounts.dart';
import 'fake_correspondents.dart';
import 'fake_device_auth.dart';
import 'fake_documents.dart';
import 'fake_documents.dart' as fake show documentsOverride;
import 'fake_documents_server.dart';
import 'fake_field_names.dart';
import 'fake_lock.dart';
import 'fake_pdf_view.dart';
import 'fake_saved_views.dart';
import 'fake_statistics.dart';
import 'fake_search.dart';
import 'fake_start.dart';
import 'fake_tags.dart';
import 'fake_views.dart';
import 'window_size.dart';

/// What a test changes in the whole app.
typedef Home = ({FakeStart start, FakeLock lock, GoRouter router});

extension PumpHome on WidgetTester {
  /// Shows the whole app in a window of [size], logged in to account a, on the
  /// document browser, or on the [dashboard], which the app starts on. There
  /// is an account b too.
  Future<Home> pumpHome(
    Size size, {
    FakeCorrespondents? correspondents,
    FakeDocumentsServer? documents,
    FakeAllTags? tags,
    FakeTagsMode? tagsMode,
    List<Override>? savedViews,
    Override? statistics,
    Override? documentsOverride,
    bool dashboard = false,
  }) async {
    setWindow(size);
    final start = FakeStart(LoggedIn(fakeAccount('a')));
    final lock = FakeLock();
    final container = ProviderContainer(
      retry: noRetry,
      overrides: [
        startNotifierProvider.overrideWith(() => start),
        accountsNotifierProvider.overrideWith(
          () =>
              FakeAccounts([fakeStatus('a'), fakeStatus('b')], selectedId: 'a'),
        ),
        if (documentsOverride != null)
          documentsOverride
        else if (documents == null)
          fake.documentsOverride()
        else
          documents.override,
        ...namesOverrides(),
        correspondentsOverride(correspondents),
        ...searchOverrides(tags: tags),
        tagsModeOverride(tagsMode),
        viewsOverride(),
        fieldNamesOverride(),
        statistics ?? statisticsOverride(),
        ...savedViews ?? savedViewsOverrides(),
        ...pdfOverrides(),
        lockNotifierProvider.overrideWith(() => lock),
        deviceAuthProvider.overrideWithValue(FakeDeviceAuth()),
      ],
    );
    addTearDown(container.dispose);
    await pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const SatchelApp(),
      ),
    );
    final router = container.read(appRouterProvider);
    await pumpAndSettle();
    if (!dashboard) {
      router.go(AppPaths.home('a'));
      await pumpAndSettle();
    }
    return (start: start, lock: lock, router: router);
  }
}
