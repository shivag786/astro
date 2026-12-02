import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

/// In-app YouTube player (live darshan, satsang, admin short videos).
///
/// Loads YouTube's own embed page straight into a WebView and sends an app
/// Referer header. YouTube now refuses embeds that arrive without one and shows
/// "Video unavailable" (error 152/153) — which is what the old
/// youtube_player_iframe player ran into on Android.
class YoutubeView extends StatefulWidget {
  final String videoId;

  /// 16:9 for normal videos, 9:16 for Shorts.
  final double aspectRatio;

  const YoutubeView({super.key, required this.videoId, this.aspectRatio = 16 / 9});

  /// Identifies the app to YouTube (their guidance: https://<app id>).
  static const referer = 'https://com.dharmsetu.dharmsetu_user';

  @override
  State<YoutubeView> createState() => _YoutubeViewState();
}

class _YoutubeViewState extends State<YoutubeView> {
  late final WebViewController _web;
  bool _loading = true;

  Uri get _embed => Uri.https('www.youtube.com', '/embed/${widget.videoId}', {
        'autoplay': '1',
        'playsinline': '1',
        'rel': '0',
        'fs': '0',
        'controls': '1',
        'origin': YoutubeView.referer,
        'widget_referrer': YoutubeView.referer,
      });

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..setNavigationDelegate(NavigationDelegate(
        onPageFinished: (_) {
          if (mounted) setState(() => _loading = false);
        },
        onNavigationRequest: (req) {
          final uri = Uri.tryParse(req.url);
          // Stay on the embed player; anything else (YouTube logo, channel,
          // "watch on YouTube") opens in the YouTube app instead.
          if (uri == null || uri.path.startsWith('/embed/') || !req.isMainFrame) return NavigationDecision.navigate;
          launchUrl(uri, mode: LaunchMode.externalApplication);
          return NavigationDecision.prevent;
        },
      ));
    final platform = _web.platform;
    if (platform is AndroidWebViewController) platform.setMediaPlaybackRequiresUserGesture(false);
    _web.loadRequest(_embed, headers: const {'Referer': YoutubeView.referer});
  }

  @override
  void dispose() {
    // Stop audio immediately when leaving the screen.
    _web.loadRequest(Uri.parse('about:blank'));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: widget.aspectRatio,
      child: ColoredBox(
        color: Colors.black,
        child: Stack(fit: StackFit.expand, children: [
          WebViewWidget(controller: _web),
          if (_loading) const Center(child: CircularProgressIndicator(color: Colors.white)),
        ]),
      ),
    );
  }
}
