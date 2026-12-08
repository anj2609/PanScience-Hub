import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:panscience_hub/main.dart';
import 'package:panscience_hub/screens/web_app_view.dart';

/// Visits every internal page of each web app and reports elements that
/// overflow the phone's width. Prints `SHOT:<name>` for host screenshots.
const _linksJs = r'''
JSON.stringify([...new Set([...document.querySelectorAll('a[href]')]
  .map(a => a.href.split('#')[0])
  .filter(h => h.startsWith(location.origin))
  .filter(h => !/logout|sign-?out|signin|login|auth|oauth|delete|remove|export|download/i.test(h)))])
''';

const _overflowJs = r'''
(function () {
  var vw = document.documentElement.clientWidth, out = [];
  document.querySelectorAll('body *').forEach(function (el) {
    var r = el.getBoundingClientRect();
    if (!r.width || !r.height) return;
    var st = getComputedStyle(el);
    if (st.position === 'fixed' || st.visibility === 'hidden') return;
    // Ignore children of horizontal scrollers (carousels, tables in wrappers).
    for (var p = el.parentElement; p; p = p.parentElement) {
      var o = getComputedStyle(p).overflowX;
      if (o === 'auto' || o === 'scroll' || o === 'hidden') return;
    }
    if (r.right > vw + 2 || r.left < -2) {
      var txt = (el.innerText || '').trim().split('\n')[0].slice(0, 40);
      out.push(el.tagName.toLowerCase() + ' [' + Math.round(r.left) + '..' + Math.round(r.right) + '] ' + txt);
    }
  });
  var small = [...document.querySelectorAll('button, a, [role=button]')].filter(function (e) {
    var r = e.getBoundingClientRect(); return r.width && r.height && (r.width < 28 || r.height < 28);
  }).length;
  return JSON.stringify({ path: location.pathname, vw: vw, scrollW: document.documentElement.scrollWidth,
    overflow: out.slice(0, 6), overflowCount: out.length, tinyTapTargets: small });
})()
''';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> wait(WidgetTester t, int ms) async {
    final end = DateTime.now().add(Duration(milliseconds: ms));
    while (DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 100));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }

  dynamic decode(Object raw) {
    var s = raw.toString();
    if (s.startsWith('"')) s = jsonDecode(s) as String;
    return jsonDecode(s);
  }

  testWidgets('web audit', (t) async {
    await t.pumpWidget(const PanScienceHubApp());
    await wait(t, 1500);
    for (final name in ['OwnTasks', 'OwnHRMS']) {
      await t.tap(find.text(name).hitTestable());
      await wait(t, 7000);
      final view = t.state<WebAppViewState>(find.byType(WebAppView).hitTestable());
      final links = (decode(await view.evaluate(_linksJs)) as List).cast<String>();
      final seen = <String>{};
      var i = 0;
      for (final url in [null, ...links]) {
        if (url != null) {
          final path = Uri.parse(url).path;
          if (!seen.add(path) || i >= 25) continue;
          await view.navigate(url);
          await wait(t, 3500);
        }
        final r = decode(await view.evaluate(_overflowJs));
        // ignore: avoid_print
        print('AUDIT $name ${jsonEncode(r)}');
        final slug = '${name.toLowerCase()}-${(i++).toString().padLeft(2, '0')}';
        // ignore: avoid_print
        print('SHOT:$slug');
        await wait(t, 1500);
      }
      await t.tap(find.byTooltip('Switch app').hitTestable());
      await wait(t, 600);
      await t.tap(find.text('Home'));
      await wait(t, 800);
    }
  }, timeout: const Timeout(Duration(minutes: 15)));
}
