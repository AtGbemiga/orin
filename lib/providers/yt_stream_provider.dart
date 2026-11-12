import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../models/yt_stream_track.dart';
import '../services/ytmusic_stream_service.dart';

class YtStreamProvider extends ChangeNotifier {
  final YtmusicStreamService _service = YtmusicStreamService();

  List<YtStreamTrack> _results = [];
  String? _playlistTitle;
  YtStreamTrack? _nowPlaying;
  bool _isSearching = false;
  bool _isLoadingPlaylist = false;
  bool _isPlaying = false;
  String? _error;
  Duration _position = Duration.zero;
  Duration? _duration;

  // ---- download state ----
  final Set<String> _downloadingIds = {};
  final Map<String, String> _downloadedUrls = {}; // videoId -> seaweed URL
  bool _isDownloadingPlaylist = false;
  String? _playlistJobId;
  int _playlistTotal = 0;
  int _playlistCompleted = 0;
  int _playlistFailed = 0;
  Timer? _playlistPollTimer;

  // ---- getters: playback ----
  List<YtStreamTrack> get results => List.unmodifiable(_results);
  String? get playlistTitle => _playlistTitle;
  YtStreamTrack? get nowPlaying => _nowPlaying;
  bool get isSearching => _isSearching;
  bool get isLoadingPlaylist => _isLoadingPlaylist;
  bool get isPlaying => _isPlaying;
  String? get error => _error;
  Duration get position => _position;
  Duration? get duration => _duration;

  // ---- getters: downloads ----
  Set<String> get downloadingIds => Set.unmodifiable(_downloadingIds);
  Map<String, String> get downloadedUrls => Map.unmodifiable(_downloadedUrls);
  bool get isDownloadingPlaylist => _isDownloadingPlaylist;
  String? get playlistJobId => _playlistJobId;
  int get playlistTotal => _playlistTotal;
  int get playlistCompleted => _playlistCompleted;
  int get playlistFailed => _playlistFailed;

  bool isDownloading(String videoId) => _downloadingIds.contains(videoId);
  bool isDownloaded(String videoId) => _downloadedUrls.containsKey(videoId);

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
    refreshDownloaded();
  }

  // ---------------------------------------------------------------------------
  // Search
  // ---------------------------------------------------------------------------
  Future<void> search(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      _results = [];
      _playlistTitle = null;
      _error = null;
      notifyListeners();
      return;
    }

    _isSearching = true;
    _error = null;
    notifyListeners();

    try {
      _results = await _service.search(q);
      _playlistTitle = null;
      _error = null;
    } catch (e) {
      _results = [];
      _error = e.toString();
    } finally {
      _isSearching = false;
      notifyListeners();
    }
    refreshDownloaded();
  }

  /// Play a track by its direct SeaweedFS URL.
  /// Used *only* by DownloadsScreen. StreamScreen continues to use [play].
  Future<void> playDownloadedUrl(YtStreamTrack track, String url) async {
    // The URL passed in is now the Flask proxy URL.
    // We just use the standard play method, but we override the playUrl.

    _error = null;
    _nowPlaying = track;
    notifyListeners();

    try {
      // Call the service's playDirectUrl (we'll keep it, but it just plays a URL)
      await _service.playDirectUrl(url);
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  Future<void> refreshDownloaded() async {
    try {
      final items = await _service.fetchDownloaded();
      _downloadedUrls.clear();
      for (final it in items) {
        final vid = it['videoId'] as String?;
        final url = it['url'] as String?;
        if (vid != null && url != null) _downloadedUrls[vid] = url;
      }
      notifyListeners();
    } catch (_) {
      // Silent — server may be temporarily unreachable; UI just won't show ✓ yet.
    }
  }

  // ---------------------------------------------------------------------------
  // Playlist load
  // ---------------------------------------------------------------------------
  Future<void> loadPlaylist(String playlistIdOrUrl) async {
    final raw = playlistIdOrUrl.trim();
    if (raw.isEmpty) {
      _results = [];
      _playlistTitle = null;
      _error = null;
      notifyListeners();
      return;
    }

    _isLoadingPlaylist = true;
    _error = null;
    notifyListeners();

    try {
      final loaded = await _service.loadPlaylist(raw);
      _playlistTitle = loaded.title;
      _results = loaded.tracks;
      _error = null;
    } catch (e) {
      _results = [];
      _playlistTitle = null;
      _error = e.toString();
    } finally {
      _isLoadingPlaylist = false;
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------------------
  // Playback
  // ---------------------------------------------------------------------------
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

  // ---------------------------------------------------------------------------
  // Downloads — single track
  // ---------------------------------------------------------------------------
  Future<void> downloadTrack(YtStreamTrack track) async {
    if (_downloadingIds.contains(track.videoId)) return;
    if (_downloadedUrls.containsKey(track.videoId)) return;

    _downloadingIds.add(track.videoId);
    _error = null;
    notifyListeners();

    try {
      final result = await _service.downloadTrack(track);
      final url = result['url'] as String?;
      if (url == null || url.isEmpty) {
        throw Exception('Server returned no URL');
      }
      _downloadedUrls[track.videoId] = url;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      rethrow;
    } finally {
      _downloadingIds.remove(track.videoId);
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------------------
  // Downloads — entire playlist (bulk job + polling)
  // ---------------------------------------------------------------------------
  Future<void> downloadPlaylist(List<YtStreamTrack> tracks) async {
    if (_isDownloadingPlaylist || tracks.isEmpty) return;

    _isDownloadingPlaylist = true;
    _playlistTotal = tracks.length;
    _playlistCompleted = 0;
    _playlistFailed = 0;
    _playlistJobId = null;
    _error = null;
    notifyListeners();

    try {
      final jobId = await _service.startPlaylistDownload(tracks);
      _playlistJobId = jobId;
      notifyListeners();

      final completer = Completer<void>();
      _playlistPollTimer?.cancel();
      _playlistPollTimer =
          Timer.periodic(const Duration(seconds: 2), (timer) async {
        try {
          final s = await _service.playlistDownloadStatus(jobId);

          _playlistTotal = (s['total'] as num?)?.toInt() ?? _playlistTotal;
          _playlistCompleted =
              (s['completed'] as num?)?.toInt() ?? _playlistCompleted;
          _playlistFailed = (s['failed'] as num?)?.toInt() ?? _playlistFailed;

          // Mark individual successes so per-tile icons update.
          final items = (s['items'] as List?) ?? const [];
          for (final it in items) {
            if (it is Map && it['ok'] == true && it['videoId'] != null) {
              final vid = it['videoId'] as String;
              final url = it['url'] as String?;
              if (url != null && url.isNotEmpty) {
                _downloadedUrls[vid] = url;
              }
            }
          }
          notifyListeners();

          if (s['status'] == 'done' || s['status'] == 'failed') {
            timer.cancel();
            _isDownloadingPlaylist = false;
            _playlistJobId = null;
            notifyListeners();
            if (!completer.isCompleted) completer.complete();
          }
        } catch (e) {
          timer.cancel();
          _isDownloadingPlaylist = false;
          _playlistJobId = null;
          _error = e.toString();
          notifyListeners();
          if (!completer.isCompleted) completer.completeError(e);
        }
      });

      await completer.future;
    } catch (e) {
      _playlistPollTimer?.cancel();
      _playlistPollTimer = null;
      _isDownloadingPlaylist = false;
      _playlistJobId = null;
      _error = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  @override
  void dispose() {
    _playlistPollTimer?.cancel();
    _service.dispose();
    super.dispose();
  }
}
