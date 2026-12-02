import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';

import '../actions.dart';

/// Home banners from Admin → Home Banners: auto-advancing slides with title, subtitle and a button.
class BannerCarousel extends StatefulWidget {
  final List<Map<String, dynamic>> banners;
  final double height;

  const BannerCarousel({super.key, required this.banners, this.height = 160});

  @override
  State<BannerCarousel> createState() => _BannerCarouselState();
}

class _BannerCarouselState extends State<BannerCarousel> {
  final _page = PageController();
  int _i = 0;
  PollTimer? _auto;

  @override
  void initState() {
    super.initState();
    if (widget.banners.length > 1) {
      _auto = PollTimer(const Duration(seconds: 5), () {
        if (!mounted || !_page.hasClients) return;
        _page.animateToPage((_i + 1) % widget.banners.length, duration: const Duration(milliseconds: 500), curve: Curves.easeOutCubic);
      });
    }
  }

  @override
  void dispose() {
    _auto?.dispose();
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final list = widget.banners;
    return Column(children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: SizedBox(
          height: widget.height,
          child: PageView.builder(
            controller: _page,
            itemCount: list.length,
            onPageChanged: (i) => setState(() => _i = i),
            itemBuilder: (_, i) {
              final b = list[i];
              final hasText = (b['title'] ?? '').toString().isNotEmpty;
              return GestureDetector(
                onTap: () => openBanner(context, b),
                child: Stack(fit: StackFit.expand, children: [
                  NetImage(b['image']?.toString(), radius: 0, placeholderIcon: Icons.auto_awesome),
                  if (hasText)
                    const DecoratedBox(
                        decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xE60B0D2C), Color(0x990B0D2C), Color(0x000B0D2C)], stops: [0, .55, 1]))),
                  if (hasText)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                        SizedBox(
                          width: 220,
                          child: Text(b['title'].toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.display(size: 21, color: Colors.white)),
                        ),
                        if ((b['subtitle'] ?? '').toString().isNotEmpty)
                          SizedBox(
                            width: 210,
                            child:
                                Text(b['subtitle'].toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                          ),
                        if (b['link_type'] != null && b['link_type'] != 'none') ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                            decoration: BoxDecoration(color: AppColors.gold, borderRadius: BorderRadius.circular(10)),
                            child: Text('${b['button_text'] ?? tr('View Now')} →', style: TextStyle(color: AppColors.night, fontWeight: FontWeight.w700, fontSize: 12.5)),
                          ),
                        ],
                      ]),
                    ),
                ]),
              );
            },
          ),
        ),
      ),
      if (list.length > 1)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < list.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _i ? 18 : 7,
                height: 7,
                decoration: BoxDecoration(color: i == _i ? AppColors.orange : AppColors.line, borderRadius: BorderRadius.circular(4)),
              ),
          ]),
        ),
    ]);
  }
}
