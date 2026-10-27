// lib/providers/music_provider.dart
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import '../models/music_model.dart';
import '../services/csv_service.dart';
import '../services/yt_service.dart';

enum PlayerRepeatMode { off, all, one }

class MusicProvider extends ChangeNotifier {
  final CsvService _csvService = CsvService();
  final YoutubeService _youtubeService = YoutubeService();

  List<Music> _musicList = [];
  List<Music> _filteredMusicList = [];
  Music? _currentMusic;
  bool _isLoading = false;
  bool _isDownloading = false;
  bool _isPlaying = false;
  String _searchQuery = '';
  String _currentFilter = 'Gbogbo';
  String _downloadStatus = '';
  double _downloadProgress = 0.0;
  String? _downloadingKey;

  // ── Repeat / Shuffle / Volume ──────────────────────────────────────
  PlayerRepeatMode _repeatMode = PlayerRepeatMode.off;
  bool _shuffleOn = false;
  double _volume = 1.0; // The "remembered" volume (never 0).
  double _lastNonZeroVolume = 1.0;
  bool _isMuted = false;
  bool _playDownloadedOnly = false;

  /// When shuffle is on, this is the order we walk instead of _queue.
  /// Rebuilt whenever the queue changes meaningfully.
  List<Music> _shuffledQueue = [];
  final Random _rng = Random();

  StreamSubscription<ProcessingState>? _stateSub;

  MusicProvider() {
    _stateSub = _youtubeService.processingStateStream.listen((state) {
      if (state == ProcessingState.completed) {
        _onTrackCompleted();
      }
    });
  }

  // ──────────────────────────────────────────────────────────────────
  // GETTERS
  // ──────────────────────────────────────────────────────────────────

  List<Music> get musicList => _filteredMusicList;
  List<Music> get allMusic => _musicList;
  Music? get currentMusic => _currentMusic;
  bool get isLoading => _isLoading;
  bool get isDownloading => _isDownloading;
  bool get isPlaying => _isPlaying;
  String get searchQuery => _searchQuery;
  String get currentFilter => _currentFilter;
  String get downloadStatus => _downloadStatus;
  double get downloadProgress => _downloadProgress;

  PlayerRepeatMode get repeatMode => _repeatMode;
  bool get shuffleOn => _shuffleOn;
  bool get isMuted => _isMuted;
  double get volume => _isMuted ? 0.0 : _volume;

  Stream<Duration> get positionStream => _youtubeService.positionStream;
  Stream<Duration?> get durationStream => _youtubeService.durationStream;

  Duration get currentPosition => _youtubeService.currentPosition;
  Duration? get totalDuration => _youtubeService.totalDuration;

  // ──────────────────────────────────────────────────────────────────
  // HELPERS
  // ──────────────────────────────────────────────────────────────────

  int _indexOfMusic(Music music) => _musicList.indexWhere(
        (m) => m.title == music.title && m.artist == music.artist,
      );

  String _musicKey(Music music) => '${music.title}|${music.artist}';

  bool isMusicDownloading(Music music) =>
      _isDownloading && _downloadingKey == _musicKey(music);

  /// The visible queue (what the user is browsing).
  List<Music> get _queue => _filteredMusicList;

  /// The queue we actually walk for next/previous. Depends on shuffle.
  List<Music> get _playQueue =>
      _shuffleOn && _shuffledQueue.isNotEmpty ? _shuffledQueue : _queue;

  int get _currentQueueIndex {
    final cur = _currentMusic;
    if (cur == null) return -1;
    return _playQueue.indexWhere(
      (m) => m.title == cur.title && m.artist == cur.artist,
    );
  }

  // ──────────────────────────────────────────────────────────────────
  // LOADING / SAVING
  // ──────────────────────────────────────────────────────────────────

  Future<void> loadMusic() async {
    _isLoading = true;
    notifyListeners();

    try {
      _musicList = await _csvService.loadMusicFromCsv();
      _applyFilters();
    } catch (e) {
      print('Error loading music: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> saveMusic() async {
    await _csvService.saveMusicToCsv(_musicList);
  }

  // ──────────────────────────────────────────────────────────────────
  // SEARCH / FILTER
  // ──────────────────────────────────────────────────────────────────

  void searchMusic(String query) {
    _searchQuery = query;
    _applyFilters();
    notifyListeners();
  }

  void filterByGenre(String genre) {
    _currentFilter = genre;
    _applyFilters();
    notifyListeners();
  }

  void _applyFilters() {
    _filteredMusicList = _musicList.where((music) {
      final matchesSearch = _searchQuery.isEmpty ||
          music.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          music.artist.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          music.album.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          music.genre.toLowerCase().contains(_searchQuery.toLowerCase());

      final matchesGenre =
          _currentFilter == 'Gbogbo' || music.genre == _currentFilter;

      return matchesSearch && matchesGenre;
    }).toList();

    _filteredMusicList.sort((a, b) => a.title.compareTo(b.title));

    // If shuffle is on, the shuffled order is now stale. Rebuild it,
    // keeping the currently-playing track at position 0 so "next"
    // still makes sense.
    if (_shuffleOn) {
      _rebuildShuffledQueue();
    }
  }

  List<String> get genres {
    final genreSet = <String>{};
    for (final music in _musicList) {
      if (music.genre.isNotEmpty) genreSet.add(music.genre);
    }
    return ['Gbogbo', ...genreSet.toList()..sort()];
  }

  // ──────────────────────────────────────────────────────────────────
  // REPEAT / SHUFFLE
  // ──────────────────────────────────────────────────────────────────

  void cycleRepeatMode() {
    switch (_repeatMode) {
      case PlayerRepeatMode.off:
        _repeatMode = PlayerRepeatMode.all;
        break;
      case PlayerRepeatMode.all:
        _repeatMode = PlayerRepeatMode.one;
        break;
      case PlayerRepeatMode.one:
        _repeatMode = PlayerRepeatMode.off;
        break;
    }
    notifyListeners();
  }

  void toggleShuffle() {
    _shuffleOn = !_shuffleOn;
    if (_shuffleOn) {
      _rebuildShuffledQueue();
    } else {
      _shuffledQueue = [];
    }
    notifyListeners();
  }

  /// Rebuilds the shuffled walk order. Keeps the currently-playing
  /// track at index 0 so that pressing "next" continues from here
  /// rather than jumping somewhere random.
  void _rebuildShuffledQueue() {
    final current = _currentMusic;
    final base = List<Music>.from(_filteredMusicList);

    Music? head;
    if (current != null) {
      final idx = base.indexWhere(
        (m) => m.title == current.title && m.artist == current.artist,
      );
      if (idx != -1) head = base.removeAt(idx);
    }

    base.shuffle(_rng);

    _shuffledQueue = [
      if (head != null) head,
      ...base,
    ];
  }

  // ──────────────────────────────────────────────────────────────────
  // VOLUME / MUTE
  // ──────────────────────────────────────────────────────────────────

  Future<void> setVolume(double v) async {
    _volume = v.clamp(0.0, 1.0);
    if (_volume > 0) {
      _lastNonZeroVolume = _volume;
      _isMuted = false;
    } else {
      _isMuted = true;
    }
    await _youtubeService.setVolume(_volume);
    notifyListeners();
  }

  Future<void> toggleMute() async {
    if (_isMuted) {
      _isMuted = false;
      _volume = _lastNonZeroVolume;
    } else {
      if (_volume > 0) _lastNonZeroVolume = _volume;
      _isMuted = true;
      _volume = 0.0;
    }
    await _youtubeService.setVolume(_isMuted ? 0.0 : _volume);
    notifyListeners();
  }

  // ──────────────────────────────────────────────────────────────────
  // DOWNLOAD — SINGLE
  // ──────────────────────────────────────────────────────────────────

  Future<void> downloadMusic(Music music) async {
    _isDownloading = true;
    _downloadingKey = _musicKey(music);
    _downloadProgress = 0.0;
    _downloadStatus = 'Starting download for ${music.title}...';
    notifyListeners();

    try {
      final downloaded = await _youtubeService.downloadMusic(
        music,
        onStatus: (status) {
          _downloadStatus = status;
          notifyListeners();
        },
        onProgress: (progress) {
          _downloadProgress = progress;
          notifyListeners();
        },
      );

      final index = _indexOfMusic(music);
      if (index != -1) {
        _musicList[index] = downloaded;
        await saveMusic();
        _applyFilters();
        _downloadStatus = 'Ṣe igbasilẹ: ${music.title}';
        _downloadProgress = 1.0;
      }
    } catch (e) {
      _downloadStatus = 'Failed: ${music.title} - ${e.toString()}';
      print('Error downloading music: $e');
    } finally {
      _isDownloading = false;
      _downloadingKey = null;
      notifyListeners();
    }
  }

  // ──────────────────────────────────────────────────────────────────
  // DOWNLOAD — BATCH
  // ──────────────────────────────────────────────────────────────────

  Future<void> batchDownload(List<Music> musicList) async {
    _isDownloading = true;
    _downloadProgress = 0.0;
    _downloadStatus = 'Starting batch download...';
    notifyListeners();

    var succeeded = 0;

    try {
      for (var i = 0; i < musicList.length; i++) {
        final m = musicList[i];

        _downloadingKey = _musicKey(m);
        _downloadProgress = i / musicList.length;
        _downloadStatus =
            'Downloading ${m.title} (${i + 1}/${musicList.length})';
        notifyListeners();

        try {
          final done = await _youtubeService.downloadMusic(
            m,
            onStatus: (s) {
              _downloadStatus = s;
              notifyListeners();
            },
            onProgress: (frac) {
              _downloadProgress = (i + frac) / musicList.length;
              notifyListeners();
            },
          );

          final idx = _indexOfMusic(m);
          if (idx != -1) {
            _musicList[idx] = done;
            await saveMusic();
            _applyFilters();
          }
          succeeded++;
        } catch (e) {
          _downloadStatus = 'Failed: ${m.title} - $e';
          notifyListeners();
        }
      }

      _downloadStatus =
          'Batch complete: $succeeded/${musicList.length} downloaded';
    } catch (e) {
      _downloadStatus = 'Batch download failed: ${e.toString()}';
      print('Error batch downloading: $e');
    } finally {
      _isDownloading = false;
      _downloadingKey = null;
      _downloadProgress = 0.0;
      notifyListeners();
    }
  }

  Future<void> downloadAllUndownloaded() async {
    final undownloaded = _musicList.where((m) => !m.isDownloaded).toList();
    if (undownloaded.isEmpty) {
      _downloadStatus = 'Gbogbo orin ti gba lati ayelujara tẹlẹ!';
      notifyListeners();
      return;
    }
    await batchDownload(undownloaded);
  }

  // ──────────────────────────────────────────────────────────────────
  // PLAYBACK
  // ──────────────────────────────────────────────────────────────────

  Future<void> playMusic(Music music, {bool manual = false}) async {
    if (manual) _playDownloadedOnly = false;
    try {
      if (!music.isDownloaded) {
        _downloadStatus = 'Downloading ${music.title}...';
        notifyListeners();
        await downloadMusic(music);

        final index = _indexOfMusic(music);
        if (index != -1) {
          music = _musicList[index];
        }

        if (!music.isDownloaded) {
          throw Exception('Failed to download ${music.title}');
        }
      }

      // Optimistic state so the UI updates on the first tap.
      _currentMusic = music;
      _isPlaying = true;
      _downloadStatus = 'Bayi ti ndun: ${music.title}';

      // If shuffle is on and we just jumped to a track that isn't in
      // the shuffled queue, rebuild it so this track becomes the head.
      if (_shuffleOn &&
          !_shuffledQueue.any(
            (m) => m.title == music.title && m.artist == music.artist,
          )) {
        _rebuildShuffledQueue();
      }

      notifyListeners();

      await _youtubeService.playMusic(music);

      final index = _indexOfMusic(music);
      if (index != -1) {
        _musicList[index] = _musicList[index].copyWith(
          playCount: _musicList[index].playCount + 1,
          lastPlayed: DateTime.now(),
        );
        await saveMusic();
        _applyFilters();
      }
    } catch (e) {
      _isPlaying = false;
      _downloadStatus = 'Error playing: ${e.toString()}';
      print('Error playing music: $e');
      notifyListeners();
      rethrow;
    }
  }

  /// Plays the current filtered queue, but only the downloaded tracks.
  /// Tracks not on disk are skipped entirely — no downloads are triggered.
  Future<void> playAllDownloaded() async {
    _playDownloadedOnly = true;
    notifyListeners();

    final pool = _playQueue.where((m) => m.isDownloaded).toList();
    if (pool.isEmpty) {
      _downloadStatus = 'Ko si orin ti a ti gba lati ayelujara';
      _playDownloadedOnly = false;
      notifyListeners();
      return;
    }

    // playMusic does not clear the flag because we pass manual: false.
    for (final track in pool) {
      try {
        await playMusic(track);
        return;
      } catch (e) {
        _downloadStatus = 'Skipped "${track.title}": $e';
        notifyListeners();
        await Future.delayed(const Duration(milliseconds: 400));
      }
    }

    _playDownloadedOnly = false;
    _isPlaying = false;
    notifyListeners();
  }

  Future<void> resumeOrPlay() async {
    if (_currentMusic != null) {
      _isPlaying = true;
      notifyListeners();
      try {
        await _youtubeService.resume();
      } catch (e) {
        _isPlaying = false;
        notifyListeners();
        rethrow;
      }
      return;
    }
    if (_playQueue.isNotEmpty) {
      await playMusic(_playQueue.first);
    }
  }

  Future<void> playNext({bool auto = false}) async {
    if (!auto) _playDownloadedOnly = false;

    final pool = _playQueue
        .where((m) => !_playDownloadedOnly || m.isDownloaded)
        .toList();

    if (pool.isEmpty) {
      _isPlaying = false;
      _downloadStatus = 'Ko si orin ninu akojọ';
      notifyListeners();
      return;
    }

    // Repeat one: replay current on auto-advance; explicit tap moves on.
    if (auto && _repeatMode == PlayerRepeatMode.one && _currentMusic != null) {
      await playMusic(_currentMusic!);
      return;
    }

    final currentKey = _currentMusic == null ? null : _musicKey(_currentMusic!);

    // Build the list of candidates we still want to try this pass.
    // Start from the position after the current track in the current pool.
    final startIdx = currentKey == null
        ? 0
        : (pool.indexWhere((m) => _musicKey(m) == currentKey) + 1) %
            pool.length;

    final attempted = <String>{};
    for (var step = 0; step < pool.length; step++) {
      final candidate = pool[(startIdx + step) % pool.length];
      final key = _musicKey(candidate);
      if (attempted.contains(key)) continue;
      attempted.add(key);

      // Skip the currently-playing track unless repeat-all wraps us there
      // legitimately at the end.
      if (currentKey != null && key == currentKey && step == 0) {
        continue;
      }

      try {
        await playMusic(candidate);
        return;
      } catch (e) {
        _downloadStatus = 'Skipped "${candidate.title}": $e';
        print('playNext: skipping "${candidate.title}": $e');
        notifyListeners();
        await Future.delayed(const Duration(milliseconds: 400));
      }

      // If we've wrapped once and repeat is off, stop.
      if (_repeatMode == PlayerRepeatMode.off &&
          currentKey != null &&
          (startIdx + step) % pool.length == pool.length - 1) {
        break;
      }
    }

    _isPlaying = false;
    _downloadStatus = 'Opin orin ti pari';
    notifyListeners();
  }

  Future<void> playPrevious() async {
    _playDownloadedOnly = false;

    final pool = _playQueue
        .where((m) => !_playDownloadedOnly || m.isDownloaded)
        .toList();

    if (pool.isEmpty) {
      _downloadStatus = 'Ko si orin ninu akojọ';
      notifyListeners();
      return;
    }

    final currentKey = _currentMusic == null ? null : _musicKey(_currentMusic!);

    final startIdx = currentKey == null
        ? pool.length - 1
        : (pool.indexWhere((m) => _musicKey(m) == currentKey) -
                1 +
                pool.length) %
            pool.length;

    for (var step = 0; step < pool.length; step++) {
      final candidate = pool[(startIdx - step + pool.length) % pool.length];
      try {
        await playMusic(candidate);
        return;
      } catch (e) {
        _downloadStatus = 'Skipped "${candidate.title}": $e';
        print('playPrevious: skipping "${candidate.title}": $e');
        notifyListeners();
        await Future.delayed(const Duration(milliseconds: 400));
      }
    }

    _downloadStatus = 'Ko si orin ti o sise ni iwaju';
    notifyListeners();
  }

  Future<void> playAll() async {
    final queue = _playQueue;
    if (queue.isEmpty) return;
    await playMusic(queue.first);
  }

  Future<void> pauseMusic() async {
    _isPlaying = false;
    notifyListeners();
    try {
      await _youtubeService.pauseMusic();
    } catch (e) {
      _isPlaying = true;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> stopMusic() async {
    _isPlaying = false;
    _currentMusic = null;
    notifyListeners();
    await _youtubeService.stopMusic();
  }

  Future<void> seekMusic(Duration position) async {
    await _youtubeService.seekMusic(position);
  }

  /// Called when just_audio reports the current track finished.
  void _onTrackCompleted() {
    // auto-advance
    playNext(auto: true);
  }

  // ──────────────────────────────────────────────────────────────────
  // REMOVAL
  // ──────────────────────────────────────────────────────────────────

  Future<void> removeDownload(Music music) async {
    final index = _indexOfMusic(music);
    if (index != -1) {
      _musicList[index] = _musicList[index].copyWith(
        isDownloaded: false,
        filePath: '',
      );
      await saveMusic();
      _applyFilters();
      notifyListeners();
    }
  }

  Future<void> clearDownloads() async {
    await _youtubeService.clearDownloads();
    for (var i = 0; i < _musicList.length; i++) {
      _musicList[i] = _musicList[i].copyWith(isDownloaded: false, filePath: '');
    }
    await saveMusic();
    _applyFilters();
    _downloadStatus = 'Cleared all downloads';
    notifyListeners();
  }

  // ──────────────────────────────────────────────────────────────────
  // DISPOSE
  // ──────────────────────────────────────────────────────────────────

  @override
  void dispose() {
    _stateSub?.cancel();
    _youtubeService.dispose();
    super.dispose();
  }
}
