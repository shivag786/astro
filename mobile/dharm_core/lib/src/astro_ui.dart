import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;

import 'i18n.dart';
import 'models.dart';
import 'motion.dart';
import 'theme.dart';

/// Astrovani UI kit shared by the user app and the pandit app.

const _brandPath = 'packages/dharm_core/assets/brand';

/// Gold lotus + "Astrovani" wordmark (transparent PNG, made for dark backgrounds).
class BrandLogo extends StatelessWidget {
  final double height;
  final bool markOnly;

  const BrandLogo({super.key, this.height = 44, this.markOnly = false});

  @override
  Widget build(BuildContext context) {
    return Image.asset('$_brandPath/${markOnly ? 'lotus.png' : 'logo_full.png'}', height: height, fit: BoxFit.contain, filterQuality: FilterQuality.medium);
  }
}

/// Onboarding / hero artwork bundled with the app (1, 2 or 3).
Image brandArt(int n, {BoxFit fit = BoxFit.cover}) => Image.asset('$_brandPath/onboard$n.jpg', fit: fit, width: double.infinity, height: double.infinity);

/// Night sky with stars and a golden zodiac wheel.
class NightSky extends StatelessWidget {
  final Widget? child;
  final bool wheel;
  final Alignment wheelAlignment;
  final double wheelSize;

  const NightSky({super.key, this.child, this.wheel = true, this.wheelAlignment = const Alignment(1.15, -.2), this.wheelSize = 230});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(gradient: AppColors.nightGradient),
      child: Stack(children: [
        const Positioned.fill(child: CustomPaint(painter: _StarsPainter())),
        if (wheel)
          Positioned.fill(
            child: Align(
              alignment: wheelAlignment,
              child: SizedBox(width: wheelSize, height: wheelSize, child: const CustomPaint(painter: ZodiacWheelPainter())),
            ),
          ),
        if (child != null) child!,
      ]),
    );
  }
}

class _StarsPainter extends CustomPainter {
  const _StarsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(7);
    final p = Paint();
    for (var i = 0; i < 70; i++) {
      final o = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height);
      final r = rnd.nextDouble() * 1.3 + .2;
      p.color = Colors.white.withAlpha((rnd.nextDouble() * 150 + 40).toInt());
      canvas.drawCircle(o, r, p);
    }
    // soft glow near the horizon
    final glow = Paint()
      ..shader = RadialGradient(colors: [AppColors.orange.withAlpha(60), Colors.transparent])
          .createShader(Rect.fromCircle(center: Offset(size.width * .8, size.height * 1.05), radius: size.width * .6));
    canvas.drawRect(Offset.zero & size, glow);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Thin golden zodiac wheel with the 12 signs.
class ZodiacWheelPainter extends CustomPainter {
  final double opacity;

  const ZodiacWheelPainter({this.opacity = .55});

  static const glyphs = ['♈', '♉', '♊', '♋', '♌', '♍', '♎', '♏', '♐', '♑', '♒', '♓'];

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final a = (255 * opacity).toInt();
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = AppColors.gold.withAlpha(a);
    canvas.drawCircle(c, r * .98, line);
    canvas.drawCircle(c, r * .78, line);
    canvas.drawCircle(c, r * .5, line..color = AppColors.gold.withAlpha(a ~/ 2));
    for (var i = 0; i < 12; i++) {
      final ang = (i * 30 - 90) * math.pi / 180;
      canvas.drawLine(c + Offset(math.cos(ang), math.sin(ang)) * r * .78, c + Offset(math.cos(ang), math.sin(ang)) * r * .98, line..color = AppColors.gold.withAlpha(a));
      final mid = ((i * 30 + 15) - 90) * math.pi / 180;
      final tp = TextPainter(
        text: TextSpan(text: glyphs[i], style: TextStyle(color: AppColors.goldLight.withAlpha(a + 40 > 255 ? 255 : a + 40), fontSize: r * .13)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, c + Offset(math.cos(mid), math.sin(mid)) * r * .88 - Offset(tp.width / 2, tp.height / 2));
    }
    final glow = Paint()
      ..shader = RadialGradient(colors: [AppColors.goldLight.withAlpha(a), Colors.transparent]).createShader(Rect.fromCircle(center: c, radius: r * .45));
    canvas.drawCircle(c, r * .45, glow);
  }

  @override
  bool shouldRepaint(covariant ZodiacWheelPainter oldDelegate) => oldDelegate.opacity != opacity;
}

/// White wallet pill shown in headers ("Wallet ₹ 500  (+)").
class WalletPill extends StatelessWidget {
  final double balance;
  final VoidCallback? onTap;

  const WalletPill({super.key, required this.balance, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 5, 5, 5),
        decoration: BoxDecoration(
            color: const Color(0xFFFFF8F0), borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: Colors.black.withAlpha(40), blurRadius: 8)]),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.account_balance_wallet_outlined, color: AppColors.orange, size: 20),
          const SizedBox(width: 6),
          Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(tr('Wallet'), style: const TextStyle(fontSize: 9.5, color: AppColors.muted, height: 1.1)),
            Text(formatMoney(balance), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.ink, height: 1.15)),
          ]),
          const SizedBox(width: 6),
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(color: AppColors.orange, shape: BoxShape.circle),
            child: const Icon(Icons.add, color: Colors.white, size: 16),
          ),
        ]),
      ),
    );
  }
}

/// Dark night-sky page header: back/menu button, centered logo, trailing actions,
/// a serif title (second line in gold) and a subtitle. [bottom] overlaps the header's lower edge.
class AstroHeader extends StatelessWidget {
  final String? title;
  final String? titleAccent;
  final String? subtitle;
  final Widget? leading;
  final bool showBack;
  final List<Widget> actions;
  final Widget? art;
  final Widget? child;
  final double bottomPadding;
  final bool compact;

  const AstroHeader({
    super.key,
    this.title,
    this.titleAccent,
    this.subtitle,
    this.leading,
    this.showBack = true,
    this.actions = const [],
    this.art,
    this.child,
    this.bottomPadding = 22,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final canPop = Navigator.of(context).canPop();
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(26)),
      child: NightSky(
        wheel: art == null,
        child: Stack(children: [
          if (art != null) Positioned(right: 0, bottom: 0, top: top + 40, child: art!),
          Padding(
            padding: EdgeInsets.fromLTRB(8, top + 6, 12, bottomPadding),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                height: 52,
                child: Row(children: [
                  SizedBox(
                    width: 48,
                    child: leading ??
                        (showBack && canPop ? IconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back, color: Colors.white)) : null),
                  ),
                  const Expanded(child: Center(child: BrandLogo(height: 40))),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 48),
                    child: Row(mainAxisSize: MainAxisSize.min, children: actions),
                  ),
                ]),
              ),
              if (title != null)
                Padding(
                  padding: EdgeInsets.fromLTRB(12, compact ? 6 : 14, 12, 0),
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: tr(title!)),
                      if (titleAccent != null) TextSpan(text: ' ${tr(titleAccent!)}', style: TextStyle(color: AppColors.gold)),
                    ]),
                    style: AppText.display(size: compact ? 24 : 29, color: Colors.white, height: 1.15),
                  ),
                ),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 90, 0),
                  child: Text(tr(subtitle!), style: TextStyle(color: Colors.white.withAlpha(215), fontSize: 13.5, height: 1.4)),
                ),
              if (child != null) Padding(padding: const EdgeInsets.fromLTRB(4, 12, 0, 0), child: child!),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Small round icon button for dark headers (search, cart, bell...) with an optional badge.
class HeaderIcon extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final int badge;

  const HeaderIcon({super.key, required this.icon, required this.onTap, this.badge = 0});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      icon: Badge(
        isLabelVisible: badge > 0,
        label: Text('$badge'),
        backgroundColor: AppColors.danger,
        child: Icon(icon, color: Colors.white, size: 25),
      ),
    );
  }
}

/// Orange gradient button (primary call to action).
class GradientButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final IconData? trailingIcon;
  final VoidCallback? onPressed;
  final bool busy;
  final double height;
  final Gradient? gradient; // default: the brand gradient (admin theme)

  const GradientButton(this.label, {super.key, this.icon, this.trailingIcon, this.onPressed, this.busy = false, this.height = 52, this.gradient});

  @override
  Widget build(BuildContext context) {
    final gradient = this.gradient ?? AppColors.heroGradient;
    final enabled = onPressed != null && !busy;
    return Pressable(
      enabled: enabled,
      scale: .97,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: enabled || busy ? 1 : .55,
        child: Container(
          height: height,
          decoration: BoxDecoration(gradient: gradient, borderRadius: BorderRadius.circular(14), boxShadow: enabled ? AppColors.glow : null),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: enabled ? onPressed : null,
              child: Center(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  transitionBuilder: (c, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: a, child: c)),
                  child: busy
                      ? const SizedBox(key: ValueKey('busy'), width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                      : Padding(
                          key: const ValueKey('label'),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            if (icon != null) ...[Icon(icon, color: Colors.white, size: 20), const SizedBox(width: 8)],
                            Flexible(
                                child: Text(tr(label),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w600))),
                            if (trailingIcon != null) ...[const SizedBox(width: 8), Icon(trailingIcon, color: Colors.white, size: 20)],
                          ]),
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Gold pill button used on dark onboarding screens ("Send OTP →").
class GoldButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  const GoldButton(this.label, {super.key, this.onPressed, this.busy = false});

  @override
  Widget build(BuildContext context) => GradientButton(label,
      onPressed: onPressed,
      busy: busy,
      trailingIcon: Icons.arrow_forward,
      gradient: const LinearGradient(colors: [Color(0xFFFFD27A), Color(0xFFF2B544), Color(0xFFE29A2B)]));
}

/// Serif section title with an optional "View All →" link.
class AstroSection extends StatelessWidget {
  final String title;
  final String? trailing;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  const AstroSection(this.title, {super.key, this.trailing, this.onTap, this.padding = const EdgeInsets.fromLTRB(16, 20, 12, 10)});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(children: [
        Expanded(child: Text(tr(title), style: AppText.display(size: 19))),
        if (onTap != null)
          InkWell(
            onTap: onTap,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(tr(trailing ?? 'View All'), style: TextStyle(color: AppColors.orange, fontWeight: FontWeight.w600, fontSize: 13)),
              Icon(Icons.arrow_forward, size: 15, color: AppColors.orange),
            ]),
          ),
      ]),
    );
  }
}

/// Rounded white card with a soft border.
class AstroCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final EdgeInsets margin;
  final VoidCallback? onTap;
  final Color color;
  final Color? borderColor;
  final double radius;

  const AstroCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.margin = EdgeInsets.zero,
    this.onTap,
    this.color = Colors.white,
    this.borderColor,
    this.radius = 16,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: Pressable(
        enabled: onTap != null,
        scale: .98,
        child: Material(
          color: color,
          borderRadius: BorderRadius.circular(radius),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(radius),
            child: Container(
              padding: padding,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(radius), border: Border.all(color: borderColor ?? AppColors.line)),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Pill tabs ("All (8)  Upcoming (3)  Completed").
class SegmentTabs extends StatelessWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  final List<IconData?>? icons;
  final EdgeInsets padding;

  const SegmentTabs(
      {super.key, required this.labels, required this.index, required this.onChanged, this.icons, this.padding = const EdgeInsets.symmetric(horizontal: 16)});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 42,
      child: ListView.separated(
        padding: padding,
        scrollDirection: Axis.horizontal,
        itemCount: labels.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final on = i == index;
          final icon = icons != null && i < icons!.length ? icons![i] : null;
          return GestureDetector(
            onTap: () => onChanged(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? AppColors.orange : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: on ? AppColors.orange : AppColors.line),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (icon != null) ...[Icon(icon, size: 17, color: on ? Colors.white : AppColors.muted), const SizedBox(width: 6)],
                Text(tr(labels[i]), style: TextStyle(color: on ? Colors.white : AppColors.ink, fontWeight: FontWeight.w600, fontSize: 13)),
              ]),
            ),
          );
        },
      ),
    );
  }
}

/// Coloured status label ("Upcoming", "Completed", "Cancelled", "Success"...).
class StatusPill extends StatelessWidget {
  final String status;
  final String? label;

  const StatusPill(this.status, {super.key, this.label});

  static Color colorOf(String s) {
    switch (s) {
      case 'completed':
      case 'success':
      case 'delivered':
      case 'confirmed':
      case 'verified':
      case 'paid':
      case 'approved':
        return AppColors.green;
      case 'cancelled':
      case 'failed':
      case 'rejected':
      case 'missed':
        return AppColors.danger;
      case 'upcoming':
      case 'shipped':
      case 'out_for_delivery':
        return AppColors.info;
      default:
        return AppColors.orange;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = colorOf(status);
    final text = label ?? status.replaceAll('_', ' ').split(' ').map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}').join(' ');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: c.withAlpha(24), borderRadius: BorderRadius.circular(8)),
      child: Text(tr(text), style: TextStyle(color: c, fontWeight: FontWeight.w600, fontSize: 11.5)),
    );
  }
}

/// Light coloured box with an icon: info (blue), note (orange), success (green), danger (red).
class NoteBox extends StatelessWidget {
  final String? title;
  final String? text;
  final List<String> bullets;
  final String kind;
  final IconData? icon;
  final Widget? trailing;

  const NoteBox({super.key, this.title, this.text, this.bullets = const [], this.kind = 'info', this.icon, this.trailing});

  @override
  Widget build(BuildContext context) {
    final c = switch (kind) { 'note' => AppColors.orange, 'success' => AppColors.green, 'danger' => AppColors.danger, _ => AppColors.info };
    final ic = icon ?? switch (kind) { 'note' => Icons.info, 'success' => Icons.verified_user, 'danger' => Icons.error, _ => Icons.info };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.withAlpha(16), borderRadius: BorderRadius.circular(14), border: Border.all(color: c.withAlpha(40))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(ic, color: c, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (title != null) Text(tr(title!), style: TextStyle(color: c, fontWeight: FontWeight.w700, fontSize: 14)),
            if (text != null)
              Padding(
                  padding: EdgeInsets.only(top: title != null ? 3 : 0),
                  child: Text(tr(text!), style: const TextStyle(fontSize: 12.5, color: AppColors.ink, height: 1.4))),
            for (final b in bullets)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('•  ', style: TextStyle(color: AppColors.muted)),
                  Expanded(child: Text(tr(b), style: const TextStyle(fontSize: 12.5, color: AppColors.ink, height: 1.35))),
                ]),
              ),
          ]),
        ),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

/// Label / value line used in detail cards.
class KeyValueRow extends StatelessWidget {
  final IconData? icon;
  final String label;
  final String value;
  final Color? valueColor;
  final bool bold;

  const KeyValueRow({super.key, this.icon, required this.label, required this.value, this.valueColor, this.bold = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (icon != null) ...[Icon(icon, size: 18, color: AppColors.orange), const SizedBox(width: 10)],
        Expanded(flex: 4, child: Text(tr(label), style: const TextStyle(color: AppColors.muted, fontSize: 13))),
        Expanded(
          flex: 6,
          child: Text(value,
              textAlign: TextAlign.right, style: TextStyle(fontSize: 13.5, fontWeight: bold ? FontWeight.w800 : FontWeight.w600, color: valueColor ?? AppColors.ink)),
        ),
      ]),
    );
  }
}

/// Horizontal 7-day date picker ("Sun 18  Mon 19  [Tue 20]...").
class DateStrip extends StatelessWidget {
  final DateTime selected;
  final DateTime start;
  final ValueChanged<DateTime> onChanged;
  final int days;

  const DateStrip({super.key, required this.selected, required this.start, required this.onChanged, this.days = 7});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(days, (i) {
        final d = DateTime(start.year, start.month, start.day + i);
        final on = d.year == selected.year && d.month == selected.month && d.day == selected.day;
        final past = d.isBefore(DateTime.now().subtract(const Duration(days: 1)));
        return Expanded(
          child: GestureDetector(
            onTap: past ? null : () => onChanged(d),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 3),
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: on ? AppColors.orange : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: on ? AppColors.orange : AppColors.line),
              ),
              child: Column(children: [
                Text(DateFormat('EEE').format(d), style: TextStyle(fontSize: 11.5, color: on ? Colors.white : (past ? AppColors.line : AppColors.muted))),
                const SizedBox(height: 4),
                Text('${d.day}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: on ? Colors.white : (past ? AppColors.line : AppColors.ink))),
              ]),
            ),
          ),
        );
      }),
    );
  }
}

/// Grid of time slots (09:00 AM ...). Slots: [{time, label, available}].
class TimeSlotGrid extends StatelessWidget {
  final List<Map<String, dynamic>> slots;
  final String? selected;
  final ValueChanged<String> onChanged;

  const TimeSlotGrid({super.key, required this.slots, required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    if (slots.isEmpty) {
      return Padding(padding: const EdgeInsets.all(16), child: Text(tr('No slots available on this day'), style: const TextStyle(color: AppColors.muted)));
    }
    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 2.2,
      children: [
        for (final s in slots)
          Builder(builder: (_) {
            final on = s['time'] == selected;
            final ok = s['available'] == true;
            return GestureDetector(
              onTap: ok ? () => onChanged(s['time'].toString()) : null,
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: on ? AppColors.orange : (ok ? Colors.white : const Color(0xFFF3F1F6)),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: on ? AppColors.orange : AppColors.line),
                ),
                child: Text(s['label'].toString(),
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: on ? Colors.white : (ok ? AppColors.ink : const Color(0xFFBDB8C8)),
                        decoration: ok ? null : TextDecoration.lineThrough)),
              ),
            );
          }),
      ],
    );
  }
}

/// Square-ish feature tile: coloured icon in a rounded box + label (home service tiles, quick actions).
class FeatureTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final Color? background;

  const FeatureTile({super.key, required this.icon, required this.label, required this.color, required this.onTap, this.background});

  @override
  Widget build(BuildContext context) {
    return Pressable(
        child: Material(
      color: background ?? color.withAlpha(18),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                  color: color, borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: color.withAlpha(70), blurRadius: 10, offset: const Offset(0, 4))]),
              child: Icon(icon, color: Colors.white, size: 22),
            ),
            const SizedBox(height: 8),
            Text(tr(label),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.ink, height: 1.2)),
          ]),
        ),
      ),
    ));
  }
}

/// Round outline icon + label (home categories row: Love, Career...).
class CircleCategory extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const CircleCategory({super.key, required this.icon, required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Pressable(
        child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color.withAlpha(20), border: Border.all(color: color.withAlpha(60))),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 6),
          Text(tr(label),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w500, color: AppColors.ink, height: 1.2)),
        ]),
      ),
    ));
  }
}

/// Settings-style list row with a coloured round icon, title, subtitle and chevron.
class MenuRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Color? color; // default: brand primary
  final VoidCallback? onTap;
  final Widget? trailing;

  const MenuRow({super.key, required this.icon, required this.title, this.subtitle, this.color, this.onTap, this.trailing});

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? AppColors.orange;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: color.withAlpha(22), shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(title), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
              if (subtitle != null) Text(tr(subtitle!), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
            ]),
          ),
          trailing ?? const Icon(Icons.chevron_right, color: AppColors.muted),
        ]),
      ),
    );
  }
}

/// Blue verified tick shown after the names of astrologers the admin has verified.
class VerifiedTick extends StatelessWidget {
  final double size;

  const VerifiedTick({super.key, this.size = 16});

  @override
  Widget build(BuildContext context) => Icon(Icons.verified, color: const Color(0xFF1D9BF0), size: size);
}

/// Small green "● Online" badge.
class OnlineBadge extends StatelessWidget {
  final bool online;
  final bool busy;

  const OnlineBadge({super.key, this.online = true, this.busy = false});

  @override
  Widget build(BuildContext context) {
    final c = busy ? AppColors.orange : (online ? AppColors.online : const Color(0xFF8E8AA0));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.circle, size: 6, color: Colors.white),
        const SizedBox(width: 4),
        Text(tr(busy ? 'Busy' : (online ? 'Online' : 'Offline')), style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

/// "★ 4.9" white rating chip.
class RatingChip extends StatelessWidget {
  final double rating;

  const RatingChip(this.rating, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), boxShadow: [BoxShadow(color: Colors.black.withAlpha(25), blurRadius: 4)]),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.star_rounded, color: Color(0xFFF59E0B), size: 14),
        const SizedBox(width: 2),
        Text(rating.toStringAsFixed(1), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

/// Success / failure screen body: big icon, title, message.
class ResultHero extends StatelessWidget {
  final bool success;
  final String title;
  final String? message;
  final IconData? icon;

  const ResultHero({super.key, this.success = true, required this.title, this.message, this.icon});

  @override
  Widget build(BuildContext context) {
    final c = success ? AppColors.green : AppColors.danger;
    return Column(children: [
      Container(
        width: 96,
        height: 96,
        decoration: BoxDecoration(shape: BoxShape.circle, color: c.withAlpha(22)),
        child: Center(
          child: Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(shape: BoxShape.circle, color: c),
            child: Icon(icon ?? (success ? Icons.check_rounded : Icons.close_rounded), color: Colors.white, size: 40),
          ),
        ),
      ),
      const SizedBox(height: 18),
      Text(tr(title), textAlign: TextAlign.center, style: AppText.display(size: 24)),
      if (message != null) ...[
        const SizedBox(height: 6),
        Text(tr(message!), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, height: 1.4)),
      ],
    ]);
  }
}

/// "20 Oct 2026, 10:30 AM"
String dateTimeLabel(DateTime? d) => d == null ? '' : DateFormat('d MMM yyyy, h:mm a').format(d);

/// "Tuesday, 20 Oct 2026"
String longDate(DateTime? d) => d == null ? '' : DateFormat('EEEE, d MMM yyyy').format(d);

/// "02:00 PM – 02:30 PM"
String timeRange(DateTime? a, DateTime? b) => a == null || b == null ? '' : '${DateFormat('hh:mm a').format(a)} – ${DateFormat('hh:mm a').format(b)}';

/// Money with paise when needed: ₹25.00 / ₹1,800
String money2(num v) => v == v.roundToDouble() ? formatMoney(v) : '₹${v.toStringAsFixed(2)}';

/// One tab of [AstroBottomBar].
class AstroNavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int badge;

  const AstroNavItem({required this.icon, required this.activeIcon, required this.label, this.badge = 0});
}

/// Bottom navigation with equal-width tabs and single-line labels that shrink to fit,
/// so long labels ("Consultations") never wrap or push the other tabs out of line.
class AstroBottomBar extends StatelessWidget {
  final List<AstroNavItem> items;
  final int index;
  final ValueChanged<int> onTap;

  const AstroBottomBar({super.key, required this.items, required this.index, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(top: BorderSide(color: AppColors.line)),
        boxShadow: [BoxShadow(color: Colors.black.withAlpha(12), blurRadius: 12, offset: const Offset(0, -2))],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(children: [
            for (var i = 0; i < items.length; i++)
              Expanded(
                child: InkWell(
                  onTap: () {
                    if (i != index) HapticFeedback.selectionClick();
                    onTap(i);
                  },
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      decoration: BoxDecoration(color: i == index ? AppColors.soft : Colors.transparent, borderRadius: BorderRadius.circular(14)),
                      child: AnimatedScale(
                        scale: i == index ? 1.12 : 1,
                        duration: const Duration(milliseconds: 320),
                        curve: Curves.easeOutBack,
                        child: Badge(
                          isLabelVisible: items[i].badge > 0,
                          label: Text('${items[i].badge}'),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 200),
                            child: Icon(i == index ? items[i].activeIcon : items[i].icon,
                                key: ValueKey(i == index), size: 23, color: i == index ? AppColors.orange : AppColors.muted),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          tr(items[i].label),
                          maxLines: 1,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11.5,
                            height: 1.1,
                            fontWeight: i == index ? FontWeight.w600 : FontWeight.w500,
                            color: i == index ? AppColors.orange : AppColors.muted,
                          ),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}
