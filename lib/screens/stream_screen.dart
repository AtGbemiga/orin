import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/yt_stream_track.dart';
import '../providers/yt_stream_provider.dart';
import '../utils/playlist_id.dart';
import '../widgets/stream_track_tile.dart';

class StreamScreen extends StatefulWidget {
  final bool showPlaylistLoader;

  const StreamScreen({super.key, this.showPlaylistLoader = false});

  @override
  State<StreamScreen> createState() => _StreamScreenState();
}

class _StreamScreenState extends State<StreamScreen> {
  static const double _playerHeight = 150;

  final _queryController = TextEditingController();
  final _playlistController = TextEditingController(
    text: 'PLuOltQm7RKqIkeVx7p7uoLEpWcvkuCojs',
  );
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    _queryController.dispose();
    _playlistController.dispose();
    super.dispose();
  }

  Future<void> _runSearch(YtStreamProvider provider) async {
    FocusScope.of(context).unfocus();
    await provider.search(_queryController.text);
  }

  Future<void> _runPlaylistLoad(YtStreamProvider provider) async {
    FocusScope.of(context).unfocus();
    final parsed = parsePlaylistId(_playlistController.text);
    if (parsed == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invalid playlist URL or id')),
      );
      return;
    }
    await provider.loadPlaylist(parsed);
  }

  Future<void> _onTrackTap(
      YtStreamProvider provider, YtStreamTrack track) async {
    if (provider.nowPlaying?.videoId == track.videoId) {
      await provider.togglePlayPause();
      return;
    }
    try {
      await provider.play(track);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(provider.error ?? 'Playback failed')),
      );
    }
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

  @override
  Widget build(BuildContext context) {
    return Consumer<YtStreamProvider>(
      builder: (context, provider, _) {
        final horizontalPadding =
            MediaQuery.sizeOf(context).width < 600 ? 0.0 : 32.0;
        final hasPlayer = provider.nowPlaying != null;
        final bottomInset = hasPlayer ? _playerHeight + 8 : 16.0;

        return Stack(
          children: [
            // ---- The ONE scrollable: everything lives inside it ----
            Positioned.fill(
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(
                  scrollbars: false, // we draw our own below
                  dragDevices: {
                    PointerDeviceKind.touch,
                    PointerDeviceKind.mouse,
                    PointerDeviceKind.stylus,
                    PointerDeviceKind.trackpad,
                    PointerDeviceKind.unknown,
                  },
                ),
                child: Scrollbar(
                  controller: _scrollController,
                  thumbVisibility: true,
                  interactive: true,
                  thickness: 14,
                  radius: const Radius.circular(7),
                  child: CustomScrollView(
                    controller: _scrollController,
                    primary: false,
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                        child: _buildSearchRow(provider),
                      ),
                      if (widget.showPlaylistLoader)
                        SliverToBoxAdapter(
                          child: _buildPlaylistRow(provider),
                        ),
                      if (provider.playlistTitle != null)
                        SliverToBoxAdapter(
                          child: _buildPlaylistHeader(provider),
                        ),
                      if (provider.error != null)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 4),
                            child: Text(
                              provider.error!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ),
                        ),
                      if (provider.results.isEmpty && !provider.isSearching)
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 48),
                            child: Center(
                              child: Text(
                                'Wa orin lati gbọ',
                                style: TextStyle(color: Colors.grey[500]),
                              ),
                            ),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: EdgeInsets.symmetric(
                              horizontal: horizontalPadding),
                          sliver: SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, index) {
                                final track = provider.results[index];
                                final active = provider.nowPlaying?.videoId ==
                                    track.videoId;
                                final downloading =
                                    provider.isDownloading(track.videoId);
                                final downloaded =
                                    provider.isDownloaded(track.videoId);

                                return StreamTrackTile(
                                  track: track,
                                  isActive: active,
                                  isPlaying: active && provider.isPlaying,
                                  onTap: () => _onTrackTap(provider, track),
                                  isDownloading: downloading,
                                  isDownloaded: downloaded,
                                  onDownload: () async {
                                    try {
                                      await provider.downloadTrack(track);
                                      if (!mounted) return;
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content:
                                              Text('Saved “${track.title}”'),
                                        ),
                                      );
                                    } catch (e) {
                                      if (!mounted) return;
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text('Download failed: $e'),
                                        ),
                                      );
                                    }
                                  },
                                );
                              },
                              childCount: provider.results.length,
                            ),
                          ),
                        ),
                      // Room so the overlay player never covers the last item.
                      SliverToBoxAdapter(child: SizedBox(height: bottomInset)),
                    ],
                  ),
                ),
              ),
            ),

            // ---- Click-to-scroll buttons (work with the on-screen dot) ----
            Positioned(
              right: 28,
              bottom: bottomInset + 8,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FloatingActionButton.small(
                    heroTag: 'scroll_up',
                    onPressed: () => _scrollByPage(-1),
                    child: const Icon(Icons.keyboard_arrow_up),
                  ),
                  const SizedBox(height: 8),
                  FloatingActionButton.small(
                    heroTag: 'scroll_down',
                    onPressed: () => _scrollByPage(1),
                    child: const Icon(Icons.keyboard_arrow_down),
                  ),
                ],
              ),
            ),

            // ---- Player as a pure overlay: takes no layout space ----
            if (hasPlayer)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                // height: _playerHeight,
                child: _NowPlayingBar(provider: provider),
              ),
          ],
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Playlist header — title + "Download all" / progress
  // ---------------------------------------------------------------------------
  Widget _buildPlaylistHeader(YtStreamProvider provider) {
    final allDownloaded = provider.results.isNotEmpty &&
        provider.results.every((t) => provider.isDownloaded(t.videoId));

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              provider.playlistTitle!,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
            ),
          ),
          if (provider.isDownloadingPlaylist)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    value: provider.playlistTotal == 0
                        ? null
                        : provider.playlistCompleted / provider.playlistTotal,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${provider.playlistCompleted}/${provider.playlistTotal}'
                  '${provider.playlistFailed > 0 ? ' (${provider.playlistFailed}✗)' : ''}',
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            )
          else if (allDownloaded)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(Icons.download_done, color: Colors.greenAccent, size: 18),
                SizedBox(width: 6),
                Text('All saved', style: TextStyle(fontSize: 12)),
              ],
            )
          else
            FilledButton.tonalIcon(
              icon: const Icon(Icons.download, size: 18),
              label: Text(
                provider.results.isEmpty
                    ? 'Download all'
                    : 'Download all (${provider.results.where((t) => !provider.isDownloaded(t.videoId)).length})',
              ),
              onPressed: provider.results.isEmpty
                  ? null
                  : () async {
                      final missing = provider.results
                          .where((t) => !provider.isDownloaded(t.videoId))
                          .toList();
                      if (missing.isEmpty) return;
                      try {
                        await provider.downloadPlaylist(missing);
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Playlist saved '
                              '(${provider.playlistCompleted}/'
                              '${provider.playlistTotal})',
                            ),
                          ),
                        );
                      } catch (e) {
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                              content: Text('Playlist download failed: $e')),
                        );
                      }
                    },
            ),
        ],
      ),
    );
  }

  Widget _buildSearchRow(YtStreamProvider provider) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _queryController,
              decoration: InputDecoration(
                hintText: 'Wa orin lori YT…',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                isDense: true,
              ),
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _runSearch(provider),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            onPressed: provider.isSearching ? null : () => _runSearch(provider),
            icon: provider.isSearching
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.search),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaylistRow(YtStreamProvider provider) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _playlistController,
              decoration: InputDecoration(
                hintText:
                    'URL tàbí ID àkójọ orin (àdáni ìwọ̀fún ni ó dára pẹ̀lú ìjẹ́rìí)',
                prefixIcon: const Icon(Icons.queue_music),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                isDense: true,
              ),
              textInputAction: TextInputAction.go,
              onSubmitted: (_) => _runPlaylistLoad(provider),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            onPressed: provider.isLoadingPlaylist
                ? null
                : () => _runPlaylistLoad(provider),
            icon: provider.isLoadingPlaylist
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.queue_music),
          ),
        ],
      ),
    );
  }
}

class _NowPlayingBar extends StatefulWidget {
  final YtStreamProvider provider;

  const _NowPlayingBar({required this.provider});

  @override
  State<_NowPlayingBar> createState() => _NowPlayingBarState();
}

class _NowPlayingBarState extends State<_NowPlayingBar> {
  bool _expanded = true;

  YtStreamProvider get provider => widget.provider;

  String _format(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final track = provider.nowPlaying!;
    final total = provider.duration ?? Duration.zero;
    final maxMs =
        total.inMilliseconds > 0 ? total.inMilliseconds.toDouble() : 1.0;

    return Material(
      elevation: 8,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: AnimatedSize(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding:
              EdgeInsets.fromLTRB(16, _expanded ? 8 : 4, 16, _expanded ? 8 : 4),
          child: _expanded
              ? _buildExpanded(track, total, maxMs)
              : _buildCollapsed(total),
        ),
      ),
    );
  }

  Widget _buildExpanded(YtStreamTrack track, Duration total, double maxMs) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    track.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.grey[400], fontSize: 13),
                  ),
                ],
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.keyboard_arrow_down),
              tooltip: 'Collapse',
              onPressed: () => setState(() => _expanded = false),
            ),
          ],
        ),
        Slider(
          value: provider.position.inMilliseconds
              .clamp(0, maxMs.toInt())
              .toDouble(),
          max: maxMs,
          onChanged: total.inMilliseconds > 0
              ? (v) => provider.seek(Duration(milliseconds: v.round()))
              : null,
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(_format(provider.position),
                style: const TextStyle(fontSize: 12)),
            Row(
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    provider.isPlaying ? Icons.pause : Icons.play_arrow,
                  ),
                  onPressed: () => provider.togglePlayPause(),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.stop),
                  onPressed: () => provider.stop(),
                ),
              ],
            ),
            Text(
              total.inMilliseconds > 0 ? _format(total) : '--:--',
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCollapsed(Duration total) {
    final maxMs =
        total.inMilliseconds > 0 ? total.inMilliseconds.toDouble() : 1.0;

    return Row(
      children: [
        // Timestamp: always visible on the left
        SizedBox(
          width: 76,
          child: Text(
            '${_format(provider.position)}/${total.inMilliseconds > 0 ? _format(total) : '--:--'}',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.visible,
            style: const TextStyle(
              fontSize: 11,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),

        // Seek bar
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 2,
              thumbShape: const RoundSliderThumbShape(
                enabledThumbRadius: 5,
              ),
              overlayShape: const RoundSliderOverlayShape(
                overlayRadius: 10,
              ),
            ),
            child: Slider(
              value: provider.position.inMilliseconds
                  .clamp(0, maxMs.toInt())
                  .toDouble(),
              max: maxMs,
              onChanged: total.inMilliseconds > 0
                  ? (v) => provider.seek(
                        Duration(milliseconds: v.round()),
                      )
                  : null,
            ),
          ),
        ),

        // Play / pause
        IconButton(
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints(
            minWidth: 36,
            minHeight: 36,
          ),
          padding: EdgeInsets.zero,
          icon: Icon(
            provider.isPlaying ? Icons.pause : Icons.play_arrow,
            size: 20,
          ),
          onPressed: () => provider.togglePlayPause(),
        ),

        // Expand
        IconButton(
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints(
            minWidth: 36,
            minHeight: 36,
          ),
          padding: EdgeInsets.zero,
          icon: const Icon(Icons.keyboard_arrow_up, size: 20),
          tooltip: 'Expand',
          onPressed: () => setState(() => _expanded = true),
        ),
      ],
    );
  }
}
