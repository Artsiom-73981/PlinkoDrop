import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../engine/lingo.dart';
import '../kit/ui_kit.dart';
import '../minted/ph.dart';

class WebPageScreen extends StatefulWidget {
  const WebPageScreen({
    super.key,
    required this.titleId,
    required this.htmlId,
    required this.bodyId,
  });

  final int titleId;
  final int htmlId;
  final int bodyId;

  @override
  State<WebPageScreen> createState() => _WebPageScreenState();
}

class _WebPageScreenState extends State<WebPageScreen> {
  WebViewController? _controller;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _initWebView();
  }

  void _initWebView() {
    final String htmlContent = Lingo.line(widget.htmlId);
    final String baseUrl = Lingo.line(
      widget.titleId == Ph.settingsPrivacy ? Ph.metaPrivacy : Ph.metaSupport,
    );
    try {
      final WebViewController ctrl = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.white)
        ..setNavigationDelegate(
          NavigationDelegate(
            onPageStarted: (_) {
              if (mounted) setState(() => _loading = true);
            },
            onPageFinished: (_) {
              if (mounted) setState(() => _loading = false);
            },
          ),
        );
      _controller = ctrl;
      ctrl.loadHtmlString(htmlContent, baseUrl: baseUrl);
    } catch (_) {
      _loading = false;
    }
  }

  void _reload() {
    final WebViewController? ctrl = _controller;
    if (ctrl != null) {
      final String baseUrl = Lingo.line(
        widget.titleId == Ph.settingsPrivacy ? Ph.metaPrivacy : Ph.metaSupport,
      );
      setState(() => _loading = true);
      ctrl.loadHtmlString(Lingo.line(widget.htmlId), baseUrl: baseUrl);
    }
  }

  @override
  Widget build(BuildContext context) {
    final EdgeInsets inset = MediaQuery.viewPaddingOf(context);
    final String title = Lingo.line(widget.titleId);
    final String url = Lingo.line(
      widget.titleId == Ph.settingsPrivacy ? Ph.metaPrivacy : Ph.metaSupport,
    );
    final String bodyText = Lingo.line(widget.bodyId);

    return Scaffold(
      backgroundColor: Colors.white,
      body: Padding(
        padding: EdgeInsets.only(top: inset.top, bottom: inset.bottom),
        child: Column(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: <Color>[Color(0xFF280645), Color(0xFF140224)],
                ),
                border: Border(
                  bottom: BorderSide(color: AppPalette.neonPink, width: 2),
                ),
              ),
              child: Row(
                children: <Widget>[
                  NeonIconSquareButton(
                    icon: Icons.arrow_back_rounded,
                    size: 38,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          StrokedText(
                            title,
                            size: 17,
                            color: Colors.white,
                            strokeWidth: 3,
                          ),
                          Text(
                            url,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppPalette.textSoft,
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  NeonIconSquareButton(
                    icon: Icons.refresh_rounded,
                    size: 38,
                    onTap: _reload,
                  ),
                ],
              ),
            ),
            Expanded(
              child: ColoredBox(
                color: Colors.white,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    // Readable black text on white background layer
                    SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            title,
                            style: const TextStyle(
                              color: Colors.black,
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            height: 2,
                            color: Colors.black87,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            bodyText,
                            style: const TextStyle(
                              color: Colors.black,
                              fontSize: 15,
                              height: 1.58,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_controller != null)
                      WebViewWidget(controller: _controller!),
                    if (_loading && _controller != null)
                      const Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: LinearProgressIndicator(
                          minHeight: 3,
                          color: Colors.black87,
                          backgroundColor: Colors.black12,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> openPrivacyWebView(BuildContext context) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => const WebPageScreen(
        titleId: Ph.settingsPrivacy,
        htmlId: Ph.htmlPrivacy,
        bodyId: Ph.docPrivacyBody,
      ),
    ),
  );
}

Future<void> openSupportWebView(BuildContext context) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => const WebPageScreen(
        titleId: Ph.settingsSupport,
        htmlId: Ph.htmlSupport,
        bodyId: Ph.docSupportBody,
      ),
    ),
  );
}
