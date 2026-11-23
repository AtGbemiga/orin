import 'package:flutter/foundation.dart';
import '../models/yt_stream_track.dart';
import '../services/mobile_download_service.dart';

class MobileDownloadsProvider extends ChangeNotifier {
  final MobileDownloadService _service = MobileDownloadService();

  List<YtStreamTrack> _localSongs = [];
  bool _isSyncing = false;

  List<YtStreamTrack> get localSongs => List.unmodifiable(_localSongs);
  bool get isSyncing => _isSyncing;

  Future<void> loadLocalSongs() async {
    _localSongs = await _service.getLocalDownloads();
    notifyListeners();
  }

  Future<bool> syncWithSeaweed() async {
    _isSyncing = true;
    notifyListeners();

    try {
      final result = await _service.syncDownloadsFromSeaweed();
      if (result.hadNew) {
        await loadLocalSongs(); // Refresh list
      }
      return result.hadNew;
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  /// Deletes ALL downloaded songs and refreshes the list.
  Future<void> clearAllDownloads() async {
    await _service.clearAllDownloads();
    await loadLocalSongs();
  }

  /// Deletes a single downloaded song and refreshes the list.
  Future<void> deleteSingleDownload(String videoId) async {
    await _service.deleteSingleDownload(videoId);
    await loadLocalSongs();
  }
}
