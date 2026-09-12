import 'dart:io';
import 'package:csv/csv.dart';
import 'package:path_provider/path_provider.dart';
import '../models/music_model.dart';

class CsvService {
  static const String fileName = 'music_library.csv';
  static const String backupFileName = 'music_library_backup.csv';

  Future<String> get _localPath async {
    final directory = await getApplicationDocumentsDirectory();
    return directory.path;
  }

  Future<File> get _localFile async {
    final path = await _localPath;
    return File('$path/$fileName');
  }

  Future<List<Music>> loadMusicFromCsv() async {
    try {
      final file = await _localFile;

      // Check if file exists, if not create from assets
      if (!await file.exists()) {
        await _createDefaultCsv();
      }

      final String contents = await file.readAsString();
      List<List<dynamic>> csvTable = const CsvToListConverter().convert(
        contents,
      );

      if (csvTable.isEmpty) return [];

      // Get headers from first row
      List<String> headers = csvTable.first.map((e) => e.toString()).toList();

      // Map headers to indices
      Map<String, int> headerIndex = {};
      for (int i = 0; i < headers.length; i++) {
        headerIndex[headers[i]] = i;
      }

      // Parse rows (skip header)
      List<Music> musicList = [];
      for (int i = 1; i < csvTable.length; i++) {
        var row = csvTable[i];
        if (row.length < headers.length) continue;

        try {
          Music music = Music(
            title: row[headerIndex['title'] ?? 0]?.toString() ?? '',
            artist:
                row[headerIndex['artist'] ?? 1]?.toString() ?? 'Unknown Artist',
            album:
                row[headerIndex['album'] ?? 2]?.toString() ?? 'Unknown Album',
            genre: row[headerIndex['genre'] ?? 3]?.toString() ?? 'Other',
            year:
                int.tryParse(
                  row[headerIndex['year'] ?? 4]?.toString() ?? '0',
                ) ??
                0,
            duration: row[headerIndex['duration'] ?? 5]?.toString() ?? '0:00',
            youtubeUrl: row[headerIndex['youtube_url'] ?? 6]?.toString() ?? '',
            filePath: row[headerIndex['file_path'] ?? 7]?.toString() ?? '',
            isDownloaded:
                row[headerIndex['is_downloaded'] ?? 8]?.toString() == 'true',
            playCount:
                int.tryParse(
                  row[headerIndex['play_count'] ?? 9]?.toString() ?? '0',
                ) ??
                0,
          );
          musicList.add(music);
        } catch (e) {
          print('Error parsing row $i: $e');
        }
      }

      return musicList;
    } catch (e) {
      print('Error loading CSV: $e');
      return [];
    }
  }

  Future<void> saveMusicToCsv(List<Music> musicList) async {
    try {
      final file = await _localFile;

      // Create CSV data
      List<List<dynamic>> csvData = [
        [
          'title',
          'artist',
          'album',
          'genre',
          'year',
          'duration',
          'youtube_url',
          'file_path',
          'is_downloaded',
          'play_count',
          'last_played',
        ],
      ];

      for (var music in musicList) {
        csvData.add([
          music.title,
          music.artist,
          music.album,
          music.genre,
          music.year.toString(),
          music.duration,
          music.youtubeUrl,
          music.filePath,
          music.isDownloaded ? 'true' : 'false',
          music.playCount.toString(),
          music.lastPlayed.toIso8601String(),
        ]);
      }

      String csv = const ListToCsvConverter().convert(csvData);
      await file.writeAsString(csv);

      // Create backup
      await _createBackup(csv);
    } catch (e) {
      print('Error saving CSV: $e');
    }
  }

  Future<void> _createDefaultCsv() async {
    List<Music> defaultMusic = [
      Music(
        title: 'Bohemian Rhapsody',
        artist: 'Queen',
        album: 'A Night at the Opera',
        genre: 'Rock',
        year: 1975,
        duration: '5:55',
        youtubeUrl: 'https://www.youtube.com/watch?v=fJ9rUzIMcZQ',
      ),
      Music(
        title: 'Shape of You',
        artist: 'Ed Sheeran',
        album: '÷ (Divide)',
        genre: 'Pop',
        year: 2017,
        duration: '3:53',
        youtubeUrl: 'https://www.youtube.com/watch?v=JGwWNGJdvx8',
      ),
      Music(
        title: 'Bohemian Rhapsody',
        artist: 'Queen',
        album: 'A Night at the Opera',
        genre: 'Rock',
        year: 1975,
        duration: '5:55',
        youtubeUrl: 'https://www.youtube.com/watch?v=fJ9rUzIMcZQ',
      ),
      Music(
        title: 'Blinding Lights',
        artist: 'The Weeknd',
        album: 'After Hours',
        genre: 'Pop',
        year: 2020,
        duration: '3:20',
        youtubeUrl: 'https://www.youtube.com/watch?v=4NRXx6U8ABQ',
      ),
      Music(
        title: 'Old Town Road',
        artist: 'Lil Nas X',
        album: '7',
        genre: 'Country Hip-Hop',
        year: 2019,
        duration: '2:37',
        youtubeUrl: 'https://www.youtube.com/watch?v=w2Ov5jzm3j8',
      ),
      Music(
        title: 'Bad Guy',
        artist: 'Billie Eilish',
        album: 'When We All Fall Asleep, Where Do We Go?',
        genre: 'Pop',
        year: 2019,
        duration: '3:14',
        youtubeUrl: 'https://www.youtube.com/watch?v=DyDfgMOUjCI',
      ),
    ];

    await saveMusicToCsv(defaultMusic);
  }

  Future<void> _createBackup(String csvData) async {
    try {
      final path = await _localPath;
      final backupFile = File('$path/$backupFileName');
      await backupFile.writeAsString(csvData);
    } catch (e) {
      print('Error creating backup: $e');
    }
  }

  Future<void> restoreFromBackup() async {
    try {
      final path = await _localPath;
      final backupFile = File('$path/$backupFileName');

      if (await backupFile.exists()) {
        final backupData = await backupFile.readAsString();
        final file = await _localFile;
        await file.writeAsString(backupData);
      }
    } catch (e) {
      print('Error restoring from backup: $e');
    }
  }

  Future<void> exportCsvToExternal() async {
    try {
      final file = await _localFile;
      // Implementation for exporting to external storage
      // This would use file_picker or share package
    } catch (e) {
      print('Error exporting CSV: $e');
    }
  }

  Future<void> importCsvFromExternal(String path) async {
    try {
      final externalFile = File(path);
      if (await externalFile.exists()) {
        final data = await externalFile.readAsString();
        final file = await _localFile;
        await file.writeAsString(data);
      }
    } catch (e) {
      print('Error importing CSV: $e');
    }
  }
}
