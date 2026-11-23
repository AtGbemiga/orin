import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/mobile_downloads_provider.dart';
import '../providers/local_player_provider.dart';
import '../providers/playlist_provider.dart';
import '../models/yt_stream_track.dart';
import 'local_player_screen.dart';

class MobileDownloadsScreen extends StatefulWidget {
  const MobileDownloadsScreen({super.key});

  @override
  State<MobileDownloadsScreen> createState() => _MobileDownloadsScreenState();
}

class _MobileDownloadsScreenState extends State<MobileDownloadsScreen> {
  String? _selectedPlaylist;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<MobileDownloadsProvider>().loadLocalSongs();
      context.read<PlaylistProvider>().loadPlaylists();
    });
  }

  Future<void> _handleSync() async {
    final provider = context.read<MobileDownloadsProvider>();
    final hadNew = await provider.syncWithSeaweed();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(hadNew ? 'Tuntun ti gba sílẹ̀!' : 'Kò sí orin tuntun')),
    );
  }

  Future<void> _handleCreatePlaylist() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ṣẹ̀dá Àkójọpọ̀'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: 'Orúkọ àkójọpọ̀'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Fagilé')),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Ṣẹ̀dá'),
          ),
        ],
      ),
    );

    if (name != null && name.isNotEmpty && mounted) {
      await context.read<PlaylistProvider>().createPlaylist(name, []);
    }
  }

  void _showAddToPlaylistMenu(YtStreamTrack track) {
    final playlistProvider = context.read<PlaylistProvider>();
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Fi sí Àkójọpọ̀',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ),
              if (playlistProvider.playlists.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Kò sí àkójọpọ̀ kankan'),
                )
              else
                ...playlistProvider.playlists.map((p) {
                  return ListTile(
                    leading: const Icon(Icons.queue_music),
                    title: Text(p['name']),
                    onTap: () async {
                      await playlistProvider.addSongToPlaylist(
                          p['name'], track.videoId);
                      if (context.mounted) Navigator.pop(context);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('A ti fi sí ${p['name']}')),
                        );
                      }
                    },
                  );
                }),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final downloadsProvider = context.watch<MobileDownloadsProvider>();
    final playerProvider = context.watch<LocalPlayerProvider>();
    final playlistProvider = context.watch<PlaylistProvider>();

    // If a playlist is selected, show its songs. Else, show all local songs.
    List<YtStreamTrack> displaySongs = _selectedPlaylist == null
        ? downloadsProvider.localSongs
        : playlistProvider.getSongsForPlaylist(
            _selectedPlaylist!, downloadsProvider.localSongs);

    final currentTrack = playerProvider.currentTrack;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Àwọn orin tí ó wà lórí ẹ̀rọ'),
        actions: [
          IconButton(
            tooltip: 'Ṣẹ̀dá Àkójọpọ̀',
            icon: const Icon(Icons.playlist_add),
            onPressed: _handleCreatePlaylist,
          ),
          IconButton(
            tooltip: 'Sync',
            icon: downloadsProvider.isSyncing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.sync),
            onPressed: downloadsProvider.isSyncing ? null : _handleSync,
          ),
        ],
      ),
      body: Column(
        children: [
          // Horizontal Playlist Bar
          if (playlistProvider.playlists.isNotEmpty)
            Container(
              height: 60,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  ActionChip(
                    label: const Text('Gbogbo orin'),
                    backgroundColor: _selectedPlaylist == null
                        ? Theme.of(context).colorScheme.primaryContainer
                        : null,
                    onPressed: () => setState(() => _selectedPlaylist = null),
                  ),
                  const SizedBox(width: 8),
                  ...playlistProvider.playlists.map((p) {
                    final name = p['name'];
                    final isSelected = _selectedPlaylist == name;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        label: Text(name),
                        backgroundColor: isSelected
                            ? Theme.of(context).colorScheme.primaryContainer
                            : null,
                        onPressed: () =>
                            setState(() => _selectedPlaylist = name),
                      ),
                    );
                  }),
                ],
              ),
            ),

          Expanded(
            child: displaySongs.isEmpty
                ? Center(
                    child: Text(
                      _selectedPlaylist == null
                          ? 'Kò sí orin tí ó wà lórí ẹ̀rọ'
                          : 'Kò sí orin nínú àkójọpọ̀ yìí',
                      style: TextStyle(color: Colors.grey[500]),
                    ),
                  )
                : ListView.separated(
                    padding:
                        EdgeInsets.only(bottom: currentTrack != null ? 80 : 0),
                    itemCount: displaySongs.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final track = displaySongs[index];
                      final isActive = currentTrack?.videoId == track.videoId;

                      return ListTile(
                        leading: track.thumbnail != null
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: track.thumbnail!.startsWith('http')
                                    ? Image.network(track.thumbnail!,
                                        width: 48,
                                        height: 48,
                                        fit: BoxFit.cover)
                                    : Image.file(File(track.thumbnail!),
                                        width: 48,
                                        height: 48,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => Container(
                                            width: 48,
                                            height: 48,
                                            color: Colors.grey.shade800,
                                            child: const Icon(Icons.music_note,
                                                size: 24))),
                              )
                            : Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                    color: Colors.grey.shade800,
                                    borderRadius: BorderRadius.circular(6)),
                                child: const Icon(Icons.music_note, size: 24),
                              ),
                        title: Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight:
                                isActive ? FontWeight.bold : FontWeight.normal,
                            color: isActive
                                ? Theme.of(context).colorScheme.primary
                                : null,
                          ),
                        ),
                        subtitle: Text(track.artist,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isActive && playerProvider.isPlaying)
                              const Padding(
                                padding: EdgeInsets.only(right: 8.0),
                                child: Icon(Icons.volume_up,
                                    size: 20, color: Colors.greenAccent),
                              ),
                            PopupMenuButton<String>(
                              icon: const Icon(Icons.more_vert,
                                  color: Colors.grey),
                              onSelected: (value) async {
                                if (value == 'delete') {
                                  await context
                                      .read<MobileDownloadsProvider>()
                                      .deleteSingleDownload(track.videoId);
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                            content: Text('A ti pa orin rẹ́')));
                                  }
                                } else if (value == 'playlist') {
                                  _showAddToPlaylistMenu(track);
                                }
                              },
                              itemBuilder: (context) => [
                                const PopupMenuItem(
                                    value: 'playlist',
                                    child: Text('Fi sí Àkójọpọ̀')),
                                const PopupMenuItem(
                                    value: 'delete',
                                    child: Text('Pa orin rẹ́',
                                        style: TextStyle(
                                            color: Colors.redAccent))),
                              ],
                            ),
                          ],
                        ),
                        onTap: () {
                          playerProvider.playQueue(displaySongs, index);
                          Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const LocalPlayerScreen()));
                        },
                      );
                    },
                  ),
          ),

          // Mini Player
          if (currentTrack != null)
            GestureDetector(
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const LocalPlayerScreen())),
              child: Container(
                height: 64,
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: Row(
                  children: [
                    const SizedBox(width: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: currentTrack.thumbnail != null
                          ? Image.file(File(currentTrack.thumbnail!),
                              width: 48, height: 48, fit: BoxFit.cover)
                          : const SizedBox(
                              width: 48,
                              height: 48,
                              child: Icon(Icons.music_note)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(currentTrack.title,
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          Text(currentTrack.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.grey)),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(playerProvider.isPlaying
                          ? Icons.pause
                          : Icons.play_arrow),
                      onPressed: () => playerProvider.togglePlayPause(),
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
