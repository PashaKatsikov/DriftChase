import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../core/local_cache.dart';
import '../core/net_probe.dart';
import '../core/push_pipeline.dart';
import '../core/ua_disguise.dart';
import '../theme.dart';
import 'no_signal_gate.dart';

// ============================================================
// CONTENT FRAME — full-screen WebView for the content flow
// ============================================================
// Hosts the destination URL with everything the partner sites need:
//   * forged device UA on both the WebView + HTTP client
//   * every orientation, immersive system UI
//   * `intent://`, `market://`, `tel:`, `mailto:` handed to the OS
//   * up to 3 automatic recoveries from redirect loops
//   * live connectivity guard → No-Signal gate on drop
//   * warm push destination loading (single-shot)
//   * native file chooser via a MethodChannel (no file_picker dep)
//   * third-party cookies + inline autoplay + DRM auto-grant
//   * safe-area CSS neutraliser + keyboard scroll fix on load
//   * landscape safe zone applied on BOTH long edges for cutouts
// ============================================================

class ContentFrame extends StatefulWidget {
  const ContentFrame({
    super.key,
    required this.url,
    required this.cache,
    required this.pushes,
    required this.probe,
  });

  final String url;
  final LocalCache cache;
  final PushPipeline pushes;
  final NetProbe probe;

  @override
  State<ContentFrame> createState() => _ContentFrameState();
}

class _ContentFrameState extends State<ContentFrame>
    with WidgetsBindingObserver {
  late final WebViewController _web;
  bool _busy = true;
  bool _noSignalShown = false;
  String? _lastMainFrame;
  int _redirectRecoveries = 0;
  StreamSubscription<List<ConnectivityResult>>? _adapterSub;

  // Per-project unique channel name. MUST match the string used by
  // MainActivity.kt.
  static const MethodChannel _chooserChannel = MethodChannel('drift/chooser');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _goImmersive();
    _wireWebView();

    widget.pushes.onOpenDestination = (String url) {
      if (mounted) _web.loadRequest(Uri.parse(url));
    };

    _adapterSub =
        widget.probe.adapterStream.listen((List<ConnectivityResult> r) {
      if (r.isNotEmpty &&
          r.every((ConnectivityResult e) => e == ConnectivityResult.none)) {
        // Direct swap — do not run a DNS probe first (can hang for
        // several seconds while offline, during which the WebView
        // renders Chrome's own "no connection" page).
        _showNoSignal();
      }
    });
  }

  void _goImmersive() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _goImmersive();
  }

  void _wireWebView() {
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(driftHttp.userAgent)
      ..setBackgroundColor(Colors.black)
      ..enableZoom(false)
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) {
          if (mounted) setState(() => _busy = true);
        },
        onPageFinished: (_) {
          if (mounted) setState(() => _busy = false);
          _redirectRecoveries = 0;
          _neutraliseSiteInsets();
          _installKeyboardScrollFix();
        },
        onWebResourceError: (WebResourceError err) {
          if (err.isForMainFrame != true) return;
          final String d = err.description.toLowerCase();
          final bool isLoop = d.contains('too_many_redirects') ||
              d.contains('too many redirects') ||
              err.errorCode == -1007 ||
              err.errorCode == -9;
          if (isLoop &&
              _lastMainFrame != null &&
              _redirectRecoveries < 3) {
            _redirectRecoveries++;
            _web.loadRequest(Uri.parse(_lastMainFrame!));
            return;
          }
          // Immediately cover the WebView's native error page.
          if (mounted) setState(() => _busy = true);
          _guardOffline(err);
        },
        onNavigationRequest: (NavigationRequest req) {
          final Uri? uri = Uri.tryParse(req.url);
          if (uri == null) return NavigationDecision.prevent;
          const Set<String> inShell = <String>{
            'http',
            'https',
            'about',
            'data',
            'blob',
          };
          if (inShell.contains(uri.scheme)) {
            if (req.isMainFrame) _lastMainFrame = req.url;
            return NavigationDecision.navigate;
          }
          _launchExternally(uri);
          return NavigationDecision.prevent;
        },
      ));

    _configureAndroid();
    _web.loadRequest(Uri.parse(widget.url));
  }

  void _configureAndroid() {
    if (!Platform.isAndroid) return;
    if (_web.platform is! AndroidWebViewController) return;
    final AndroidWebViewController a =
        _web.platform as AndroidWebViewController;

    // TZ §"Inline autoplay video"
    a.setMediaPlaybackRequiresUserGesture(false);

    // TZ §"Protected content" — grant DRM / MIDI / mic requests so
    // partner streams (Widevine, EME, WebRTC) play without a modal
    // permission dialog. Camera / mic are only reached when a user
    // consciously opts into a form field — matches browser default.
    a.setOnPlatformPermissionRequest(
      (PlatformWebViewPermissionRequest r) => r.grant(),
    );

    // TZ §"File upload" — <input type="file"> hops to MainActivity
    // over MethodChannel, comes back as content:// URIs.
    a.setOnShowFileSelector(_pickFiles);

    // TZ §"Cookies" / §"Sessions" — required for OAuth flows and
    // cashier providers that redirect back to the partner domain.
    final AndroidWebViewCookieManager jar = AndroidWebViewCookieManager(
      AndroidWebViewCookieManagerCreationParams
          .fromPlatformWebViewCookieManagerCreationParams(
        const PlatformWebViewCookieManagerCreationParams(),
      ),
    );
    jar.setAcceptThirdPartyCookies(a, true);
  }

  Future<List<String>> _pickFiles(FileSelectorParams params) async {
    try {
      final List<Object?>? picked = await _chooserChannel
          .invokeMethod<List<Object?>>('pick', <String, Object>{
        'multiple': params.mode == FileSelectorMode.openMultiple,
        'mimeTypes': params.acceptTypes
            .where((String t) => t.trim().isNotEmpty)
            .toList(),
      });
      if (picked == null) return const <String>[];
      return picked.whereType<String>().toList();
    } catch (_) {
      return const <String>[];
    }
  }

  Future<void> _launchExternally(Uri uri) async {
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _guardOffline(WebResourceError err) async {
    if (_noSignalShown) return;
    // Skip the DNS re-probe for the well-known DNS/disconnect codes
    // — the WebView error page renders while we wait otherwise.
    final String d = err.description.toLowerCase();
    final bool obviouslyOffline = d.contains('name_not_resolved') ||
        d.contains('internet_disconnected') ||
        d.contains('network_changed') ||
        err.errorCode == -105 ||
        err.errorCode == -106 ||
        err.errorCode == -21;

    if (obviouslyOffline) {
      _showNoSignal();
      return;
    }
    final bool up = await widget.probe.isReachable();
    if (up) return;
    _showNoSignal();
  }

  void _showNoSignal() {
    if (_noSignalShown || !mounted) return;
    _noSignalShown = true;
    final String returnTo = _lastMainFrame ?? widget.url;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => NoSignalGate(
          onRetryBuild: (_) => ContentFrame(
            url: returnTo,
            cache: widget.cache,
            pushes: widget.pushes,
            probe: widget.probe,
          ),
        ),
      ),
    );
  }

  // Scrolls focused inputs above the on-screen keyboard. Uses
  // behavior:'auto' + a single delayed pass to avoid a compositor
  // fight with the keyboard animation.
  void _installKeyboardScrollFix() {
    _web.runJavaScript(r'''
(function(){
  if (window.__dcKb) return; window.__dcKb = true;
  function isInput(el){
    return el && (el.tagName==='INPUT' || el.tagName==='TEXTAREA' || el.isContentEditable);
  }
  function nudge(){
    var el = document.activeElement;
    if (!isInput(el)) return;
    var vp = window.visualViewport;
    if (vp) {
      var r = el.getBoundingClientRect();
      var floor = vp.offsetTop + vp.height;
      if (r.bottom > floor - 20 || r.top < vp.offsetTop) {
        el.scrollIntoView({behavior:'auto', block:'nearest'});
      }
    } else {
      el.scrollIntoView({behavior:'auto', block:'nearest'});
    }
  }
  document.addEventListener('focusin', function(ev){
    if (isInput(ev.target)) setTimeout(nudge, 350);
  });
  if (window.visualViewport) {
    var prev = window.visualViewport.height;
    window.visualViewport.addEventListener('resize', function(){
      var h = window.visualViewport.height;
      if (h < prev) setTimeout(nudge, 120);
      prev = h;
    });
  }
})();
''');
  }

  // Neutralises the SITE'S OWN safe-area variables so no blank strips
  // remain above/below the page content on notched devices. Only the
  // vendor CSS variables + a narrow list of decorative header classes
  // are touched — never html / body / #app / #root (would erase the
  // site's designed horizontal gutters — see the rules directory).
  void _neutraliseSiteInsets() {
    _web.runJavaScript(r'''
(function(){
  if (window.__dcSa) return; window.__dcSa = true;
  var ID = '__dc_sa';
  var CSS =
    ':root{' +
    '--safe-area-inset-top:0px!important;' +
    '--safe-area-inset-right:0px!important;' +
    '--safe-area-inset-bottom:0px!important;' +
    '--safe-area-inset-left:0px!important;' +
    '--sat:0px!important;--sar:0px!important;' +
    '--sab:0px!important;--sal:0px!important;' +
    '--safe-top:0px!important;--safe-bottom:0px!important;' +
    '--safe-left:0px!important;--safe-right:0px!important;' +
    '}' +
    // ONLY known top-spacer / header classes. Never touch html/body.
    '.gameview-mobile-header,.app-header,.js-safe-top{' +
    'padding-top:0!important;' +
    'margin-top:0!important;' +
    '}';
  function kbOpen(){
    if (!window.visualViewport) return false;
    return window.visualViewport.height < window.innerHeight * 0.75;
  }
  function apply(){
    if (kbOpen()) return; // don't fight the keyboard animation
    var head = document.head || document.documentElement;
    if (!head) return;
    var m = document.querySelector('meta[name="viewport"]');
    if (m && !/viewport-fit\s*=\s*contain/i.test(m.getAttribute('content') || '')) {
      var c = (m.getAttribute('content') || '')
        .replace(/,?\s*viewport-fit\s*=\s*\w+/ig, '').trim();
      m.setAttribute('content', c + (c ? ', ' : '') + 'viewport-fit=contain');
    }
    var s = document.getElementById(ID);
    if (!s) { s = document.createElement('style'); s.id = ID; head.appendChild(s); }
    if (s.textContent !== CSS) s.textContent = CSS;
  }
  apply();
  ['pushState','replaceState'].forEach(function(fn){
    var orig = history[fn];
    history[fn] = function(){
      var r = orig.apply(this, arguments);
      setTimeout(apply, 80);
      setTimeout(apply, 400);
      return r;
    };
  });
  window.addEventListener('popstate', function(){ setTimeout(apply, 80); });
  setInterval(apply, 2500);
})();
''');
  }

  Future<void> _backNav() async {
    if (await _web.canGoBack()) {
      await _web.goBack();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _adapterSub?.cancel();
    widget.pushes.onOpenDestination = null;
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    final bool landscape = mq.orientation == Orientation.landscape;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) async {
        if (!didPop) await _backNav();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        // TZ §"Keyboard covers inputs" — MUST be false when
        // AndroidManifest declares android:windowSoftInputMode="adjustResize"
        // (otherwise the WebView receives two conflicting resize signals).
        resizeToAvoidBottomInset: false,
        body: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // SafeArea keeps a gutter next to the camera cutout on
            // BOTH orientations (top in portrait, side in landscape).
            // No bottom inset — the on-screen keyboard is handled by
            // the JS scroll fix, and a bottom inset would leave a
            // black strip under the page.
            SafeArea(
              bottom: false,
              child: WebViewWidget(controller: _web),
            ),
            if (_busy && !landscape)
              const ColoredBox(
                color: Color(0x80000000),
                child: Center(
                  child: CircularProgressIndicator(
                    valueColor:
                        AlwaysStoppedAnimation<Color>(AppColors.accentGlow),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
