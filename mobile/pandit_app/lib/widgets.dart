import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/material.dart';

import 'navigation.dart';

Future<T?> push<T>(BuildContext context, Widget page) => Navigator.push<T>(context, MaterialPageRoute(builder: (_) => page));

/// Night header + scrolling content + optional sticky bottom action.
class PanditPage extends StatelessWidget {
  final String title;
  final String? titleAccent;
  final String? subtitle;
  final List<Widget> actions;
  final List<Widget> content;
  final Widget? bottom;
  final Future<void> Function()? onRefresh;
  final bool showBack;
  final Widget? headerChild;

  const PanditPage({
    super.key,
    required this.title,
    this.titleAccent,
    this.subtitle,
    this.actions = const [],
    required this.content,
    this.bottom,
    this.onRefresh,
    this.showBack = true,
    this.headerChild,
  });

  @override
  Widget build(BuildContext context) {
    final list = ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      AstroHeader(title: title, titleAccent: titleAccent, subtitle: subtitle, actions: actions, showBack: showBack, compact: true, child: headerChild),
      ...content,
    ]);
    return Scaffold(
      body: onRefresh == null ? list : RefreshIndicator(onRefresh: onRefresh!, child: list),
      bottomNavigationBar: bottom == null ? null : SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 10), child: bottom)),
    );
  }
}

/// Loads JSON once with loading / error states.
class Loader extends StatefulWidget {
  final Future<dynamic> Function() load;
  final Widget Function(BuildContext context, Map<String, dynamic> data, Future<void> Function() reload) builder;

  const Loader({super.key, required this.load, required this.builder});

  @override
  State<Loader> createState() => _LoaderState();
}

class _LoaderState extends State<Loader> {
  Map<String, dynamic>? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    try {
      final r = asMap(await widget.load());
      if (mounted) {
        setState(() {
          _data = r;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_data == null) {
      return Scaffold(
        body: Column(children: [
          const AstroHeader(),
          Expanded(
            child: _error == null
                ? const SkeletonList()
                : EmptyView(
                    icon: Icons.wifi_off,
                    title: 'Could not load',
                    subtitle: _error,
                    action: SizedBox(width: 160, child: OutlinedButton(onPressed: _reload, child: Text(tr('Try again'))))),
          ),
        ]),
      );
    }
    return widget.builder(context, _data!, _reload);
  }
}

/// Multi-select chips (skills, languages).
class ChipPicker extends StatelessWidget {
  final List<String> options;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;

  const ChipPicker({super.key, required this.options, required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Wrap(spacing: 6, runSpacing: 6, children: [
      for (final o in {...options, ...selected})
        FilterChip(
          label: Text(tr(o), style: const TextStyle(fontSize: 12.5)),
          selected: selected.contains(o),
          selectedColor: AppColors.soft,
          checkmarkColor: AppColors.orange,
          onSelected: (on) => onChanged(on ? {...selected, o} : ({...selected}..remove(o))),
        ),
    ]);
  }
}

/// Opens a page on the root navigator (used from polling callbacks).
void pushRoot(Widget page) => navigatorKey.currentState?.push(MaterialPageRoute(builder: (_) => page));
