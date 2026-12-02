import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'api.dart';
import 'i18n.dart';
import 'motion.dart';
import 'theme.dart';

void showSnack(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), backgroundColor: error ? AppColors.danger : AppColors.brown));
}

/// Network image with a warm gradient placeholder (used everywhere for temples, poojas, banners...).
class NetImage extends StatelessWidget {
  final String? path;
  final double? width;
  final double? height;
  final double radius;
  final BoxFit fit;
  final IconData placeholderIcon;

  const NetImage(this.path, {super.key, this.width, this.height, this.radius = 14, this.fit = BoxFit.cover, this.placeholderIcon = Icons.temple_hindu});

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(gradient: AppColors.sunsetGradient),
      alignment: Alignment.center,
      child: Icon(placeholderIcon, color: Colors.white.withAlpha(200), size: ((height ?? 80) * .35).clamp(18, 60).toDouble()),
    );
    final url = imageUrl(path);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: url.isEmpty
          ? fallback
          : CachedNetworkImage(
              imageUrl: url,
              width: width,
              height: height,
              fit: fit,
              // Decode at the size shown (not the full photo): far less memory on long lists.
              memCacheWidth: width != null && width!.isFinite ? (width! * MediaQuery.devicePixelRatioOf(context)).round() : null,
              placeholder: (_, __) => fallback,
              errorWidget: (_, __, ___) => fallback,
            ),
    );
  }
}

/// Round avatar with photo (or initial) and optional online dot.
class Avatar extends StatelessWidget {
  final String? photo;
  final String name;
  final double size;
  final bool? online;
  final Color borderColor;

  const Avatar({super.key, this.photo, required this.name, this.size = 52, this.online, this.borderColor = Colors.white});

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isNotEmpty ? name.trim().characters.first.toUpperCase() : '?';
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(gradient: AppColors.heroGradient, shape: BoxShape.circle),
      child: Text(initial, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: size * .4)),
    );
    final url = imageUrl(photo);
    final image = url.isEmpty
        ? fallback
        : ClipOval(
            child: CachedNetworkImage(
              imageUrl: url,
              width: size,
              height: size,
              fit: BoxFit.cover,
              memCacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
              placeholder: (_, __) => fallback,
              errorWidget: (_, __, ___) => fallback,
            ),
          );
    return SizedBox(
      width: size,
      height: size,
      child: Stack(clipBehavior: Clip.none, children: [
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: online == true ? AppColors.online : borderColor, width: 2),
          ),
          child: image,
        ),
        if (online != null)
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: size * .26,
              height: size * .26,
              decoration: BoxDecoration(
                color: online! ? AppColors.online : Colors.grey.shade400,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Overlapping avatars of followers / members.
class AvatarStack extends StatelessWidget {
  final List<String> names;
  final double size;
  final int? extraCount;

  const AvatarStack({super.key, required this.names, this.size = 26, this.extraCount});

  @override
  Widget build(BuildContext context) {
    final shown = names.take(5).toList();
    final width = shown.isEmpty ? 0.0 : size + (shown.length - 1) * size * .65 + (extraCount != null && extraCount! > 0 ? size * .9 : 0);
    return SizedBox(
      height: size,
      width: width,
      child: Stack(children: [
        for (var i = 0; i < shown.length; i++) Positioned(left: i * size * .65, child: Avatar(name: shown[i], size: size)),
        if (extraCount != null && extraCount! > 0)
          Positioned(
            left: shown.length * size * .65,
            child: Container(
              height: size,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(size)),
              child: Text('+$extraCount', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.saffronDark)),
            ),
          ),
      ]),
    );
  }
}

class Tag extends StatelessWidget {
  final String text;
  final Color? color; // default: dark brand primary
  final IconData? icon;
  final bool solid;

  const Tag(this.text, {super.key, this.color, this.icon, this.solid = false});

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? AppColors.saffronDark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: solid ? color : color.withAlpha(26), borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 12, color: solid ? Colors.white : color), const SizedBox(width: 4)],
        Text(tr(text), style: TextStyle(color: solid ? Colors.white : color, fontSize: 11.5, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

class LiveBadge extends StatelessWidget {
  final int? viewers;

  const LiveBadge({super.key, this.viewers});

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: AppColors.live, borderRadius: BorderRadius.circular(6)),
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.circle, size: 7, color: Colors.white),
          SizedBox(width: 4),
          Text('LIVE', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: .6)),
        ]),
      ),
      if (viewers != null) ...[
        const SizedBox(width: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(color: Colors.black.withAlpha(110), borderRadius: BorderRadius.circular(6)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.visibility, size: 12, color: Colors.white),
            const SizedBox(width: 3),
            Text('$viewers', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
          ]),
        ),
      ],
    ]);
  }
}

class RatingStars extends StatelessWidget {
  final double rating;
  final double size;

  const RatingStars(this.rating, {super.key, this.size = 14});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        final icon = rating >= i + 1 ? Icons.star_rounded : (rating > i ? Icons.star_half_rounded : Icons.star_outline_rounded);
        return Icon(icon, size: size, color: const Color(0xFFFFB300));
      }),
    );
  }
}

class EmptyView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;

  const EmptyView({super.key, required this.icon, required this.title, this.subtitle, this.action});

  @override
  Widget build(BuildContext context) {
    // A load error passed in as an empty state gets the friendly error look.
    if (title == 'Could not load') return ErrorView(message: subtitle, action: action);
    return StatusView(icon: icon, color: AppColors.saffron, title: title, subtitle: subtitle, action: action);
  }
}

/// Loading / error wrapper for simple "load once" screens.
class AsyncBody extends StatelessWidget {
  final bool loading;
  final String? error;
  final VoidCallback onRetry;
  final Widget Function() builder;

  const AsyncBody({super.key, required this.loading, required this.error, required this.onRetry, required this.builder});

  @override
  Widget build(BuildContext context) {
    if (error != null) return ErrorView(message: error, onRetry: onRetry);
    if (loading) return const SkeletonList();
    return builder();
  }
}

class SectionCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color color;

  const SectionCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color = Colors.white});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
        boxShadow: AppColors.softShadow,
      ),
      child: child,
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onViewAll;
  final String viewAllText;

  const SectionHeader(this.title, {super.key, this.onViewAll, this.viewAllText = 'View All'});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 8, 10),
      child: Row(children: [
        Expanded(child: Text(tr(title), style: AppText.sectionTitle)),
        if (onViewAll != null)
          TextButton(onPressed: onViewAll, child: Text(tr(viewAllText), style: TextStyle(color: AppColors.saffronDark, fontWeight: FontWeight.w600))),
      ]),
    );
  }
}

/// Round icon tile used on home "categories" row.
class IconTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color; // default: brand primary

  const IconTile({super.key, required this.icon, required this.label, required this.onTap, this.color});

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? AppColors.saffron;
    return Pressable(
        child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: [color.withAlpha(40), color.withAlpha(16)]),
              border: Border.all(color: color.withAlpha(60)),
            ),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(height: 6),
          Text(tr(label),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: AppColors.ink)),
        ]),
      ),
    ));
  }
}

/// "10:42 AM" for today, "Yesterday", or "12 Oct".
String shortTime(DateTime? d) {
  if (d == null) return '';
  final now = DateTime.now();
  if (d.year == now.year && d.month == now.month && d.day == now.day) return DateFormat('h:mm a').format(d);
  final y = now.subtract(const Duration(days: 1));
  if (d.year == y.year && d.month == y.month && d.day == y.day) return 'Yesterday';
  return DateFormat('d MMM').format(d);
}

String fullDate(DateTime? d) => d == null ? '' : DateFormat('d MMM yyyy, h:mm a').format(d);

String timeAgo(DateTime? d) {
  if (d == null) return '';
  final s = DateTime.now().difference(d).inSeconds;
  if (s < 60) return 'just now';
  if (s < 3600) return '${s ~/ 60}m ago';
  if (s < 86400) return '${s ~/ 3600}h ago';
  if (s < 604800) return '${s ~/ 86400}d ago';
  return DateFormat('d MMM').format(d);
}
