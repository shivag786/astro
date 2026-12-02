import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'astro_ui.dart';
import 'i18n.dart';
import 'models.dart';
import 'motion.dart';
import 'theme.dart';
import 'widgets.dart';

/// Digital gifts (Admin → Community → Gifts): picker sheet, full-screen gift animations
/// and floating live reactions.

class GiftItem {
  final int id;
  final String name;
  final String icon;
  final String? image;
  final double price;
  final String animation; // float | burst | rain | spin | glow

  const GiftItem({required this.id, required this.name, required this.icon, this.image, this.price = 0, this.animation = 'float'});

  factory GiftItem.fromJson(Map<String, dynamic> j) => GiftItem(
        id: asInt(j['id']),
        name: j['name']?.toString() ?? '',
        icon: j['icon']?.toString() ?? '🎁',
        image: (j['image'] ?? '').toString().isEmpty ? null : j['image'].toString(),
        price: asDouble(j['price']),
        animation: j['animation']?.toString() ?? 'float',
      );
}

class Gifts {
  /// Set by the user app: opens wallet recharge when a gift costs more than the balance.
  static Future<void> Function(BuildContext context)? onRecharge;
}

/// Gift picture: the uploaded image, or the emoji.
class GiftIcon extends StatelessWidget {
  final String icon;
  final String? image;
  final double size;

  const GiftIcon({super.key, required this.icon, this.image, this.size = 36});

  @override
  Widget build(BuildContext context) {
    if (image != null && image!.isNotEmpty) {
      return NetImage(image, width: size, height: size, radius: size * .2, fit: BoxFit.contain, placeholderIcon: Icons.card_giftcard);
    }
    return Text(icon, style: TextStyle(fontSize: size * .82, height: 1.1));
  }
}

/// Bottom sheet with the gift catalogue and wallet balance. [send] performs the API call for the chosen gift
/// and returns the new wallet balance (or throws [ApiException]). Returns the gift that was sent.
Future<GiftItem?> showGiftPicker(BuildContext context, {required String toName, required Future<double?> Function(GiftItem gift) send}) {
  return showModalBottomSheet<GiftItem>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _GiftSheet(toName: toName, send: send),
  );
}

class _GiftSheet extends StatefulWidget {
  final String toName;
  final Future<double?> Function(GiftItem gift) send;

  const _GiftSheet({required this.toName, required this.send});

  @override
  State<_GiftSheet> createState() => _GiftSheetState();
}

class _GiftSheetState extends State<_GiftSheet> {
  List<GiftItem>? _items;
  double _balance = 0;
  String? _error;
  GiftItem? _picked;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = asMap(await Api.get('/app/gifts'));
      if (!mounted) return;
      setState(() {
        _items = asMapList(r['items']).map(GiftItem.fromJson).toList();
        _balance = asDouble(r['balance']);
        _error = r['enabled'] == false ? tr('Gifts are turned off right now') : null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _send() async {
    final g = _picked;
    if (g == null || _sending) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final outer = navigator.context; // stays mounted after this sheet closes
    setState(() => _sending = true);
    try {
      final bal = await widget.send(g);
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      if (bal != null) _balance = bal;
      Navigator.pop(context, g);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.paymentRequired && Gifts.onRecharge != null) {
        navigator.pop();
        messenger.showSnackBar(SnackBar(
          content: Text(e.message),
          action: SnackBarAction(label: tr('Recharge'), onPressed: () => Gifts.onRecharge!(outer)),
        ));
      } else {
        showSnack(context, e.message, error: true);
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(tr('Send a gift to {name}', {'name': widget.toName}), style: AppText.display(size: 20))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(20)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.account_balance_wallet_outlined, size: 16, color: AppColors.orange),
                const SizedBox(width: 4),
                Text(formatMoney(_balance), style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
            ),
          ]),
          const SizedBox(height: 4),
          Text(tr('Gifts are paid from your wallet and go to the astrologer.'), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
          const SizedBox(height: 12),
          if (_error != null)
            Padding(padding: const EdgeInsets.all(20), child: ErrorView(message: _error, onRetry: _load))
          else if (items == null)
            const SizedBox(height: 220, child: SkeletonList(count: 2, avatar: false))
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, mainAxisSpacing: 10, crossAxisSpacing: 10, mainAxisExtent: 108),
              itemCount: items.length,
              itemBuilder: (_, i) {
                final g = items[i];
                final on = _picked?.id == g.id;
                final affordable = g.price <= _balance + .001;
                return FadeSlideIn(
                  index: i,
                  child: Pressable(
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _picked = g);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        decoration: BoxDecoration(
                          color: on ? AppColors.cream : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: on ? AppColors.orange : AppColors.line, width: on ? 2 : 1),
                          boxShadow: on ? AppColors.glow : null,
                        ),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          AnimatedScale(
                              scale: on ? 1.18 : 1,
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeOutBack,
                              child: GiftIcon(icon: g.icon, image: g.image, size: 40)),
                          const SizedBox(height: 4),
                          Text(tr(g.name), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                          Text(formatMoney(g.price),
                              style: TextStyle(fontSize: 11.5, color: affordable ? AppColors.orangeDark : AppColors.muted, fontWeight: FontWeight.w700)),
                        ]),
                      ),
                    ),
                  ),
                );
              },
            ),
          const SizedBox(height: 14),
          GradientButton(
            _picked == null ? 'Choose a gift' : tr('Send {gift} · {price}', {'gift': tr(_picked!.name), 'price': formatMoney(_picked!.price)}),
            icon: Icons.card_giftcard,
            busy: _sending,
            onPressed: _picked == null ? null : _send,
          ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------
// Gift animation overlay
// ---------------------------------------------------------------------------------------------

/// Queue of gifts to animate over a live stream / chat. Call [play] with each gift received.
class GiftOverlayController extends ChangeNotifier {
  final List<(GiftItem, String)> _queue = [];

  void play(GiftItem gift, String from) {
    if (_queue.length > 8) return; // a storm of gifts: skip extras
    _queue.add((gift, from));
    notifyListeners();
  }

  (GiftItem, String)? _take() => _queue.isEmpty ? null : _queue.removeAt(0);
}

/// Full-area overlay that plays gift animations one after another (does not take touches).
class GiftOverlay extends StatefulWidget {
  final GiftOverlayController controller;

  const GiftOverlay({super.key, required this.controller});

  @override
  State<GiftOverlay> createState() => _GiftOverlayState();
}

class _GiftOverlayState extends State<GiftOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2800));
  (GiftItem, String)? _current;
  final _rnd = math.Random();
  List<Offset> _seeds = [];

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_next);
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) {
        setState(() => _current = null);
        _next();
      }
    });
  }

  void _next() {
    if (_current != null || !mounted) return;
    final n = widget.controller._take();
    if (n == null) return;
    _seeds = List.generate(18, (_) => Offset(_rnd.nextDouble(), _rnd.nextDouble()));
    setState(() => _current = n);
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_next);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cur = _current;
    if (cur == null) return const SizedBox.shrink();
    final (gift, from) = cur;
    return IgnorePointer(
      child: RepaintBoundary(
          child: LayoutBuilder(
        builder: (_, box) => AnimatedBuilder(
          animation: _c,
          builder: (_, __) {
            final t = _c.value;
            final fade = t < .85 ? 1.0 : (1 - (t - .85) / .15);
            return Opacity(
              opacity: fade.clamp(0, 1),
              child: Stack(children: [
                ..._effect(gift, t, box.biggest),
                // "Asha sent Diya 🪔" banner
                Positioned(
                  left: 12,
                  top: box.maxHeight * .22,
                  child: Transform.translate(
                    offset: Offset(-260 * (1 - Curves.easeOutBack.transform((t / .2).clamp(0, 1))), 0),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(6, 6, 14, 6),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [AppColors.goldDeep.withAlpha(235), AppColors.orange.withAlpha(225)]),
                        borderRadius: BorderRadius.circular(30),
                        boxShadow: [BoxShadow(color: AppColors.gold.withAlpha(120), blurRadius: 16)],
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Container(
                          width: 34,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                          child: GiftIcon(icon: gift.icon, image: gift.image, size: 24),
                        ),
                        const SizedBox(width: 8),
                        Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                          Text(from, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
                          Text(tr('sent {gift}', {'gift': tr(gift.name)}), style: const TextStyle(color: Colors.white, fontSize: 12)),
                        ]),
                      ]),
                    ),
                  ),
                ),
              ]),
            );
          },
        ),
      )),
    );
  }

  Widget _icon(GiftItem g, double size) => GiftIcon(icon: g.icon, image: g.image, size: size);

  List<Widget> _effect(GiftItem g, double t, Size s) {
    final cx = s.width / 2, cy = s.height * .45;
    final pop = Curves.elasticOut.transform((t / .45).clamp(0, 1));
    Widget at(double x, double y, Widget child, {double scale = 1, double angle = 0}) => Positioned(
          left: x - 60,
          top: y - 60,
          width: 120,
          height: 120,
          child: Center(child: Transform.rotate(angle: angle, child: Transform.scale(scale: scale, child: child))),
        );
    switch (g.animation) {
      case 'rain':
        return [
          for (var i = 0; i < _seeds.length; i++)
            at(_seeds[i].dx * s.width, -60 + ((t * 1.3 + _seeds[i].dy * .6) % 1.3) * (s.height + 120), _icon(g, 30 + 18 * _seeds[i].dy),
                angle: (_seeds[i].dx - .5) * t * 4),
          at(cx, cy, _icon(g, 110), scale: pop),
        ];
      case 'burst':
        return [
          for (var i = 0; i < 12; i++)
            at(cx + math.cos(i / 12 * 2 * math.pi) * 170 * Curves.easeOut.transform((t / .7).clamp(0, 1)),
                cy + math.sin(i / 12 * 2 * math.pi) * 170 * Curves.easeOut.transform((t / .7).clamp(0, 1)), _icon(g, 34),
                scale: 1 - (t * .6)),
          at(cx, cy, _icon(g, 120), scale: pop),
        ];
      case 'spin':
        return [
          at(
              cx,
              cy,
              Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.gold.withAlpha(200), width: 4),
                    boxShadow: [BoxShadow(color: AppColors.gold.withAlpha(120), blurRadius: 40)]),
              ),
              scale: pop),
          at(cx, cy, _icon(g, 110), scale: pop, angle: Curves.easeOutCubic.transform(t.clamp(0, .7) / .7) * 4 * math.pi),
        ];
      case 'glow':
        final pulse = .5 + .5 * math.sin(t * 6 * math.pi);
        return [
          at(
              cx,
              cy,
              Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                    shape: BoxShape.circle, gradient: RadialGradient(colors: [AppColors.gold.withAlpha((150 + 80 * pulse).round()), AppColors.gold.withAlpha(0)])),
              ),
              scale: pop * (1 + .15 * pulse)),
          at(cx, cy, _icon(g, 110), scale: pop),
        ];
      default: // float
        return [
          for (var i = 0; i < 7; i++)
            at(cx + math.sin(t * 5 + i) * 60 + (i - 3) * 30, s.height - (t * 1.1 - i * .06).clamp(0, 1) * s.height * .9, _icon(g, 34), scale: 1 - t * .3),
          at(cx, s.height * (.75 - .3 * Curves.easeOut.transform(t)), _icon(g, 110), scale: pop),
        ];
    }
  }
}

// ---------------------------------------------------------------------------------------------
// Floating reactions (live)
// ---------------------------------------------------------------------------------------------

class ReactionController extends ChangeNotifier {
  final List<String> _pending = [];

  void add(String emoji) {
    if (_pending.length > 30) return;
    _pending.add(emoji);
    notifyListeners();
  }
}

/// Column on the right edge where reaction emojis float up and fade (Instagram-live style).
class FloatingReactions extends StatefulWidget {
  final ReactionController controller;
  final double width;

  const FloatingReactions({super.key, required this.controller, this.width = 90});

  @override
  State<FloatingReactions> createState() => _FloatingReactionsState();
}

class _Bubble {
  final String emoji;
  final DateTime born;
  final double drift;
  final double size;

  _Bubble(this.emoji, this.drift, this.size) : born = DateTime.now();
}

class _FloatingReactionsState extends State<FloatingReactions> with SingleTickerProviderStateMixin {
  static const _life = Duration(milliseconds: 2400);
  final List<_Bubble> _items = [];
  final _rnd = math.Random();
  late final AnimationController _tick = AnimationController(vsync: this, duration: const Duration(seconds: 1));

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_take);
  }

  void _take() {
    final c = widget.controller;
    if (c._pending.isEmpty) return;
    for (final e in c._pending) {
      _items.add(_Bubble(e, _rnd.nextDouble() * 2 - 1, 26 + _rnd.nextDouble() * 12));
    }
    c._pending.clear();
    if (_items.length > 40) _items.removeRange(0, _items.length - 40);
    if (!_tick.isAnimating) _tick.repeat();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_take);
    _tick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
          child: SizedBox(
        width: widget.width,
        child: LayoutBuilder(
          builder: (_, box) => AnimatedBuilder(
            animation: _tick,
            builder: (_, __) {
              final now = DateTime.now();
              _items.removeWhere((b) => now.difference(b.born) > _life);
              if (_items.isEmpty && _tick.isAnimating) scheduleMicrotask(() => _tick.stop());
              return Stack(clipBehavior: Clip.none, children: [
                for (final b in _items)
                  Builder(builder: (_) {
                    final t = now.difference(b.born).inMilliseconds / _life.inMilliseconds;
                    final y = box.maxHeight - 40 - t * (box.maxHeight - 40);
                    final x = widget.width / 2 - b.size / 2 + math.sin(t * 3 * math.pi + b.drift * 3) * 18 * b.drift.sign;
                    final scale = t < .15 ? Curves.easeOutBack.transform(t / .15) : 1.0;
                    return Positioned(
                      left: x,
                      top: y,
                      child: Opacity(
                        opacity: (t < .7 ? 1.0 : 1 - (t - .7) / .3).clamp(0.0, 1.0),
                        child: Transform.scale(scale: scale, child: Text(b.emoji, style: TextStyle(fontSize: b.size))),
                      ),
                    );
                  }),
              ]);
            },
          ),
        ),
      )),
    );
  }
}

/// Animated gift card shown inside a chat bubble ("[gift]{...}").
class GiftMessageCard extends StatefulWidget {
  final Map<String, dynamic> gift;
  final bool mine;

  const GiftMessageCard({super.key, required this.gift, required this.mine});

  @override
  State<GiftMessageCard> createState() => _GiftMessageCardState();
}

class _GiftMessageCardState extends State<GiftMessageCard> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.gift;
    return Container(
      width: 190,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [AppColors.goldLight, AppColors.cream], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        AnimatedBuilder(
          animation: _c,
          builder: (_, child) => Transform.translate(
            offset: Offset(0, -6 * Curves.easeInOut.transform(_c.value)),
            child: Transform.rotate(angle: (.5 - _c.value) * .25, child: child),
          ),
          child: GiftIcon(icon: g['icon']?.toString() ?? '🎁', image: (g['image'] ?? '').toString().isEmpty ? null : g['image'].toString(), size: 56),
        ),
        const SizedBox(height: 6),
        Text(widget.mine ? tr('You sent {gift}', {'gift': tr(g['name']?.toString() ?? '')}) : tr('Sent you {gift}', {'gift': tr(g['name']?.toString() ?? '')}),
            textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
        if (g['price'] != null) Text(formatMoney(asDouble(g['price'])), style: TextStyle(color: AppColors.goldDeep, fontWeight: FontWeight.w700, fontSize: 12.5)),
      ]),
    );
  }
}
