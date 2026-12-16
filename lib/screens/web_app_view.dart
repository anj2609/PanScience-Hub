import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import '../config.dart';
import '../services/session_persistence.dart';
import '../theme.dart';

/// Injected on every page so the PWA behaves like a native screen rather
/// than a website: no pinch-zoom, no text-selection or link-preview
/// callouts outside form fields, no tap highlight, no scrollbars.
const _nativeFeelJs = r'''
(function () {
  if (window.__psHub) return; window.__psHub = true;
  var vp = document.querySelector('meta[name=viewport]');
  if (vp) vp.content = 'width=device-width, initial-scale=1, maximum-scale=1, viewport-fit=cover';
  var s = document.createElement('style');
  s.textContent = `
    * { -webkit-tap-highlight-color: transparent; -webkit-touch-callout: none; }
    html, body { overscroll-behavior: none; overflow-x: hidden; max-width: 100vw; }
    img, video, iframe, canvas, svg { max-width: 100%; }
    ::-webkit-scrollbar { display: none; }
  `;
  (document.head || document.documentElement).appendChild(s);
  function editable(el) {
    return el && el.closest && el.closest('input, textarea, select, [contenteditable=""], [contenteditable=true]');
  }
  document.addEventListener('selectstart', function (e) {
    if (!editable(e.target.nodeType === 1 ? e.target : e.target.parentElement)) e.preventDefault();
  }, true);
  document.addEventListener('contextmenu', function (e) {
    if (!editable(e.target)) e.preventDefault();
  }, true);
  document.addEventListener('gesturestart', function (e) { e.preventDefault(); });
})();
''';

/// Phone-layout fixes for pages built desktop-first. Any page that squeezes
/// a side list and its main content side by side on a narrow screen is
/// stacked: the side list becomes a horizontally scrolling chip strip on
/// top, and the content gets the full width. Re-applied as the SPA renders.
const _mobileAdapterJs = r'''
(function () {
  if (window.__psAdapter) return; window.__psAdapter = true;
  var css = document.createElement('style');
  css.textContent = `
    [data-ps-stack] { flex-direction: column !important; }
    [data-ps-stack] > * { width: 100% !important; max-width: 100% !important; min-width: 0 !important; }
    [data-ps-stack] > [data-ps-side] {
      flex: 0 0 auto !important; height: auto !important; border-right: 0 !important;
      border-bottom: 1px solid hsl(var(--border, 0 0% 90%)) !important;
    }
    [data-ps-stack] > :not([data-ps-side]) { flex: 1 1 auto !important; min-height: 0 !important; }
    [data-ps-strip] {
      flex: 0 0 auto !important; height: auto !important; max-height: none !important;
      display: flex !important; flex-direction: row !important; align-items: center !important;
      gap: 8px !important; overflow-x: auto !important; overflow-y: hidden !important;
      padding: 10px 14px !important; scroll-padding-inline: 14px; scroll-snap-type: x proximity; -webkit-overflow-scrolling: touch;
    }
    [data-ps-strip] > * { flex: 0 0 auto !important; width: auto !important; scroll-snap-align: start; }
    [data-ps-strip] > button, [data-ps-strip] > a {
      border: 1px solid hsl(var(--border, 0 0% 88%)) !important; border-radius: 12px !important;
      padding: 8px 12px !important; white-space: nowrap !important; gap: 8px !important;
    }
    [data-ps-strip] > div { padding: 0 4px !important; white-space: nowrap !important; }
    [data-ps-side-title] { display: none !important; }
    [data-ps-grid] { grid-template-columns: minmax(0, 1fr) !important; }
    [data-ps-nowrap] { white-space: nowrap !important; }
    [data-ps-pan] { touch-action: none !important; }
    [data-ps-scrollable] { touch-action: pan-x pan-y !important; }
    [data-ps-fit] { max-width: 100% !important; min-width: 0 !important; box-sizing: border-box !important; }
    [data-ps-fit] * { min-width: 0 !important; }
    [data-ps-fit] :is(p, span, h1, h2, h3, h4, a, div):not(:has(*)) { overflow-wrap: anywhere; }
  `;
  (document.head || document.documentElement).appendChild(css);

  function visibleKids(el) {
    return [...el.children].filter(function (k) {
      var st = getComputedStyle(k);
      return st.display !== 'none' && st.position !== 'fixed' && st.position !== 'absolute';
    });
  }

  // Inside a deliberate sideways scroller (table wrapper, carousel, chip
  // strip): it overflows horizontally but does not scroll vertically. The
  // page's own scroller (tall, scrolls vertically) does not count.
  function insideScroller(el) {
    for (var p = el.parentElement; p && p !== document.body; p = p.parentElement) {
      var st = getComputedStyle(p);
      if (!/auto|scroll/.test(st.overflowX)) continue;
      var scrollsY = p.scrollHeight > p.clientHeight + 1 && p.clientHeight > innerHeight * 0.5;
      if (!scrollsY) return true;
    }
    return false;
  }

  // Content that is meant to extend past the screen and be panned, zoomed or
  // scrolled: tables, positioned/transformed canvases (org charts, boards).
  function intentionallyWide(el) {
    if (el.closest('table, svg, canvas, [data-ps-strip]')) return true;
    for (var p = el; p && p !== document.body; p = p.parentElement) {
      var st = getComputedStyle(p);
      if (st.position === 'absolute' || st.position === 'fixed' || st.transform !== 'none') return true;
    }
    return insideScroller(el);
  }

  // Elements that run past the screen edge while their container fits:
  // usually a grid column sized to one long line, or a flex row that will
  // not shrink. Let them fit the container instead.
  function fitOverflow() {
    var vw = document.documentElement.clientWidth;
    document.querySelectorAll('body *').forEach(function (el) {
      if (el.dataset.psFit) return;
      var r = el.getBoundingClientRect();
      if (!r.width || r.right <= vw + 1) return;
      var p = el.parentElement;
      if (!p || p.getBoundingClientRect().right > vw + 1) return;
      if (intentionallyWide(el)) return;
      if (getComputedStyle(p).display.includes('grid')) p.dataset.psGrid = '1';
      el.dataset.psFit = '1';
    });
  }

  // Short table cells (dates, times, statuses) stay on one line; the table
  // already scrolls sideways, so words no longer break letter by letter.
  function tidyTables() {
    document.querySelectorAll('td, th').forEach(function (c) {
      if (c.dataset.psNowrap) return;
      var text = (c.innerText || '').trim();
      if (text && text.length <= 22 && !text.includes('\n')) c.dataset.psNowrap = '1';
    });
  }

  // Pan/zoom canvases (org charts, diagrams) built for a mouse: a container
  // whose child is moved with an inline `translate(...) scale(...)`. Touch is
  // translated into the mouse drag and ctrl+wheel zoom they already handle,
  // and the canvas is fitted to the screen once on open.
  function bridgePanZoom() {
    document.querySelectorAll('[style*="translate("][style*="scale("]').forEach(function (inner) {
      var surf = inner.parentElement;
      if (!surf || surf.dataset.psPan) return;
      var origin = inner.style.transformOrigin;
      if (origin && !/^0(px)? 0(px)?/.test(origin)) return;
      if (surf.getBoundingClientRect().height < 200 || getComputedStyle(surf).overflow === 'visible') return;
      surf.dataset.psPan = '1';

      function mouse(type, t) {
        surf.dispatchEvent(new MouseEvent(type, {
          bubbles: true, cancelable: true, button: 0, clientX: t.clientX, clientY: t.clientY,
        }));
      }
      function wheel(dir, x, y) {
        surf.dispatchEvent(new WheelEvent('wheel', {
          bubbles: true, cancelable: true, ctrlKey: true, deltaY: dir, clientX: x, clientY: y,
        }));
      }
      function dist(ts) { return Math.hypot(ts[0].clientX - ts[1].clientX, ts[0].clientY - ts[1].clientY); }
      var pinch = null, panning = false;

      surf.addEventListener('touchstart', function (e) {
        if (e.target.closest('button, a, input, select, textarea')) return;
        if (e.touches.length === 1) { panning = true; mouse('mousedown', e.touches[0]); }
        if (e.touches.length === 2) {
          if (panning) { mouse('mouseup', e.touches[0]); panning = false; }
          pinch = dist(e.touches);
        }
      }, { passive: true });
      surf.addEventListener('touchmove', function (e) {
        if (panning && e.touches.length === 1) { e.preventDefault(); mouse('mousemove', e.touches[0]); }
        else if (pinch && e.touches.length === 2) {
          e.preventDefault();
          var d = dist(e.touches);
          if (Math.abs(d - pinch) > 14) {
            var cx = (e.touches[0].clientX + e.touches[1].clientX) / 2;
            var cy = (e.touches[0].clientY + e.touches[1].clientY) / 2;
            wheel(d < pinch ? 1 : -1, cx, cy);
            pinch = d;
          }
        }
      }, { passive: false });
      surf.addEventListener('touchend', function (e) {
        if (e.touches.length) return;
        if (panning) mouse('mouseup', e.changedTouches[0]);
        panning = false; pinch = null;
      }, { passive: true });

      fitPanZoom(surf, inner, 0);
    });
  }

  function fitPanZoom(surf, inner, attempt) {
    var sr = surf.getBoundingClientRect(), ir = inner.getBoundingClientRect();
    if (ir.width < 50 || ir.height < 50) {
      if (attempt < 20) setTimeout(function () { fitPanZoom(surf, inner, attempt + 1); }, 300);
      return;
    }
    // Zoom out to fit the width, but never below ~50% so names stay
    // readable; the rest of a wide chart is reached by swiping.
    var target = sr.width - 24;
    var steps = ir.width > target ? Math.ceil(Math.log(target / ir.width) / Math.log(0.9)) : 0;
    for (var i = 0; i < Math.min(steps, 6); i++) wheel(1);
    function wheel(dir) {
      surf.dispatchEvent(new WheelEvent('wheel', { bubbles: true, cancelable: true, ctrlKey: true, deltaY: dir }));
    }
    // Then centre horizontally and align to the top with a synthetic drag.
    setTimeout(function () {
      var s2 = surf.getBoundingClientRect(), i2 = inner.getBoundingClientRect();
      var dx = (s2.left + s2.width / 2) - (i2.left + i2.width / 2);
      var dy = (s2.top + 56) - i2.top;
      var start = { clientX: s2.left + 10, clientY: s2.top + 10 };
      var end = { clientX: start.clientX + dx, clientY: start.clientY + dy };
      [['mousedown', start], ['mousemove', end], ['mouseup', end]].forEach(function (ev) {
        surf.dispatchEvent(new MouseEvent(ev[0], {
          bubbles: true, cancelable: true, button: 0, clientX: ev[1].clientX, clientY: ev[1].clientY,
        }));
      });
    }, 120);
  }

  // Drag-and-drop cards (Kanban boards) often set touch-action: none, which
  // stops a finger from scrolling the list underneath. On phones, scrolling
  // matters more; status can still be changed inside the item.
  function freeScrolling() {
    document.querySelectorAll('main *, [role=main] *').forEach(function (el) {
      if (el.dataset.psScrollable || el.closest('[data-ps-pan]')) return;
      if (getComputedStyle(el).touchAction !== 'none') return;
      if (el.getBoundingClientRect().height < 30) return;
      el.dataset.psScrollable = '1';
    });
  }

  function adapt() {
    if (innerWidth >= 768) return;
    freeScrolling();
    stackSidePanels();
    fitOverflow();
    tidyTables();
    bridgePanZoom();
  }

  function stackSidePanels() {
    document.querySelectorAll('div, section, main').forEach(function (row) {
      if (row.dataset.psStack) return;
      var st = getComputedStyle(row);
      if (!st.display.includes('flex') || st.flexDirection !== 'row') return;
      var kids = visibleKids(row);
      if (kids.length !== 2) return;
      var r = row.getBoundingClientRect();
      if (r.width < innerWidth * 0.9 || r.height < innerHeight * 0.4) return;
      var wa = kids[0].getBoundingClientRect().width, wb = kids[1].getBoundingClientRect().width;
      if (Math.min(wa, wb) < 40 || Math.max(wa, wb) > innerWidth * 0.75) return;
      // The side list keeps a fixed width; the main content grows to fill.
      var ga = parseFloat(getComputedStyle(kids[0]).flexGrow) || 0;
      var gb = parseFloat(getComputedStyle(kids[1]).flexGrow) || 0;
      var side = ga !== gb ? (ga < gb ? kids[0] : kids[1]) : (wa <= wb ? kids[0] : kids[1]);
      row.dataset.psStack = '1';
      side.dataset.psSide = '1';
      // The side panel's scrolling list becomes the chip strip.
      var list = [...side.querySelectorAll('*')].find(function (e) {
        return /auto|scroll/.test(getComputedStyle(e).overflowY) && e.children.length > 2;
      });
      if (list) {
        list.dataset.psStrip = '1';
        // A short heading above the list (e.g. "HISTORY") is redundant now.
        visibleKids(side).forEach(function (k) {
          if (k !== list && !k.contains(list) && k.getBoundingClientRect().height < 56) k.dataset.psSideTitle = '1';
        });
      }
    });
  }

  var t;
  new MutationObserver(function () { clearTimeout(t); t = setTimeout(adapt, 150); })
    .observe(document.documentElement, { childList: true, subtree: true });
  addEventListener('resize', adapt);
  adapt();
})();
''';

/// Tells the hub (through the `PsHub` channel) when the page is showing an
/// access error such as "Forbidden" while the user is still signed in, so
/// back can skip that page instead of landing on it.
const _forbiddenWatchJs = r'''
(function () {
  if (window.__psForbiddenWatch) return; window.__psForbiddenWatch = true;
  var last = '';
  function check() {
    var hit = [...document.querySelectorAll('body *')].some(function (el) {
      if (el.children.length) return false;
      if (!/^\s*(forbidden|access denied|403( forbidden)?)\s*$/i.test(el.textContent || '')) return false;
      var r = el.getBoundingClientRect();
      return r.width > 0 && r.height > 0;
    });
    if (!hit) { last = ''; return; }
    if (last === location.href || !window.PsHub) return;
    last = location.href;
    PsHub.postMessage('forbidden ' + location.href);
  }
  var t;
  new MutationObserver(function () { clearTimeout(t); t = setTimeout(check, 200); })
    .observe(document.documentElement, { childList: true, subtree: true, characterData: true });
  check();
})();
''';

/// Closes the top-most open overlay (dialog, drawer, task panel) if any.
/// Returns "closed" when something was closed, so back stays in the page.
const _overlayStillOpenJs = r'''
(function () {
  var el = window.__psOverlay;
  return !!(el && document.contains(el) && el.getBoundingClientRect().width > 0 &&
    getComputedStyle(el).visibility !== 'hidden' && getComputedStyle(el).display !== 'none');
})()
''';

const _closeOverlayJs = r'''
(function () {
  var vw = innerWidth, vh = innerHeight;
  function shown(el) {
    var r = el.getBoundingClientRect(), st = getComputedStyle(el);
    return r.width > 0 && r.height > 0 && st.visibility !== 'hidden' && st.display !== 'none' && st.opacity !== '0';
  }
  var candidates = [...document.querySelectorAll(
    '[role=dialog], [aria-modal=true], [role=alertdialog], [data-state=open][data-radix-popper-content-wrapper], [data-vaul-drawer]')]
    .filter(shown);
  // Also large fixed panels without dialog semantics (slide-over task views).
  document.querySelectorAll('body *').forEach(function (el) {
    var st = getComputedStyle(el);
    if (st.position !== 'fixed' || !shown(el) || candidates.includes(el)) return;
    var r = el.getBoundingClientRect();
    if (r.width >= vw * 0.8 && r.height >= vh * 0.6 && parseInt(st.zIndex || '0', 10) > 0 &&
        !el.querySelector('nav, main, header, aside') && !el.closest('aside')) candidates.push(el);
  });
  if (!candidates.length) return 'none';
  var top = candidates.sort(function (a, b) {
    return (parseInt(getComputedStyle(b).zIndex, 10) || 0) - (parseInt(getComputedStyle(a).zIndex, 10) || 0);
  })[0];
  window.__psOverlay = top;
  var close = [...top.querySelectorAll('button, [role=button]')].find(function (b) {
    var label = ((b.getAttribute('aria-label') || '') + ' ' + (b.getAttribute('title') || '') + ' ' + (b.innerText || '')).toLowerCase();
    return shown(b) && (/\b(close|dismiss|cancel|back)\b/.test(label) || (!b.innerText.trim() && b.querySelector('svg.lucide-x, svg[class*="x-"], svg[data-icon=x]')));
  });
  if (close) { close.click(); return 'closed'; }
  ['keydown', 'keyup'].forEach(function (t) {
    document.dispatchEvent(new KeyboardEvent(t, { key: 'Escape', code: 'Escape', keyCode: 27, bubbles: true }));
    top.dispatchEvent(new KeyboardEvent(t, { key: 'Escape', code: 'Escape', keyCode: 27, bubbles: true }));
  });
  return shown(top) && document.contains(top) ? 'tried' : 'closed';
})()
''';

/// Returns `colour|title`: the colour painted at the top of the page,
/// so the native bar can blend into it, and the page title.
/// True when the server answered with its bare "not found" page instead of
/// the web app. Single-page apps only serve their start page, so reloading an
/// inner page directly (e.g. `/people/org-chart`) ends up here.
const _serverErrorPageJs = r'''
(function () {
  var t = ((document.body && document.body.innerText) || '').trim();
  return t.length < 300 && /^(Cannot (GET|POST)\b|404\b|Not Found\b)/i.test(t);
})()
''';

const _pageInfoJs = r'''
(function () {
  var colour = '';
  var el = document.elementFromPoint(window.innerWidth / 2, 2);
  while (el) {
    var c = getComputedStyle(el).backgroundColor;
    if (c && c !== 'transparent' && !/rgba\(.*,\s*0\)$/.test(c)) { colour = c; break; }
    el = el.parentElement;
  }
  return colour + '|' + (document.title || '');
})();
''';

/// Sign-in providers that must open inside the WebView so the session
/// cookie ends up in the app rather than in Safari / Chrome.
const _authHosts = [
  'accounts.google.com',
  'login.microsoftonline.com',
  'login.live.com',
  'login.microsoft.com',
];

/// One PWA hosted inside the hub. The shell keeps every opened view alive so
/// switching between apps is instant and keeps each app's state.
class WebAppView extends StatefulWidget {
  final OwnApp app;
  final VoidCallback onHome;
  final VoidCallback onSwitch;
  const WebAppView({
    super.key,
    required this.app,
    required this.onHome,
    required this.onSwitch,
  });

  @override
  State<WebAppView> createState() => WebAppViewState();
}

class WebAppViewState extends State<WebAppView> {
  late final WebViewController _controller;
  late final String _rootDomain;
  bool _firstLoadDone = false;
  bool _loading = true;
  bool _error = false;
  bool _canGoBack = false;

  /// Where the app settles after its first load (after any redirects such as
  /// `/` → `/login`). Back from here leaves the app instead of bouncing
  /// through the redirect forever.
  String? _landingUrl;
  String? _currentUrl;

  /// Pages visited in this app, oldest first, used to see where back leads.
  final _history = <String>[];

  /// Pages that showed "Forbidden" (or similar) while signed in.
  final _forbidden = <String>{};

  /// When back was last pressed, to catch a Forbidden page reached by back
  /// that [_history] did not predict.
  DateTime? _backAt;

  /// Inner page to reopen with the web app's own router once its start page
  /// has loaded (see [_recover]).
  String? _restorePath;
  DateTime? _lastRecovery;
  String _title = '';
  Color _chrome = Colors.white;

  @override
  void initState() {
    super.initState();
    final home = Uri.parse(widget.app.webUrl!);
    _rootDomain = home.host.split('.').skip(1).join('.');
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) => setState(() => _loading = true),
        onPageFinished: (_) => _refreshPage(),
        onUrlChange: (change) {
          _track(change.url);
          _refreshPage();
        },
        onWebResourceError: (e) {
          // iOS frees the memory of pages that sat in the background for a
          // while. Load the page again instead of leaving it blank.
          if (e.errorType == WebResourceErrorType.webContentProcessTerminated) {
            _controller.loadRequest(Uri.parse(_currentUrl ?? widget.app.webUrl!));
            return;
          }
          if ((e.isForMainFrame ?? true) && !_firstLoadDone) {
            setState(() => _error = true);
          }
        },
        onNavigationRequest: (req) {
          final uri = Uri.parse(req.url);
          final web = uri.scheme == 'http' || uri.scheme == 'https';
          final internal = web &&
              (uri.host.endsWith(_rootDomain) ||
                  _authHosts.any((h) => uri.host.endsWith(h)));
          if (internal || uri.scheme == 'about' || uri.scheme == 'blob') {
            return NavigationDecision.navigate;
          }
          launchUrl(uri, mode: LaunchMode.externalApplication);
          return NavigationDecision.prevent;
        },
      ))
      ..addJavaScriptChannel('PsHub', onMessageReceived: _onPageMessage)
      ..setOverScrollMode(WebViewOverScrollMode.never)
      ..setVerticalScrollBarEnabled(false)
      ..setHorizontalScrollBarEnabled(false);
    final platform = _controller.platform;
    if (platform is WebKitWebViewController) {
      platform.setAllowsBackForwardNavigationGestures(true);
      platform.setAllowsLinkPreview(false);
      platform.setInspectable(true);
    } else if (platform is AndroidWebViewController) {
      platform.setMediaPlaybackRequiresUserGesture(false);
    }
    _controller.getUserAgent().then((ua) async {
      await _controller.setUserAgent('${ua ?? ''} PanScienceHub/1.0');
      await _controller.loadRequest(home);
    });
  }

  Future<void> _refreshPage() async {
    SessionPersistence.persist();
    try {
      await _controller.runJavaScript(_nativeFeelJs);
      await _controller.runJavaScript(_mobileAdapterJs);
      await _controller.runJavaScript(_forbiddenWatchJs);
    } catch (_) {}
    final url = await _controller.currentUrl();
    if (await _isServerErrorPage() && _recover(url)) return;
    if (_restorePath != null && url != null && !_isAuthUrl(url)) {
      final path = _restorePath!;
      _restorePath = null;
      try {
        await _controller.runJavaScript(
            "(function(p){if(location.pathname+location.search+location.hash===p)return;"
            "history.pushState(null,'',p);dispatchEvent(new PopStateEvent('popstate',{state:null}));})"
            '(${jsonEncode(path)})');
      } catch (_) {}
    }
    final canGoBack = await _controller.canGoBack();
    final info = await _readPageInfo();
    if (!mounted) return;
    setState(() {
      _firstLoadDone = true;
      _loading = false;
      _currentUrl = url;
      if (_landingUrl == null || _isAuthUrl(_landingUrl!)) _landingUrl = url;
      _canGoBack = canGoBack && !_atLanding && !_backLeadsToForbidden;
      if (info.$1 != null) _chrome = info.$1!;
      _title = info.$2;
    });
  }

  Future<bool> _isServerErrorPage() async {
    try {
      final r = (await _controller.runJavaScriptReturningResult(_serverErrorPageJs)).toString();
      return r == 'true' || r == '1';
    } catch (_) {
      return false;
    }
  }

  /// The server can't open [url] directly: load the app's start page and let
  /// the web app's router show [url] from there. Returns false (show the error
  /// as is) for the start page itself or when it just failed moments ago.
  bool _recover(String? url) {
    final home = Uri.parse(widget.app.webUrl!);
    final broken = Uri.tryParse(url ?? '');
    final now = DateTime.now();
    if (broken == null || broken.host != home.host || broken.path == home.path) return false;
    if (_lastRecovery != null && now.difference(_lastRecovery!) < const Duration(seconds: 10)) {
      return false;
    }
    _lastRecovery = now;
    _restorePath = broken.path +
        (broken.hasQuery ? '?${broken.query}' : '') +
        (broken.hasFragment ? '#${broken.fragment}' : '');
    _controller.loadRequest(home);
    return true;
  }

  Future<(Color?, String)> _readPageInfo() async {
    try {
      var raw = (await _controller.runJavaScriptReturningResult(_pageInfoJs))
          .toString();
      if (raw.startsWith('"')) raw = raw.substring(1, raw.length - 1);
      final sep = raw.indexOf('|');
      return (_parseColour(raw.substring(0, sep)), _cleanTitle(raw.substring(sep + 1)));
    } catch (_) {
      return (null, '');
    }
  }

  Color? _parseColour(String raw) {
    final m = RegExp(r'rgba?\((\d+),\s*(\d+),\s*(\d+)').firstMatch(raw);
    if (m == null) return null;
    return Color.fromARGB(255, int.parse(m.group(1)!), int.parse(m.group(2)!),
        int.parse(m.group(3)!));
  }

  /// "Dashboard | OwnHRMS - Human Resource…" → "Dashboard". Falls back to the
  /// app name when the page title is just the product name.
  String _cleanTitle(String raw) {
    final part = raw.split(RegExp(r'\s[|\-–·]\s')).first.trim();
    if (part.isEmpty || part.toLowerCase().contains(widget.app.name.toLowerCase())) {
      return widget.app.name;
    }
    return part;
  }

  static bool _isAuthUrl(String url) =>
      RegExp(r'/(login|signin|sign-in|auth)\b').hasMatch(url);

  static String _norm(String? u) => (u ?? '').replaceAll(RegExp(r'[/#?]+$'), '');

  bool get _atLanding {
    final here = _norm(_currentUrl);
    return here == _norm(_landingUrl) || here == _norm(widget.app.webUrl);
  }

  /// Records a URL change: a return to the previous page counts as going
  /// back, anything else as a new page.
  void _track(String? url) {
    if (url == null) return;
    final u = _norm(url);
    if (_history.isNotEmpty && _history.last == u) return;
    if (_history.length >= 2 && _history[_history.length - 2] == u) {
      _history.removeLast();
      return;
    }
    _history.add(u);
    _backAt = null;
  }

  bool get _backLeadsToForbidden =>
      _history.length >= 2 && _forbidden.contains(_history[_history.length - 2]);

  void _onPageMessage(JavaScriptMessage message) {
    const prefix = 'forbidden ';
    if (!message.message.startsWith(prefix)) return;
    _forbidden.add(_norm(message.message.substring(prefix.length)));
    if (mounted) setState(() => _canGoBack = _canGoBack && !_backLeadsToForbidden);
    // Back landed on a Forbidden page after all: return to the page the user
    // was on and leave the app, as if back had been pressed there.
    final backAt = _backAt;
    if (backAt != null && DateTime.now().difference(backAt) < const Duration(seconds: 3)) {
      _backAt = null;
      _controller.goForward();
      if (mounted) widget.onHome();
    }
  }

  /// Goes back like a native screen: close an open panel/dialog first, then
  /// go back in the app's history, then return to the hub.
  Future<void> back() async {
    try {
      final r = (await _controller.runJavaScriptReturningResult(_closeOverlayJs))
          .toString()
          .replaceAll('"', '');
      if (r == 'closed' || r == 'tried') {
        // Give the page a moment to animate the overlay away; if it is
        // still there (no close control found), fall back to normal back.
        await Future<void>.delayed(const Duration(milliseconds: 350));
        final open = (await _controller.runJavaScriptReturningResult(_overlayStillOpenJs))
            .toString();
        if (open != 'true' && open != '1') {
          HapticFeedback.selectionClick();
          return;
        }
      }
    } catch (_) {}
    _currentUrl = await _controller.currentUrl();
    // Never step back onto a page that showed "Forbidden": the user is
    // still signed in, so leave the app instead.
    if (!_atLanding && !_backLeadsToForbidden && await _controller.canGoBack()) {
      _backAt = DateTime.now();
      await _controller.goBack();
    } else {
      widget.onHome();
    }
  }

  void reload() {
    if (_error || !_firstLoadDone) {
      _retry();
    } else {
      _controller.reload();
    }
  }

  @visibleForTesting
  Future<Object> evaluate(String js) => _controller.runJavaScriptReturningResult(js);

  @visibleForTesting
  Future<void> navigate(String url) => _controller.loadRequest(Uri.parse(url));

  void _retry() {
    setState(() => _error = false);
    _controller.loadRequest(Uri.parse(widget.app.webUrl!));
  }

  @override
  Widget build(BuildContext context) {
    final dark = _chrome.computeLuminance() < 0.5;
    final fg = dark ? Colors.white : const Color(0xFF111111);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
          .copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: _chrome),
      child: Scaffold(
        backgroundColor: _chrome,
        appBar: AppBar(
          backgroundColor: _chrome,
          foregroundColor: fg,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          systemOverlayStyle:
              (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
                  .copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: _chrome),
          leading: IconButton(
            tooltip: _canGoBack ? 'Back' : 'PanScience Hub',
            icon: const Icon(CupertinoIcons.back, size: 26),
            onPressed: back,
          ),
          centerTitle: true,
          title: GestureDetector(
            onTap: widget.onSwitch,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Row(
                key: ValueKey(_title),
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      _title.isEmpty ? widget.app.name : _title,
                      style: TextStyle(color: fg, fontSize: 17, fontWeight: FontWeight.w600),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(Icons.expand_more_rounded, size: 20, color: fg.withValues(alpha: 0.5)),
                ],
              ),
            ),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: IconButton(
                tooltip: 'Switch app',
                onPressed: widget.onSwitch,
                icon: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.asset(widget.app.icon, width: 30, height: 30),
                ),
              ),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: _loading && _firstLoadDone
                ? LinearProgressIndicator(
                    minHeight: 1,
                    backgroundColor: Colors.transparent,
                    color: fg.withValues(alpha: 0.5),
                  )
                : Container(height: 1, color: fg.withValues(alpha: 0.08)),
          ),
        ),
        body: SafeArea(
          top: false,
          child: Stack(children: [
          WebViewWidget(controller: _controller),
          AnimatedOpacity(
            opacity: _firstLoadDone && !_error ? 0 : 1,
            duration: const Duration(milliseconds: 300),
            child: IgnorePointer(
              ignoring: _firstLoadDone && !_error,
              child: _Splash(app: widget.app, error: _error, onRetry: _retry),
            ),
          ),
          ]),
        ),
      ),
    );
  }
}

class _Splash extends StatelessWidget {
  final OwnApp app;
  final bool error;
  final VoidCallback onRetry;
  const _Splash({required this.app, required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: HubColors.background,
      alignment: Alignment.center,
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.85, end: 1),
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeOutBack,
          builder: (_, v, child) => Transform.scale(scale: v, child: child),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Image.asset(app.icon, width: 96, height: 96),
          ),
        ),
        const SizedBox(height: 20),
        Text(app.name,
            style: const TextStyle(
                fontSize: 20, fontWeight: FontWeight.w600, color: Colors.white)),
        const SizedBox(height: 28),
        if (error) ...[
          const Text("Couldn't connect. Check your internet.",
              style: TextStyle(color: Colors.white60)),
          const SizedBox(height: 16),
          FilledButton(onPressed: onRetry, child: const Text('Try again')),
        ] else
          const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white54),
          ),
        ]),
      ),
    );
  }
}
