// lib/services/csv_service.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/music_model.dart';
import 'yt_service.dart';

class CsvService {
  static const String _assetJsonPath = 'assets/music_library.json';
  static const String fileName = 'music_library.json';
  static const String backupFileName = 'music_library_backup.json';

  Future<String> get _localPath async {
    final directory = await getApplicationDocumentsDirectory();
    return directory.path;
  }

  Future<File> get _localFile async {
    final path = await _localPath;
    return File(p.join(path, fileName));
  }

  Future<Directory> get _musicDir async {
    final path = await _localPath;
    return Directory(p.join(path, 'music'));
  }

  // ──────────────────────────────────────────────────────────────────
  // LOAD
  // ──────────────────────────────────────────────────────────────────

  Future<List<Music>> loadMusicFromCsv() async {
    try {
      final raw = await rootBundle.loadString(_assetJsonPath);
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final tracks = (decoded['tracks'] as List).cast<Map<String, dynamic>>();

      final musicDir = await _musicDir;
      final musicDirExists = await musicDir.exists();

      final musicList = <Music>[];

      for (final t in tracks) {
        final title = (t['title'] ?? '').toString();
        final artist = (t['artist'] ?? 'Unknown Artist').toString();

        final music = Music(
          title: title,
          artist: artist,
          album: (t['album'] ?? 'Unknown Album').toString(),
          genre: (t['genre'] ?? '').toString(),
          year: (t['year'] is int)
              ? t['year'] as int
              : int.tryParse((t['year'] ?? '0').toString()) ?? 0,
          duration: (t['duration'] ?? '0:00').toString(),
          youtubeUrl: (t['youtube_url'] ?? '').toString(),
          searchQuery: (t['search_query'] ?? '').toString(),
          filePath: '',
          isDownloaded: false,
          playCount: 0,
        );

        // Exact filename check, no heuristics.
        if (musicDirExists) {
          final expected =
              p.join(musicDir.path, YoutubeService.fileNameFor(music));
          if (await File(expected).exists()) {
            musicList.add(
              music.copyWith(isDownloaded: true, filePath: expected),
            );
            continue;
          }
        }

        musicList.add(music);
      }

      final downloadedCount = musicList.where((m) => m.isDownloaded).length;
      print('Parsed ${musicList.length} tracks '
          '($downloadedCount already on disk)');
      return musicList;
    } catch (e) {
      print('Error loading library from assets: $e');
      return [];
    }
  }

  // ──────────────────────────────────────────────────────────────────
  // SAVE
  // ──────────────────────────────────────────────────────────────────

  Future<void> saveMusicToCsv(List<Music> musicList) async {
    try {
      final file = await _localFile;
      final payload = {
        'tracks': musicList
            .map((m) => {
                  'title': m.title,
                  'artist': m.artist,
                  'album': m.album,
                  'genre': m.genre,
                  'year': m.year,
                  'duration': m.duration,
                  'youtube_url': m.youtubeUrl,
                  'search_query': m.searchQuery,
                  'file_path': m.filePath,
                  'is_downloaded': m.isDownloaded,
                  'play_count': m.playCount,
                  'last_played': m.lastPlayed.toIso8601String(),
                })
            .toList(),
      };
      final json = const JsonEncoder.withIndent('  ').convert(payload);
      await file.writeAsString(json, flush: true);
      await _createBackup(json);
    } catch (e) {
      print('Error saving library state: $e');
    }
  }

  // ──────────────────────────────────────────────────────────────────
  // BACKUP / RESTORE / EXPORT
  // ──────────────────────────────────────────────────────────────────

  Future<void> _createBackup(String data) async {
    try {
      final path = await _localPath;
      final backupFile = File(p.join(path, backupFileName));
      await backupFile.writeAsString(data, flush: true);
    } catch (e) {
      print('Error creating backup: $e');
    }
  }

  Future<void> restoreFromBackup() async {
    try {
      final path = await _localPath;
      final backupFile = File(p.join(path, backupFileName));
      if (await backupFile.exists()) {
        final data = await backupFile.readAsString();
        final file = await _localFile;
        await file.writeAsString(data, flush: true);
      }
    } catch (e) {
      print('Error restoring from backup: $e');
    }
  }

  Future<void> exportCsvToExternal() async {
    try {
      final file = await _localFile;
      print('Library state is at: ${file.path}');
    } catch (e) {
      print('Error exporting: $e');
    }
  }

  Future<void> importCsvFromExternal(String path) async {
    try {
      final externalFile = File(path);
      if (await externalFile.exists()) {
        final data = await externalFile.readAsString();
        final file = await _localFile;
        await file.writeAsString(data, flush: true);
      }
    } catch (e) {
      print('Error importing: $e');
    }
  }
}
