import 'package:flutter/material.dart';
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<DownloadsProvider>().refresh();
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

  @override
  Widget build(BuildContext context) {
    // We no longer need a Scaffold here because WebStreamHome provides the main Scaffold,
    // but we keep the structure since IndexedStack renders it as a body.
    return Scaffold(
      backgroundColor:
          Colors.transparent, // Let the parent scaffold background show
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: () => context.read<DownloadsProvider>().refresh(),
          ),
        ],
      ),
      body: Stack(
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
                            onPressed: () =>
                                context.read<DownloadsProvider>().refresh(),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                if (library.isEmpty) {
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
                            'Kò sí orin tí a ti gba sílẹ̀',
                            style: TextStyle(color: Colors.grey[500]),
                          ),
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
                      ),
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () => context.read<DownloadsProvider>().refresh(),
                  child: ListView.separated(
                    controller: _scrollController,
                    physics: const AlwaysScrollableScrollPhysics(),
                    // Add bottom padding so the global player doesn't cover the last item
                    padding: const EdgeInsets.only(bottom: 150),
                    itemCount: library.items.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final entry = library.items[index];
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
                            fontWeight:
                                active ? FontWeight.w600 : FontWeight.normal,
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
                        trailing: Icon(
                          active && stream.isPlaying
                              ? Icons.pause_circle_filled
                              : Icons.play_circle,
                          color: active
                              ? Theme.of(context).colorScheme.primary
                              : null,
                        ),
                        onTap: () => _play(entry),
                      );
                    },
                  ),
                );
              },
            ),
          ),

          // Click-to-scroll buttons (with unique hero tags)
          Positioned(
            right: 28,
            bottom:
                160, // Pushed up to clear the GlobalPlayer and bottom padding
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
