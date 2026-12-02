import 'dart:async';

import 'package:dharm_core/dharm_core.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

/// App-wide player for mantras and bhajans (keeps playing while browsing).
class AudioController extends ChangeNotifier {
  final AudioPlayer _player = AudioPlayer();
  List<Map<String, dynamic>> _queue = [];
  int _index = -1;
  bool loading = false;
  String? error;
  Duration position = Duration.zero;
  Duration duration = Duration.zero;
  final List<StreamSubscription> _subs = [];

  AudioController() {
    _subs.add(_player.playerStateStream.listen((s) {
      if (s.processingState == ProcessingState.completed) next();
      notifyListeners();
    }));
    _subs.add(_player.positionStream.listen((p) {
      position = p;
      notifyListeners();
    }));
    _subs.add(_player.durationStream.listen((d) {
      duration = d ?? Duration.zero;
      notifyListeners();
    }));
  }

  Map<String, dynamic>? get current => _index >= 0 && _index < _queue.length ? _queue[_index] : null;
  bool get playing => _player.playing;
  List<Map<String, dynamic>> get queue => _queue;
  int get index => _index;
  bool get hasNext => _index + 1 < _queue.length;

  /// Plays the current track again and again (for mantra jaap).
  bool repeatOne = false;

  Future<void> toggleRepeat() async {
    repeatOne = !repeatOne;
    await _player.setLoopMode(repeatOne ? LoopMode.one : LoopMode.off);
    notifyListeners();
  }

  bool isCurrent(int id) => current != null && asInt(current!['id']) == id;

  Future<void> playList(List<Map<String, dynamic>> tracks, int index) async {
    _queue = tracks;
    await _playIndex(index);
  }

  Future<void> _playIndex(int index) async {
    if (index < 0 || index >= _queue.length) return;
    _index = index;
    loading = true;
    error = null;
    position = Duration.zero;
    notifyListeners();
    final track = _queue[index];
    try {
      await _player.setUrl(imageUrl(track['audio']?.toString()));
      loading = false;
      notifyListeners();
      _player.play();
      Api.post('/app/media/${track['id']}/play').catchError((_) => null);
    } catch (e) {
      loading = false;
      error = 'Could not play this track';
      notifyListeners();
    }
  }

  Future<void> toggle() async {
    if (current == null) return;
    if (_player.playing) {
      await _player.pause();
    } else {
      await _player.play();
    }
    notifyListeners();
  }

  Future<void> next() async {
    if (_index + 1 < _queue.length) await _playIndex(_index + 1);
  }

  Future<void> previous() async {
    if (position.inSeconds > 3) {
      await _player.seek(Duration.zero);
    } else if (_index > 0) {
      await _playIndex(_index - 1);
    }
  }

  Future<void> seek(Duration d) => _player.seek(d);

  Future<void> stop() async {
    await _player.stop();
    _index = -1;
    notifyListeners();
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _player.dispose();
    super.dispose();
  }
}
