import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;
import '../config/stream_server_config.dart';
import '../models/yt_stream_track.dart';

class PlaylistProvider extends ChangeNotifier {
  List<Map<String, dynamic>> _playlists = [];
  List<Map<String, dynamic>> get playlists => List.unmodifiable(_playlists);

  Future<Directory> _getPlaylistDir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/OrinPlaylists');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<void> loadPlaylists() async {
    final dir = await _getPlaylistDir();
    final files = dir.listSync();
    _playlists.clear();
    for (final f in files) {
      if (f is File && f.path.endsWith('.json')) {
        final content = await f.readAsString();
        _playlists.add(jsonDecode(content));
      }
    }
    notifyListeners();
  }

  Future<void> createPlaylist(String name, List<String> videoIds) async {
    final dir = await _getPlaylistDir();
    final file = File('${dir.path}/$name.json');

    // Save locally with synced: false
    final data = {"name": name, "videoIds": videoIds, "synced": false};
    await file.writeAsString(jsonEncode(data));

    // Try to sync immediately
    await _syncSinglePlaylist(file, data);
    await loadPlaylists();
  }

  Future<void> addSongToPlaylist(String playlistName, String videoId) async {
    final dir = await _getPlaylistDir();
    final file = File('${dir.path}/$playlistName.json');
    if (await file.exists()) {
      final data = jsonDecode(await file.readAsString());
      final List<String> ids = List<String>.from(data['videoIds'] ?? []);
      if (!ids.contains(videoId)) {
        ids.add(videoId);
        data['videoIds'] = ids;
        data['synced'] = false; // Mark dirty
        await file.writeAsString(jsonEncode(data));

        await _syncSinglePlaylist(file, data);
        await loadPlaylists();
      }
    }
  }

  Future<void> deletePlaylist(String name) async {
    final dir = await _getPlaylistDir();
    final file = File('${dir.path}/$name.json');
    if (await file.exists()) {
      await file.delete();
    }
    // TODO: If you want to delete from backend too, you'd make a DELETE request here.
    await loadPlaylists();
  }

  /// Pushes a single playlist to the server if it's dirty.
  Future<void> _syncSinglePlaylist(File file, Map<String, dynamic> data) async {
    try {
      final response = await http
          .post(
            Uri.parse('${StreamServerConfig.baseUrl}/ytmusic/playlists'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(
                {"name": data['name'], "videoIds": data['videoIds']}),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        data['synced'] = true;
        await file.writeAsString(jsonEncode(data));
      }
    } catch (e) {
      debugPrint("Failed to sync playlist ${data['name']}: $e");
      // Fails silently; will try again on next sync
    }
  }

  /// Pushes all unsynced (dirty) playlists to the server.
  Future<void> syncDirtyPlaylists() async {
    final dir = await _getPlaylistDir();
    final files = dir.listSync();

    bool hasChanges = false;
    for (final f in files) {
      if (f is File && f.path.endsWith('.json')) {
        final content = await f.readAsString();
        final data = jsonDecode(content);

        if (data['synced'] == false) {
          await _syncSinglePlaylist(f, data);
          hasChanges = true;
        }
      }
    }

    if (hasChanges) {
      await loadPlaylists();
    }
  }

  List<YtStreamTrack> getSongsForPlaylist(
      String playlistName, List<YtStreamTrack> allLocalSongs) {
    final playlist = _playlists.firstWhere((p) => p['name'] == playlistName,
        orElse: () => {});
    if (playlist.isEmpty) return [];
    final ids = List<String>.from(playlist['videoIds'] ?? []);
    return allLocalSongs.where((s) => ids.contains(s.videoId)).toList();
  }
}
