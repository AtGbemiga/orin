import 'dart:math';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import '../models/yt_stream_track.dart';

enum RepeatMode { off, all, one }

class LocalPlayerProvider extends ChangeNotifier {
  final AudioPlayer _player = AudioPlayer();

  List<YtStreamTrack> _baseQueue = [];
  List<YtStreamTrack> _activeQueue = [];
  int _currentIndex = -1;

  bool _isShuffleEnabled = false;
  RepeatMode _repeatMode = RepeatMode.off;

  LocalPlayerProvider() {
    _player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        _handleTrackCompletion();
      }
      notifyListeners();
    });

    _player.positionStream.listen((_) => notifyListeners());
    _player.durationStream.listen((_) => notifyListeners());
  }

  bool get isShuffleEnabled => _isShuffleEnabled;
  RepeatMode get repeatMode => _repeatMode;
  bool get isPlaying => _player.playing;
  Duration get position => _player.position;
  Duration get duration => _player.duration ?? Duration.zero;

  YtStreamTrack? get currentTrack {
    if (_currentIndex < 0 || _currentIndex >= _activeQueue.length) return null;
    return _activeQueue[_currentIndex];
  }

  void _handleTrackCompletion() {
    if (_repeatMode == RepeatMode.one) {
      _player.seek(Duration.zero);
      _player.play();
    } else {
      next();
    }
  }

  Future<void> playQueue(List<YtStreamTrack> tracks, int startIndex) async {
    _baseQueue = List.from(tracks);
    _activeQueue = List.from(tracks);

    final tappedSong = tracks[startIndex];

    if (_isShuffleEnabled) {
      _activeQueue.shuffle(Random());
      _activeQueue.remove(tappedSong);
      _activeQueue.insert(0, tappedSong);
      _currentIndex = 0;
    } else {
      _currentIndex = startIndex;
    }

    await _loadAndPlayCurrent();
  }

  Future<void> _loadAndPlayCurrent() async {
    final track = currentTrack;
    if (track == null || track.playUrl.isEmpty) return;

    try {
      notifyListeners();
      final fileUri = Uri.file(track.playUrl).toString();
      await _player.setUrl(fileUri);
      await _player.play();
    } catch (e) {
      debugPrint('Failed to play local file: $e');
    }
  }

  Future<void> togglePlayPause() async {
    if (_player.playing) {
      await _player.pause();
    } else {
      await _player.play();
    }
  }

  Future<void> next() async {
    if (_activeQueue.isEmpty) return;

    if (_currentIndex < _activeQueue.length - 1) {
      _currentIndex++;
      await _loadAndPlayCurrent();
    } else {
      if (_repeatMode == RepeatMode.all) {
        if (_isShuffleEnabled) {
          _activeQueue.shuffle(Random());
        }
        _currentIndex = 0;
        await _loadAndPlayCurrent();
      } else {
        await _player.pause();
        await _player.seek(Duration.zero);
        _currentIndex = 0;
        notifyListeners();
      }
    }
  }

  Future<void> previous() async {
    if (_player.position.inSeconds > 3) {
      await _player.seek(Duration.zero);
      return;
    }

    if (_currentIndex > 0) {
      _currentIndex--;
      await _loadAndPlayCurrent();
    } else {
      await _player.seek(Duration.zero);
    }
  }

  Future<void> seek(Duration position) => _player.seek(position);

  void toggleShuffle() {
    _isShuffleEnabled = !_isShuffleEnabled;
    final current = currentTrack;

    if (_isShuffleEnabled) {
      _activeQueue = List.from(_baseQueue);
      _activeQueue.shuffle(Random());
      if (current != null) {
        _currentIndex = _activeQueue.indexOf(current);
      }
    } else {
      _activeQueue = List.from(_baseQueue);
      if (current != null) {
        _currentIndex = _activeQueue.indexOf(current);
      }
    }

    notifyListeners();
    // Notice NO _loadAndPlayCurrent() call here.
  }

  void cycleRepeatMode() {
    if (_repeatMode == RepeatMode.off) {
      _repeatMode = RepeatMode.all;
    } else if (_repeatMode == RepeatMode.all) {
      _repeatMode = RepeatMode.one;
    } else {
      _repeatMode = RepeatMode.off;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }
}
