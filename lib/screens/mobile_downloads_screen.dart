import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:just_audio/just_audio.dart';

import '../providers/mobile_downloads_provider.dart';
import '../models/yt_stream_track.dart';

class MobileDownloadsScreen extends StatefulWidget {
  const MobileDownloadsScreen({super.key});

  @override
  State<MobileDownloadsScreen> createState() => _MobileDownloadsScreenState();
}

class _MobileDownloadsScreenState extends State<MobileDownloadsScreen> {
  final AudioPlayer _player = AudioPlayer();
  int _activeIndex = -1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<MobileDownloadsProvider>().loadLocalSongs();
    });
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _handleSync() async {
    final provider = context.read<MobileDownloadsProvider>();
    final hadNew = await provider.syncWithSeaweed();

    if (!mounted) return;

    if (!hadNew) {
      // Yoruba message for "No new songs"
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kò sí orin tuntun')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Tuntun ti gba sílẹ̀!')), // "New downloads saved!"
      );
    }
  }

  Future<void> _playSong(YtStreamTrack track, int index) async {
    if (_activeIndex == index && _player.playing) {
      await _player.pause();
      setState(() {}); // rebuild to show play icon
      return;
    }

    try {
      // track.playUrl is the local file path because we set it in the sidecar
      await _player.setUrl('file://${track.playUrl}');
      await _player.play();
      setState(() => _activeIndex = index);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Playback failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MobileDownloadsProvider>();
    final songs = provider.localSongs;

    return Scaffold(
      appBar: AppBar(
        title:
            const Text('Àwọn orin tí ó wà lórí ẹ̀rọ'), // "Songs on this device"
        actions: [
          IconButton(
            tooltip: 'Sync from Seaweed',
            icon: provider.isSyncing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.sync),
            onPressed: provider.isSyncing ? null : _handleSync,
          ),
        ],
      ),
      body: songs.isEmpty
          ? Center(
              child: Text(
                'Kò sí orin tí ó wà lórí ẹ̀rọ',
                style: TextStyle(color: Colors.grey[500]),
              ),
            )
          : ListView.separated(
              itemCount: songs.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final track = songs[index];
                final isPlaying = _activeIndex == index && _player.playing;

                return ListTile(
                  leading: track.thumbnail != null
                      ? Image.network(track.thumbnail!,
                          width: 48, height: 48, fit: BoxFit.cover)
                      : const Icon(Icons.music_note, size: 48),
                  title: Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    track.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Icon(
                    isPlaying ? Icons.pause_circle_filled : Icons.play_circle,
                    color: isPlaying
                        ? Theme.of(context).colorScheme.primary
                        : null,
                  ),
                  onTap: () => _playSong(track, index),
                );
              },
            ),
    );
  }
}
