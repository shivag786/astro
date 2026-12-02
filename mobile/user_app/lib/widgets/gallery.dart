import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';

/// Swipeable photo strip with page dots. Tap opens the full-screen viewer (pinch / double-tap to zoom, swipe between photos).
class PhotoGallery extends StatefulWidget {
  final List<String> images;
  final double height;
  final double radius;
  final BoxFit fit;
  final IconData placeholderIcon;
  final EdgeInsets imagePadding;
  final Color? background;
  final List<Widget> overlays;

  const PhotoGallery({
    super.key,
    required this.images,
    this.height = 240,
    this.radius = 18,
    this.fit = BoxFit.cover,
    this.placeholderIcon = Icons.image_outlined,
    this.imagePadding = EdgeInsets.zero,
    this.background,
    this.overlays = const [],
  });

  @override
  State<PhotoGallery> createState() => _PhotoGalleryState();
}

class _PhotoGalleryState extends State<PhotoGallery> {
  final _page = PageController();
  int _i = 0;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final imgs = widget.images;
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: Container(
        height: widget.height,
        color: widget.background,
        child: Stack(children: [
          PageView.builder(
            controller: _page,
            itemCount: imgs.isEmpty ? 1 : imgs.length,
            onPageChanged: (i) => setState(() => _i = i),
            itemBuilder: (_, i) => GestureDetector(
              onTap: imgs.isEmpty ? null : () => showPhotoViewer(context, imgs, initial: i),
              child: Padding(
                padding: widget.imagePadding,
                child: Hero(
                  tag: 'photo-${imgs.isEmpty ? 'none' : imgs[i]}-$i',
                  child: NetImage(imgs.isEmpty ? null : imgs[i],
                      width: double.infinity, height: widget.height, fit: widget.fit, radius: 0, placeholderIcon: widget.placeholderIcon),
                ),
              ),
            ),
          ),
          if (imgs.length > 1) ...[
            Positioned(
              bottom: 10,
              left: 0,
              right: 0,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < imgs.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.all(3),
                    width: i == _i ? 18 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: i == _i ? AppColors.orange : Colors.white.withAlpha(200),
                      borderRadius: BorderRadius.circular(4),
                      boxShadow: [BoxShadow(color: Colors.black.withAlpha(40), blurRadius: 4)],
                    ),
                  ),
              ]),
            ),
            Positioned(
              right: 10,
              top: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: Colors.black.withAlpha(120), borderRadius: BorderRadius.circular(12)),
                child: Text('${_i + 1}/${imgs.length}', style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
          ...widget.overlays,
        ]),
      ),
    );
  }
}

/// Full-screen photo viewer: swipe, pinch / double-tap to zoom, thumbnails.
Future<void> showPhotoViewer(BuildContext context, List<String> images, {int initial = 0}) {
  return Navigator.of(context).push(PageRouteBuilder(
    opaque: false,
    barrierColor: Colors.black,
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (_, __, ___) => _PhotoViewer(images: images, initial: initial),
    transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
  ));
}

class _PhotoViewer extends StatefulWidget {
  final List<String> images;
  final int initial;

  const _PhotoViewer({required this.images, required this.initial});

  @override
  State<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<_PhotoViewer> {
  late final PageController _page = PageController(initialPage: widget.initial);
  late int _i = widget.initial;
  final _zoom = <int, TransformationController>{};
  bool _zoomed = false;

  TransformationController _ctl(int i) => _zoom.putIfAbsent(i, () => TransformationController());

  @override
  void dispose() {
    _page.dispose();
    for (final c in _zoom.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _toggleZoom(int i, TapDownDetails d) {
    final c = _ctl(i);
    if (c.value.getMaxScaleOnAxis() > 1.01) {
      c.value = Matrix4.identity();
      setState(() => _zoomed = false);
    } else {
      final p = d.localPosition;
      c.value = Matrix4.identity()
        ..translateByDouble(-p.dx * 1.5, -p.dy * 1.5, 0, 1)
        ..scaleByDouble(2.5, 2.5, 1, 1);
      setState(() => _zoomed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final imgs = widget.images;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        PageView.builder(
          controller: _page,
          physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
          itemCount: imgs.length,
          onPageChanged: (i) => setState(() {
            _i = i;
            _zoomed = false;
          }),
          itemBuilder: (_, i) {
            TapDownDetails? down;
            return GestureDetector(
              onDoubleTapDown: (d) => down = d,
              onDoubleTap: () => _toggleZoom(i, down!),
              child: InteractiveViewer(
                transformationController: _ctl(i),
                minScale: 1,
                maxScale: 5,
                onInteractionEnd: (_) => setState(() => _zoomed = _ctl(i).value.getMaxScaleOnAxis() > 1.01),
                child: Center(child: Hero(tag: 'photo-${imgs[i]}-$i', child: NetImage(imgs[i], fit: BoxFit.contain, radius: 0))),
              ),
            );
          },
        ),
        SafeArea(
          child: Row(children: [
            IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, color: Colors.white), tooltip: tr('Close')),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Text('${_i + 1} / ${imgs.length}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
            ),
          ]),
        ),
        if (imgs.length > 1)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: SizedBox(
                height: 72,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  itemCount: imgs.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) => GestureDetector(
                    onTap: () => _page.animateToPage(i, duration: const Duration(milliseconds: 300), curve: Curves.easeOut),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 56,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: i == _i ? AppColors.gold : Colors.white24, width: i == _i ? 2 : 1),
                      ),
                      child: Opacity(opacity: i == _i ? 1 : .6, child: NetImage(imgs[i], width: 56, height: 56, radius: 7)),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}
