import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'astro_ui.dart';
import 'i18n.dart';
import 'theme.dart';

/// Motion + loading kit shared by both apps: page transitions, entrance and press animations,
/// shimmer skeletons, friendly error views, the typing search bar and the exit confirmation.

// ---------------------------------------------------------------------------------------------
// Page transitions
// ---------------------------------------------------------------------------------------------

/// The new page fades in while gliding in from the right; the page underneath eases back a little.
/// Set once in the theme, so every MaterialPageRoute in both apps uses it.
class PremiumPageTransitionsBuilder extends PageTransitionsBuilder {
  const PremiumPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    final enter = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    final under = CurvedAnimation(parent: secondaryAnimation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    return SlideTransition(
      position: Tween(begin: const Offset(.12, 0), end: Offset.zero).animate(enter),
      child: FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: const Interval(0, .75, curve: Curves.easeOut)),
        child: ScaleTransition(
          scale: Tween(begin: 1.0, end: .95).animate(under),
          child: child,
        ),
      ),
    );
  }
}

const premiumPageTransitions = PageTransitionsTheme(builders: {
  TargetPlatform.android: PremiumPageTransitionsBuilder(),
  TargetPlatform.fuchsia: PremiumPageTransitionsBuilder(),
  TargetPlatform.windows: PremiumPageTransitionsBuilder(),
  TargetPlatform.linux: PremiumPageTransitionsBuilder(),
  TargetPlatform.iOS: CupertinoPageTransitionsBuilder(), // keeps the iOS swipe-back gesture
  TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
});

/// AnimatedSwitcher transition for whole-screen swaps (splash → login → home): fade with a gentle zoom.
Widget screenSwitch(Widget child, Animation<double> animation) => FadeTransition(
      opacity: animation,
      child: ScaleTransition(scale: Tween(begin: .97, end: 1.0).animate(animation), child: child),
    );

// ---------------------------------------------------------------------------------------------
// Micro-animations
// ---------------------------------------------------------------------------------------------

/// Fades + slides its child up when it first appears. Give list items their [index] for a stagger.
class FadeSlideIn extends StatefulWidget {
  final Widget child;
  final int index;
  final double offset;
  final Duration duration;

  const FadeSlideIn({super.key, required this.child, this.index = 0, this.offset = 18, this.duration = const Duration(milliseconds: 420)});

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration);
  late final Animation<double> _t = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
  Timer? _delay;

  @override
  void initState() {
    super.initState();
    final wait = Duration(milliseconds: 45 * math.min(widget.index, 8));
    if (wait == Duration.zero) {
      _c.forward();
    } else {
      _delay = Timer(wait, () => mounted ? _c.forward() : null);
    }
  }

  @override
  void dispose() {
    _delay?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (_, child) => Opacity(
        opacity: _t.value,
        child: Transform.translate(offset: Offset(0, widget.offset * (1 - _t.value)), child: child),
      ),
    );
  }
}

/// Shrinks its child slightly while a finger is on it (cards, tiles, buttons). Does not take the tap,
/// so the child's own InkWell / GestureDetector keeps working.
class Pressable extends StatefulWidget {
  final Widget child;
  final double scale;
  final bool enabled;

  const Pressable({super.key, required this.child, this.scale = .96, this.enabled = true});

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: Duration(milliseconds: _down ? 90 : 220),
        curve: _down ? Curves.easeOut : Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

/// Little animated sound bars (now playing). Still when [active] is false.
class EqualizerBars extends StatefulWidget {
  final bool active;
  final Color color;
  final double size;

  const EqualizerBars({super.key, this.active = true, this.color = Colors.white, this.size = 18});

  @override
  State<EqualizerBars> createState() => _EqualizerBarsState();
}

class _EqualizerBarsState extends State<EqualizerBars> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.repeat();
  }

  @override
  void didUpdateWidget(EqualizerBars old) {
    super.didUpdateWidget(old);
    if (widget.active && !_c.isAnimating) _c.repeat();
    if (!widget.active && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return RepaintBoundary(
        child: SizedBox(
      width: s,
      height: s,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < 4; i++)
              Container(
                width: s / 6,
                height: s * (widget.active ? .3 + .7 * (.5 + .5 * math.sin(_c.value * 2 * math.pi * (i.isEven ? 1 : 2) + i * 1.3)).abs() : .3 + .12 * i),
                decoration: BoxDecoration(color: widget.color, borderRadius: BorderRadius.circular(s)),
              ),
          ],
        ),
      ),
    ));
  }
}

// ---------------------------------------------------------------------------------------------
// Skeletons (loading placeholders)
// ---------------------------------------------------------------------------------------------

/// Moves a soft light band across its child (use around [SkeletonBox]es).
class Shimmer extends StatefulWidget {
  final Widget child;

  const Shimmer({super.key, required this.child});

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (_, child) => ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) => LinearGradient(
            colors: const [Color(0xFFEDE6DD), Color(0xFFFAF6F1), Color(0xFFEDE6DD)],
            stops: const [.35, .5, .65],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            transform: _Slide(_c.value),
          ).createShader(bounds),
          child: child,
        ),
      ),
    );
  }
}

class _Slide extends GradientTransform {
  final double t;

  const _Slide(this.t);

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) => Matrix4.translationValues(bounds.width * (t * 2 - 1), 0, 0);
}

class SkeletonBox extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;
  final bool circle;

  const SkeletonBox({super.key, this.width, this.height = 12, this.radius = 8, this.circle = false});

  @override
  Widget build(BuildContext context) => Container(
        width: circle ? height : width,
        height: height,
        decoration: BoxDecoration(
          color: const Color(0xFFEDE6DD),
          shape: circle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: circle ? null : BorderRadius.circular(radius),
        ),
      );
}

/// Placeholder cards shown while a list loads. Fills the available height (or shows [count] cards
/// inside scrolling content) without ever overflowing.
class SkeletonList extends StatelessWidget {
  final int count;
  final double itemHeight;
  final EdgeInsets padding;
  final bool avatar;

  const SkeletonList({super.key, this.count = 5, this.itemHeight = 86, this.padding = const EdgeInsets.fromLTRB(16, 14, 16, 8), this.avatar = true});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (_, c) {
      const gap = 12.0;
      var n = count;
      if (c.hasBoundedHeight) n = math.max(1, ((c.maxHeight - padding.vertical + gap) / (itemHeight + gap)).floor()).clamp(1, 12);
      return Semantics(
        label: tr('Loading…'),
        child: Padding(
          padding: padding,
          child: Shimmer(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < n; i++) ...[
                if (i > 0) const SizedBox(height: gap),
                _SkeletonCard(height: itemHeight, avatar: avatar, wide: i.isEven),
              ],
            ]),
          ),
        ),
      );
    });
  }
}

class _SkeletonCard extends StatelessWidget {
  final double height;
  final bool avatar;
  final bool wide;

  const _SkeletonCard({required this.height, required this.avatar, required this.wide});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.line)),
      child: Row(children: [
        if (avatar) ...[SkeletonBox(height: math.min(52, height - 28), circle: true), const SizedBox(width: 14)],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
            FractionallySizedBox(widthFactor: wide ? .7 : .55, child: const SkeletonBox(height: 13)),
            const SizedBox(height: 9),
            FractionallySizedBox(widthFactor: wide ? .9 : .8, child: const SkeletonBox(height: 10)),
            if (height >= 80) ...[const SizedBox(height: 7), FractionallySizedBox(widthFactor: wide ? .4 : .5, child: const SkeletonBox(height: 10))],
          ]),
        ),
      ]),
    );
  }
}

/// While data has not arrived: the skeleton, or the error with a retry button once loading failed.
class LoadingOrError extends StatelessWidget {
  final String? error;
  final VoidCallback onRetry;
  final Widget loading;

  const LoadingOrError({super.key, required this.error, required this.onRetry, this.loading = const SkeletonList()});

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: error == null ? loading : ErrorView(key: ValueKey(error), message: error, onRetry: onRetry),
      );
}

// ---------------------------------------------------------------------------------------------
// Errors
// ---------------------------------------------------------------------------------------------

/// True when the message is the "no connection / server not responding" error from [Api].
bool isNetworkError(String? message) => message != null && (message == Api.offlineMessage || message == Api.timeoutMessage);

/// Friendly full-area error with an icon that matches the problem and a retry button.
class ErrorView extends StatelessWidget {
  final String? message;
  final VoidCallback? onRetry;
  final Widget? action; // replaces the retry button

  const ErrorView({super.key, this.message, this.onRetry, this.action});

  @override
  Widget build(BuildContext context) {
    final offline = isNetworkError(message);
    return StatusView(
      icon: offline ? Icons.wifi_off_rounded : Icons.cloud_off_rounded,
      color: offline ? AppColors.info : AppColors.danger,
      title: offline ? 'You are offline' : 'Something went wrong',
      subtitle: message ?? 'Please try again in a moment.',
      detail: offline ? Api.lastNetworkError : null,
      action: action != null || onRetry == null
          ? action
          : SizedBox(width: 170, child: OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh_rounded, size: 19), label: Text(tr('Try again')))),
    );
  }
}

/// Icon in a soft halo + title + subtitle + action, animated in. Used by [EmptyView] and [ErrorView].
class StatusView extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final String? detail; // small technical line under the subtitle
  final Widget? action;

  const StatusView({super.key, required this.icon, required this.color, required this.title, this.subtitle, this.detail, this.action});

  @override
  Widget build(BuildContext context) {
    // Scrolls instead of overflowing when the space is short (small phones, keyboard open, split panels).
    return LayoutBuilder(builder: (_, box) {
      final content = _content();
      return box.hasBoundedHeight ? Center(child: SingleChildScrollView(child: content)) : Center(child: content);
    });
  }

  Widget _content() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
      child: FadeSlideIn(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: .6, end: 1),
            duration: const Duration(milliseconds: 650),
            curve: Curves.elasticOut,
            builder: (_, s, child) => Transform.scale(scale: s, child: child),
            child: Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [color.withAlpha(40), color.withAlpha(12)]),
                border: Border.all(color: color.withAlpha(40)),
              ),
              child: Icon(icon, size: 40, color: color),
            ),
          ),
          const SizedBox(height: 18),
          Text(tr(title), textAlign: TextAlign.center, style: AppText.display(size: 19)),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(tr(subtitle!), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, height: 1.45)),
          ],
          if (detail != null && detail!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(detail!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, fontSize: 11, height: 1.35)),
          ],
          if (action != null) ...[const SizedBox(height: 20), action!],
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------
// Search bar with typing placeholder
// ---------------------------------------------------------------------------------------------

/// Search field whose placeholder types out example searches ("Search "Love astrologer"|").
/// With [onTap] it is a button that opens a search screen; otherwise a real text field.
class TypingSearchBar extends StatefulWidget {
  final List<String> hints;
  final String prefix;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onTap;
  final bool autofocus;
  final Widget? trailing;
  final bool elevated;

  const TypingSearchBar({
    super.key,
    required this.hints,
    this.prefix = 'Search',
    this.controller,
    this.onChanged,
    this.onSubmitted,
    this.onTap,
    this.autofocus = false,
    this.trailing,
    this.elevated = false,
  });

  @override
  State<TypingSearchBar> createState() => _TypingSearchBarState();
}

class _TypingSearchBarState extends State<TypingSearchBar> with SingleTickerProviderStateMixin {
  late final TextEditingController _c = widget.controller ?? TextEditingController();
  final _focus = FocusNode();
  late final AnimationController _caret = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..repeat(reverse: true);
  Timer? _timer;
  int _hint = 0;
  int _chars = 0;
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    _c.addListener(_changed);
    _focus.addListener(_changed);
    _schedule(const Duration(milliseconds: 500));
  }

  void _changed() => setState(() {});

  void _schedule(Duration d) {
    _timer?.cancel();
    _timer = Timer(d, _step);
  }

  void _step() {
    if (!mounted || widget.hints.isEmpty) return;
    final word = tr(widget.hints[_hint % widget.hints.length]);
    if (_c.text.isNotEmpty) return _schedule(const Duration(milliseconds: 600)); // the person is typing: wait
    setState(() {
      if (!_deleting) {
        _chars = math.min(_chars + 1, word.characters.length);
      } else {
        _chars = math.max(_chars - 1, 0);
      }
    });
    if (!_deleting && _chars == word.characters.length) {
      _deleting = true;
      _schedule(const Duration(milliseconds: 1500));
    } else if (_deleting && _chars == 0) {
      _deleting = false;
      _hint++;
      _schedule(const Duration(milliseconds: 350));
    } else {
      _schedule(Duration(milliseconds: _deleting ? 35 : 85));
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _caret.dispose();
    _c.removeListener(_changed);
    if (widget.controller == null) _c.dispose();
    _focus.dispose();
    super.dispose();
  }

  Widget _placeholder() {
    final word = widget.hints.isEmpty ? '' : tr(widget.hints[_hint % widget.hints.length]);
    final typed = word.characters.take(_chars).toString();
    return Row(children: [
      Flexible(
        child: Text.rich(
          TextSpan(children: [
            TextSpan(text: '${tr(widget.prefix)} '),
            if (typed.isNotEmpty)
              TextSpan(text: '“$typed${_chars == word.characters.length ? '”' : ''}', style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w500)),
          ]),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: AppColors.muted, fontSize: 14),
        ),
      ),
      FadeTransition(
        opacity: _caret,
        child: Container(width: 1.6, height: 17, margin: const EdgeInsets.only(left: 1), color: AppColors.orange),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final focused = _focus.hasFocus;
    final button = widget.onTap != null;
    final showHint = _c.text.isEmpty && !(focused && !button && _chars == 0);
    final field = button
        ? _placeholder()
        : Stack(alignment: Alignment.centerLeft, children: [
            if (showHint) IgnorePointer(child: _placeholder()),
            TextField(
              controller: _c,
              focusNode: _focus,
              autofocus: widget.autofocus,
              onChanged: widget.onChanged,
              onSubmitted: widget.onSubmitted,
              textInputAction: TextInputAction.search,
              cursorColor: AppColors.orange,
              style: const TextStyle(fontSize: 14.5, color: AppColors.ink),
              decoration: const InputDecoration(
                isCollapsed: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ]);
    final bar = AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      height: 50,
      padding: const EdgeInsets.only(left: 14, right: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: focused ? AppColors.orange : (widget.elevated ? Colors.transparent : AppColors.line), width: focused ? 1.6 : 1),
        boxShadow: focused
            ? [BoxShadow(color: AppColors.orange.withAlpha(40), blurRadius: 16, offset: const Offset(0, 6))]
            : widget.elevated
                ? [BoxShadow(color: Colors.black.withAlpha(30), blurRadius: 14, offset: const Offset(0, 6))]
                : null,
      ),
      child: Row(children: [
        AnimatedRotation(
          turns: focused ? .25 : 0,
          duration: const Duration(milliseconds: 300),
          child: Icon(Icons.search_rounded, color: focused ? AppColors.orange : AppColors.muted, size: 22),
        ),
        const SizedBox(width: 10),
        Expanded(child: field),
        if (!button && _c.text.isNotEmpty)
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: tr('Clear'),
            onPressed: () {
              _c.clear();
              widget.onChanged?.call('');
            },
            icon: const Icon(Icons.close_rounded, size: 20, color: AppColors.muted),
          )
        else if (widget.trailing != null)
          widget.trailing!
        else
          const SizedBox(width: 10),
      ]),
    );
    if (!button) return bar;
    return Semantics(
      button: true,
      label: tr(widget.prefix),
      child: Pressable(scale: .98, child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: widget.onTap, child: bar)),
    );
  }
}

// ---------------------------------------------------------------------------------------------
// App exit confirmation
// ---------------------------------------------------------------------------------------------

/// Asks "Exit the app?" with Stay / Exit buttons. Returns true when the person chooses Exit.
Future<bool> confirmExit(BuildContext context, {String appName = 'Astrovani'}) async {
  HapticFeedback.selectionClick();
  final r = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: tr('Close'),
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (ctx, _, __) => Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            clipBehavior: Clip.antiAlias,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                height: 110,
                width: double.infinity,
                decoration: BoxDecoration(gradient: AppColors.nightGradient),
                alignment: Alignment.center,
                child: const BrandLogo(height: 64, markOnly: true),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 6),
                child: Column(children: [
                  Text(tr('Leaving so soon?'), textAlign: TextAlign.center, style: AppText.display(size: 21)),
                  const SizedBox(height: 6),
                  Text(tr('Do you want to exit {app}?', {'app': appName}), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, height: 1.4)),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                child: Row(children: [
                  Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Stay')))),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
                      onPressed: () => Navigator.pop(ctx, true),
                      child: Text(tr('Exit')),
                    ),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    ),
    transitionBuilder: (_, a, __, child) {
      final t = CurvedAnimation(parent: a, curve: Curves.easeOutBack, reverseCurve: Curves.easeIn);
      return FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: .88, end: 1.0).animate(t), child: child));
    },
  );
  return r == true;
}

/// Wrap an app's main screen: Back first runs [onBack] (e.g. return to the Home tab, return true when
/// handled), otherwise asks before closing the app.
class ExitGuard extends StatelessWidget {
  final Widget child;
  final bool Function()? onBack;
  final String appName;

  const ExitGuard({super.key, required this.child, this.onBack, this.appName = 'Astrovani'});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (onBack?.call() == true) return;
        if (await confirmExit(context, appName: appName)) SystemNavigator.pop();
      },
      child: child,
    );
  }
}

// ---------------------------------------------------------------------------------------------
// Splash
// ---------------------------------------------------------------------------------------------

/// Animated splash: stars, a slowly turning zodiac wheel, the logo rising in with a soft glow,
/// the tagline fading in and a gold progress line that fills over [duration].
class AnimatedSplash extends StatefulWidget {
  final String tagline;
  final String? badge;
  final Duration duration;

  const AnimatedSplash({super.key, this.tagline = 'Find Clarity, Live Better', this.badge, this.duration = const Duration(seconds: 3)});

  @override
  State<AnimatedSplash> createState() => _AnimatedSplashState();
}

class _AnimatedSplashState extends State<AnimatedSplash> with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(vsync: this, duration: widget.duration)..forward();
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 40))..repeat();
  late final AnimationController _glow = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat(reverse: true);

  @override
  void dispose() {
    _intro.dispose();
    _spin.dispose();
    _glow.dispose();
    super.dispose();
  }

  Animation<double> _part(double a, double b, [Curve curve = Curves.easeOutCubic]) => CurvedAnimation(parent: _intro, curve: Interval(a, b, curve: curve));

  @override
  Widget build(BuildContext context) {
    final logo = _part(0, .35, Curves.easeOutBack);
    final text = _part(.3, .6);
    final wheel = _part(0, .5);
    return Scaffold(
      body: NightSky(
        wheel: false,
        child: Stack(children: [
          Align(
            alignment: const Alignment(0, -.15),
            child: FadeTransition(
              opacity: wheel,
              child: RepaintBoundary(
                child: RotationTransition(
                  turns: _spin,
                  child: const SizedBox(width: 330, height: 330, child: CustomPaint(painter: ZodiacWheelPainter())),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(children: [
              const Spacer(flex: 3),
              AnimatedBuilder(
                animation: Listenable.merge([logo, _glow]),
                builder: (_, child) => Opacity(
                  opacity: logo.value.clamp(0, 1),
                  child: Transform.scale(
                    scale: .7 + .3 * logo.value,
                    child: Container(
                      decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
                        BoxShadow(color: AppColors.gold.withAlpha((30 + 50 * _glow.value).round()), blurRadius: 60 + 30 * _glow.value, spreadRadius: 4),
                      ]),
                      child: child,
                    ),
                  ),
                ),
                child: const BrandLogo(height: 112),
              ),
              if (widget.badge != null) ...[
                const SizedBox(height: 10),
                FadeTransition(
                    opacity: text, child: Text(tr(widget.badge!), style: TextStyle(color: AppColors.gold, letterSpacing: 4, fontSize: 12, fontWeight: FontWeight.w600))),
              ],
              const Spacer(flex: 3),
              FadeTransition(
                opacity: text,
                child: SlideTransition(
                  position: Tween(begin: const Offset(0, .6), end: Offset.zero).animate(text),
                  child: Text(tr(widget.tagline), textAlign: TextAlign.center, style: AppText.display(size: 18, color: Colors.white)),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: 120,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: AnimatedBuilder(
                    animation: _intro,
                    builder: (_, __) => LinearProgressIndicator(
                      value: Curves.easeInOut.transform(_intro.value),
                      minHeight: 3,
                      backgroundColor: Colors.white.withAlpha(30),
                      color: AppColors.gold,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 34),
            ]),
          ),
        ]),
      ),
    );
  }
}
