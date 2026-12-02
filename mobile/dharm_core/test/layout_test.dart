// Layout checks: the shared UI kit must not overflow on small and large phones, with big system text.
// Run: flutter test   (inside mobile/dharm_core)
import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const sizes = <String, Size>{
  'small 320×568': Size(320, 568),
  'common 360×780': Size(360, 780),
  'large 412×915': Size(412, 915),
  'tablet 800×1280': Size(800, 1280),
};

Future<void> pumpAt(WidgetTester t, Size size, Widget child, {double textScale = 1.3}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    theme: buildTheme(),
    builder: scaledText,
    home: MediaQuery(
      data: MediaQueryData(size: size, textScaler: TextScaler.linear(textScale)),
      child: Scaffold(body: child),
    ),
  ));
  await t.pump(const Duration(milliseconds: 600));
}

void main() {
  for (final e in sizes.entries) {
    group(e.key, () {
      testWidgets('page header + search bar + buttons', (t) async {
        await pumpAt(
          t,
          e.value,
          ListView(children: [
            const AstroHeader(title: 'Talk to Verified', titleAccent: 'Astrologers', subtitle: 'Get guidance for love, career, health, finance and more today.'),
            const Padding(padding: EdgeInsets.all(16), child: TypingSearchBar(hints: ['Love astrologer', 'Kundli matching'])),
            Padding(padding: const EdgeInsets.all(16), child: GradientButton('Book a consultation with a verified astrologer now', icon: Icons.call, onPressed: () {})),
            const Padding(padding: EdgeInsets.all(16), child: NoteBox(icon: Icons.info_outline, text: 'Payments are protected. Refunds go back to your wallet within minutes.')),
          ]),
        );
        expect(t.takeException(), isNull);
      });

      testWidgets('service tiles and categories', (t) async {
        await pumpAt(
          t,
          e.value,
          ListView(children: [
            Row(children: [
              for (final l in ['Audio Call Consultation', 'Chat Consultation', 'Book Appointment', 'Kundli & Reports'])
                Expanded(child: Padding(padding: const EdgeInsets.all(4), child: FeatureTile(icon: Icons.call, label: l, color: Colors.orange, onTap: () {}))),
            ]),
            Row(children: [
              for (final l in ['Love & Relationship', 'Career & Job', 'Health', 'Marriage & Family', 'Finance & Wealth', 'Numerology', 'More'])
                Expanded(child: CircleCategory(icon: Icons.favorite_border, label: l, color: Colors.red, onTap: () {})),
            ]),
            const SizedBox(height: 300, child: SkeletonList()),
          ]),
        );
        expect(t.takeException(), isNull);
      });

      testWidgets('empty / error states and bottom bar', (t) async {
        await pumpAt(
          t,
          e.value,
          Column(children: [
            const Expanded(child: ErrorView(message: 'No internet connection. Please check your network and try again.')),
            const Expanded(child: EmptyView(icon: Icons.history, title: 'No consultations yet', subtitle: 'Your chats and calls with astrologers will appear here.')),
            AstroBottomBar(index: 2, onTap: (_) {}, items: const [
              AstroNavItem(icon: Icons.home_outlined, activeIcon: Icons.home, label: 'Home'),
              AstroNavItem(icon: Icons.person_search_outlined, activeIcon: Icons.person_search, label: 'Astrologers'),
              AstroNavItem(icon: Icons.forum_outlined, activeIcon: Icons.forum, label: 'Consultations', badge: 12),
              AstroNavItem(icon: Icons.storefront_outlined, activeIcon: Icons.storefront, label: 'Store'),
              AstroNavItem(icon: Icons.person_outline, activeIcon: Icons.person, label: 'Profile'),
            ]),
          ]),
        );
        expect(t.takeException(), isNull);
      });
    });
  }

  testWidgets('poll timer stops and restarts with the app lifecycle', (t) async {
    var ticks = 0;
    late PollTimer timer;
    await t.pumpWidget(const SizedBox());
    timer = PollTimer(const Duration(seconds: 1), () => ticks++);
    await t.pump(const Duration(milliseconds: 2100));
    expect(ticks, 2);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    expect(timer.active, isFalse);
    await t.pump(const Duration(seconds: 5));
    expect(ticks, 2, reason: 'no polling in the background');
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(ticks, 3, reason: 'one catch-up tick on return');
    expect(timer.active, isTrue);
    timer.dispose();
  });
}
