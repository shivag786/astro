import 'dart:async';

import 'package:flutter/widgets.dart';

/// Periodic work (polling) that stops while the app is in the background — saving battery and data —
/// and runs once straight away when the app comes back.
class PollTimer {
  final Duration every;
  final VoidCallback tick;
  Timer? _t;
  late final AppLifecycleListener _life;
  bool _disposed = false;

  PollTimer(this.every, this.tick) {
    _start();
    _life = AppLifecycleListener(onHide: _stop, onPause: _stop, onShow: _resume, onResume: _resume);
  }

  bool get active => _t != null;

  void _start() {
    _t?.cancel();
    _t = Timer.periodic(every, (_) => tick());
  }

  void _stop() {
    _t?.cancel();
    _t = null;
  }

  void _resume() {
    if (_disposed || _t != null) return;
    tick();
    _start();
  }

  void dispose() {
    _disposed = true;
    _stop();
    _life.dispose();
  }
}
