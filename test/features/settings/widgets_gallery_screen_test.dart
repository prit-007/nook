import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nook/core/platform/home_widget_service.dart';
import 'package:nook/features/home/widgets/home_widget_preview.dart';
import 'package:nook/features/settings/widgets_gallery_screen.dart';

class _FakeHomeWidgetService extends HomeWidgetService {
  final List<String> pinnedProviders = [];

  @override
  Future<bool> requestPinWidget(String providerName) async {
    pinnedProviders.add(providerName);
    return true;
  }
}

void main() {
  testWidgets(
      'WidgetsGalleryScreen renders all 3 widget mockups and pins on tap',
      (tester) async {
    final fakeService = _FakeHomeWidgetService();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          homeWidgetServiceProvider.overrideWithValue(fakeService),
        ],
        child: const MaterialApp(
          home: WidgetsGalleryScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Home Screen Widgets'), findsOneWidget);
    expect(find.text('Pinned Note + Quick Capture'), findsOneWidget);
    expect(find.byType(HomeWidgetPreview), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Quick Capture Strip'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Quick Capture Strip'), findsOneWidget);
    expect(find.byType(QuickCaptureBarWidgetPreview), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byType(RemindersWidgetPreview),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Upcoming Reminders'), findsAtLeastNWidgets(1));
    expect(find.byType(RemindersWidgetPreview), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Nook Shelf'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Nook Shelf'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Nook Today'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Nook Today'), findsOneWidget);

    // Scroll to the "Add to Home Screen" button for Nook Today and tap it.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    final addButtons = find.text('Add to Home Screen');
    await tester.ensureVisible(addButtons.last);
    await tester.pumpAndSettle();
    await tester.tap(addButtons.last);
    await tester.pumpAndSettle();

    expect(
      fakeService.pinnedProviders,
      contains(HomeWidgetService.androidTodayProviderName),
    );
  });
}
