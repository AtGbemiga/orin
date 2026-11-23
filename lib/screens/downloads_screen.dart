import 'package:flutter/material.dart';
import 'package:orin/providers/playlist_provider.dart';
import 'package:provider/provider.dart';

import '../models/yt_stream_track.dart';
import '../providers/downloads_provider.dart';
import '../providers/yt_stream_provider.dart';

class DownloadsScreen extends StatefulWidget {
  const DownloadsScreen({super.key});

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> {
  final _scrollController = ScrollController();
  String? _selectedPlaylist;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<DownloadsProvider>().refresh();
      context.read<PlaylistProvider>().loadPlaylists();
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollByPage(double direction) {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final delta = pos.viewportDimension * 0.7 * direction;
    final target =
        (_scrollController.offset + delta).clamp(0.0, pos.maxScrollExtent);
    _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
  }

  Future<void> _play(({YtStreamTrack track, String url}) entry) async {
    final stream = context.read<YtStreamProvider>();
    if (stream.nowPlaying?.videoId == entry.track.videoId) {
      await stream.togglePlayPause();
      return;
    }
    try {
      await stream.playDownloadedUrl(entry.track, entry.url);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(stream.error ?? 'Playback failed: $e')),
      );
    }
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
    final library = context.watch<DownloadsProvider>();
    final playlists = context.watch<PlaylistProvider>();
    final stream = context.watch<YtStreamProvider>();

    // Filter downloads based on selected playlist
    List<({YtStreamTrack track, String url})> displayItems = library.items;

    if (_selectedPlaylist != null) {
      final playlistIds = playlists.playlists.firstWhere(
              (p) => p['name'] == _selectedPlaylist,
              orElse: () => {})['videoIds'] as List<dynamic>? ??
          [];

      displayItems = library.items
          .where((item) => playlistIds.contains(item.track.videoId))
          .toList();
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Ṣẹ̀dá Àkójọpọ̀',
            icon: const Icon(Icons.playlist_add),
            onPressed: _handleCreatePlaylist,
          ),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: () => context.read<DownloadsProvider>().refresh(),
          ),
        ],
      ),
      body: Column(
        children: [
          // Horizontal Playlist Bar
          if (playlists.playlists.isNotEmpty)
            Container(
              height: 60,
              padding: const EdgeInsets.symmetric(horizontal: 16),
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
                  ...playlists.playlists.map((p) {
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
            child: Stack(
              children: [
                Positioned.fill(
                  child: Consumer2<DownloadsProvider, YtStreamProvider>(
                    builder: (context, library, stream, _) {
                      if (library.isLoading && library.items.isEmpty) {
                        return const Center(child: CircularProgressIndicator());
                      }

                      if (library.error != null && library.items.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.cloud_off,
                                    size: 48, color: Colors.grey[500]),
                                const SizedBox(height: 12),
                                Text(
                                  library.error!,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: Colors.grey[400]),
                                ),
                                const SizedBox(height: 16),
                                FilledButton.tonal(
                                  onPressed: () => context
                                      .read<DownloadsProvider>()
                                      .refresh(),
                                  child: const Text('Retry'),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      if (displayItems.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.download_outlined,
                                    size: 56, color: Colors.grey[600]),
                                const SizedBox(height: 12),
                                Text(
                                  _selectedPlaylist == null
                                      ? 'Kò sí orin tí a ti gba sílẹ̀'
                                      : 'Kò sí orin nínú àkójọpọ̀ yìí',
                                  style: TextStyle(color: Colors.grey[500]),
                                ),
                                if (_selectedPlaylist == null) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    'Download tracks from the search or playlist tab\n'
                                    'and they will appear here.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Colors.grey[600],
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      }

                      return RefreshIndicator(
                        onRefresh: () =>
                            context.read<DownloadsProvider>().refresh(),
                        child: ListView.separated(
                          controller: _scrollController,
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.only(bottom: 150),
                          itemCount: displayItems.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final entry = displayItems[index];
                            final track = entry.track;
                            final active =
                                stream.nowPlaying?.videoId == track.videoId;

                            return ListTile(
                              leading: _Thumb(url: track.thumbnail),
                              title: Text(
                                track.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: active
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                                ),
                              ),
                              subtitle: Text(
                                [
                                  if (track.artist.isNotEmpty) track.artist,
                                  if (track.duration != null) track.duration!,
                                ].join(' · '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (active && stream.isPlaying)
                                    Padding(
                                      padding:
                                          const EdgeInsets.only(right: 8.0),
                                      child: Icon(
                                        Icons.volume_up,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                      ),
                                    ),
                                  PopupMenuButton<String>(
                                    icon: const Icon(Icons.more_vert,
                                        color: Colors.grey),
                                    onSelected: (value) async {
                                      if (value == 'playlist') {
                                        _showAddToPlaylistMenu(track);
                                      }
                                    },
                                    itemBuilder: (context) => [
                                      const PopupMenuItem(
                                        value: 'playlist',
                                        child: Text('Fi sí Àkójọpọ̀'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              onTap: () => _play(entry),
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),

                // Click-to-scroll buttons
                Positioned(
                  right: 28,
                  bottom: 160,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FloatingActionButton.small(
                        heroTag: 'downloads_scroll_up',
                        onPressed: () => _scrollByPage(-1),
                        child: const Icon(Icons.keyboard_arrow_up),
                      ),
                      const SizedBox(height: 8),
                      FloatingActionButton.small(
                        heroTag: 'downloads_scroll_down',
                        onPressed: () => _scrollByPage(1),
                        child: const Icon(Icons.keyboard_arrow_down),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  final String? url;
  const _Thumb({this.url});

  @override
  Widget build(BuildContext context) {
    const size = 48.0;
    if (url == null || url!.isEmpty) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.grey.shade800,
          borderRadius: BorderRadius.circular(6),
        ),
        child: const Icon(Icons.music_note, size: 28),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Image.network(
        url!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Container(
          width: size,
          height: size,
          color: Colors.grey.shade800,
          child: const Icon(Icons.music_note, size: 28),
        ),
      ),
    );
  }
}
