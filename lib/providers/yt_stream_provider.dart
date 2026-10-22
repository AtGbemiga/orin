import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../models/yt_stream_track.dart';
import '../services/ytmusic_stream_service.dart';

class YtStreamProvider extends ChangeNotifier {
  final YtmusicStreamService _service = YtmusicStreamService();

  List<YtStreamTrack> _results = [];
  YtStreamTrack? _nowPlaying;
  bool _isSearching = false;
  bool _isPlaying = false;
  String? _error;
  Duration _position = Duration.zero;
  Duration? _duration;

  List<YtStreamTrack> get results => List.unmodifiable(_results);
  YtStreamTrack? get nowPlaying => _nowPlaying;
  bool get isSearching => _isSearching;
  bool get isPlaying => _isPlaying;
  String? get error => _error;
  Duration get position => _position;
  Duration? get duration => _duration;

  YtStreamProvider() {
    _service.playerStateStream.listen((state) {
      _isPlaying = state.playing;
      if (state.processingState == ProcessingState.completed) {
        _isPlaying = false;
      }
      notifyListeners();
    });
    _service.positionStream.listen((pos) {
      _position = pos;
      notifyListeners();
    });
    _service.durationStream.listen((d) {
      _duration = d;
      notifyListeners();
    });
  }

  Future<void> search(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      _results = [];
      _error = null;
      notifyListeners();
      return;
    }

    _isSearching = true;
    _error = null;
    notifyListeners();

    try {
      _results = await _service.search(q);
      _error = null;
    } catch (e) {
      _results = [];
      _error = e.toString();
    } finally {
      _isSearching = false;
      notifyListeners();
    }
  }

  Future<void> play(YtStreamTrack track) async {
    _error = null;
    _nowPlaying = track;
    notifyListeners();

    try {
      await _service.playTrack(track);
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  Future<void> togglePlayPause() async {
    if (_nowPlaying == null) return;
    if (_isPlaying) {
      await _service.pause();
    } else {
      await _service.resume();
    }
  }

  Future<void> seek(Duration position) => _service.seek(position);

  Future<void> stop() async {
    await _service.stop();
    _isPlaying = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }
}
