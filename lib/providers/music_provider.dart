// lib/providers/music_provider.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import '../models/music_model.dart';
import '../services/csv_service.dart';
import '../services/yt_service.dart';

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
  String _currentFilter = 'All';
  String _downloadStatus = '';
  double _downloadProgress = 0.0;
  String? _downloadingKey;

  StreamSubscription<ProcessingState>? _stateSub;

  MusicProvider() {
    _stateSub = _youtubeService.processingStateStream.listen((state) {
      if (state == ProcessingState.completed) {
        // Auto-advance to next track in the current queue.
        playNext(auto: true);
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

  // Playback streams exposed from the service.
  Stream<Duration> get positionStream => _youtubeService.positionStream;
  Stream<Duration?> get durationStream => _youtubeService.durationStream;

  // Legacy single-value getters. Kept for any code that still reads them,
  // but the player screen uses the streams instead.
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

  /// What plays next. Right now: whatever the user is currently browsing.
  List<Music> get _queue => _filteredMusicList;

  int get _currentQueueIndex {
    final cur = _currentMusic;
    if (cur == null) return -1;
    return _queue.indexWhere(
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
          _currentFilter == 'All' || music.genre == _currentFilter;

      return matchesSearch && matchesGenre;
    }).toList();

    _filteredMusicList.sort((a, b) => a.title.compareTo(b.title));
  }

  List<String> get genres {
    final genreSet = <String>{};
    for (final music in _musicList) {
      if (music.genre.isNotEmpty) genreSet.add(music.genre);
    }
    return ['All', ...genreSet.toList()..sort()];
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
        _downloadStatus = 'Downloaded: ${music.title}';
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
  //
  // Note: this does NOT delegate to _youtubeService.batchDownload.
  // It loops here so that each iteration can set `_downloadingKey`
  // and per-item progress, which is what makes the spinner appear on
  // the tile that's currently being worked on.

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
      _downloadStatus = 'All music already downloaded!';
      notifyListeners();
      return;
    }
    await batchDownload(undownloaded);
  }

  // ──────────────────────────────────────────────────────────────────
  // PLAYBACK
  // ──────────────────────────────────────────────────────────────────

  Future<void> playMusic(Music music) async {
    try {
      // Auto-download if needed. (unchanged, but note we notify before
      // we start, so the tile can show its spinner immediately.)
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

      // ⬇️ Set current track + playing state BEFORE the await, so the UI
      //    reflects the change immediately.
      _currentMusic = music;
      _isPlaying = true;
      _downloadStatus = 'Now playing: ${music.title}';
      notifyListeners();

      // Then actually start playback.
      await _youtubeService.playMusic(music);

      // Bump play count (this can stay after the await).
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
      _downloadStatus = 'Error playing: ${e.toString()}';
      print('Error playing music: $e');
      notifyListeners();
    }
  }

  /// Called from the player's play/pause button when `isPlaying == false`.
  /// Resumes the currently loaded track if there is one; otherwise starts
  /// the first track in the current queue.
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
    if (_queue.isNotEmpty) {
      await playMusic(_queue.first);
    }
  }

  Future<void> playNext({bool auto = false}) async {
    final idx = _currentQueueIndex;
    if (idx == -1) return;

    if (idx + 1 >= _queue.length) {
      // End of queue.
      if (auto) {
        _isPlaying = false;
        _downloadStatus = 'End of queue';
        notifyListeners();
      }
      return;
    }

    await playMusic(_queue[idx + 1]);
  }

  Future<void> playPrevious() async {
    final idx = _currentQueueIndex;
    if (idx <= 0) return;
    await playMusic(_queue[idx - 1]);
  }

  /// Starts the current queue from the top.
  Future<void> playAll() async {
    if (_queue.isEmpty) return;
    await playMusic(_queue.first);
  }

  Future<void> pauseMusic() async {
    // Optimistic: show the pause icon immediately.
    _isPlaying = false;
    notifyListeners();

    try {
      await _youtubeService.pauseMusic();
    } catch (e) {
      // Revert if the player failed.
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

  Future<void> setVolume(double volume) async {
    await _youtubeService.setVolume(volume);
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
