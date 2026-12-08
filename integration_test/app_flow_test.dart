import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:panscience_hub/main.dart';

/// Walks every hub screen. Prints `SHOT:<name>` so a host script can take a
/// simulator screenshot (WebViews are native and need a device capture).
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> wait(WidgetTester t, int ms) async {
    final end = DateTime.now().add(Duration(milliseconds: ms));
    while (DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 100));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }

  Future<void> shot(WidgetTester t, String name) async {
    await wait(t, 600);
    // ignore: avoid_print
    print('SHOT:$name');
    await wait(t, 1800);
  }

  testWidgets('hub flow', (t) async {
    await t.pumpWidget(const PanScienceHubApp());
    await wait(t, 1500);
    expect(find.text('Your workspace'), findsOneWidget);
    await shot(t, '01-home');

    // Open OwnTasks: splash, then the loaded page.
    await t.tap(find.text('OwnTasks'));
    await wait(t, 300);
    await shot(t, '02-tasks-splash');
    await wait(t, 6000);
    await shot(t, '03-tasks-loaded');

    // Switcher from inside OwnTasks.
    await t.tap(find.byTooltip('Switch app'));
    await wait(t, 600);
    expect(find.text('Switch app'), findsOneWidget);
    await shot(t, '04-switcher');

    // Switch to OwnHRMS.
    await t.tap(find.text('OwnHRMS').last);
    await wait(t, 7000);
    await shot(t, '05-hrms-loaded');

    // Back button on the first page returns to the hub with both apps live.
    await t.tap(find.byTooltip('PanScience Hub').hitTestable());
    await wait(t, 800);
    expect(find.text('Your workspace').hitTestable(), findsOneWidget);
    await shot(t, '06-home-running');

    // Re-open OwnTasks: must resume instantly, no splash.
    await t.tap(find.text('OwnTasks').hitTestable());
    await wait(t, 800);
    await shot(t, '07-tasks-resumed');

    // Switcher: close OwnHRMS, then go home.
    await t.tap(find.byTooltip('Switch app').hitTestable());
    await wait(t, 600);
    await t.tap(find.byTooltip('Close OwnHRMS'));
    await wait(t, 600);
    await t.tap(find.byTooltip('Switch app').hitTestable());
    await wait(t, 600);
    await shot(t, '08-switcher-after-close');
    await t.tap(find.text('Home'));
    await wait(t, 800);

    // OwnChat: native app missing on the simulator → install / web sheet.
    await t.tap(find.text('OwnChat').hitTestable());
    await wait(t, 1500);
    await shot(t, '09-ownchat-sheet');
    if (find.text('Continue on web').evaluate().isNotEmpty) {
      await t.tap(find.text('Continue on web'));
      await wait(t, 7000);
      await shot(t, '10-ownchat-web');
      await t.tap(find.byTooltip('PanScience Hub').hitTestable());
      await wait(t, 800);
    }
    await shot(t, '11-home-final');
  });
}
