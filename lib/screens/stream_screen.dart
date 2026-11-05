import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  final _queryController = TextEditingController();
  final _playlistController = TextEditingController(
    text: 'PLuOltQm7RKqIkeVx7p7uoLEpWcvkuCojs',
  );

  final _listFocusNode = FocusNode();
  final _listScrollController = ScrollController();

  @override
  void dispose() {
    _listFocusNode.dispose();
    _listScrollController.dispose();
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
    if (provider.nowPlaying?.videoId == track.videoId && provider.isPlaying) {
      await provider.togglePlayPause();
      return;
    }
    if (provider.nowPlaying?.videoId == track.videoId && !provider.isPlaying) {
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

  void _scrollBy(double delta) {
    if (!_listScrollController.hasClients) return;
    final position = _listScrollController.position;
    final target = (_listScrollController.offset + delta)
        .clamp(0.0, position.maxScrollExtent);
    _listScrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
    );
  }

  // Detect whether a text field currently owns focus, so we don't hijack
  // arrow keys while the user is typing.
  bool get _isTyping {
    final ctx = FocusManager.instance.primaryFocus?.context;
    if (ctx == null) return false;
    return ctx.widget is EditableText ||
        ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<YtStreamProvider>(
      builder: (context, provider, _) {
        final horizontalPadding =
            MediaQuery.sizeOf(context).width < 600 ? 0.0 : 32.0;

        return Shortcuts(
          shortcuts: const <ShortcutActivator, Intent>{
            SingleActivator(LogicalKeyboardKey.arrowDown): _ScrollListIntent(1),
            SingleActivator(LogicalKeyboardKey.arrowUp): _ScrollListIntent(-1),
            SingleActivator(LogicalKeyboardKey.pageDown): _ScrollListIntent(5),
            SingleActivator(LogicalKeyboardKey.pageUp): _ScrollListIntent(-5),
          },
          child: Actions(
            actions: <Type, Action<Intent>>{
              _ScrollListIntent: CallbackAction<_ScrollListIntent>(
                onInvoke: (intent) {
                  // If a text field is focused, let it handle the keys
                  // (though arrows aren't used by text fields, this is
                  // future-proofing; the shortcut would otherwise swallow
                  // them).
                  if (_isTyping) return null;
                  _scrollBy(intent.pages * 80.0);
                  return null;
                },
              ),
            },
            child: Focus(
              // A focus scope that owns the shortcuts for the whole screen.
              // It doesn't need to hold focus itself.
              canRequestFocus: false,
              skipTraversal: true,
              child: Column(
                children: [
                  Padding(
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
                          onPressed: provider.isSearching
                              ? null
                              : () => _runSearch(provider),
                          icon: provider.isSearching
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.search),
                        ),
                      ],
                    ),
                  ),
                  if (widget.showPlaylistLoader)
                    Padding(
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
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  )
                                : const Icon(Icons.queue_music),
                          ),
                        ],
                      ),
                    ),
                  if (provider.playlistTitle != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          provider.playlistTitle!,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ),
                  if (provider.error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        provider.error!,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error),
                      ),
                    ),
                  if (provider.nowPlaying != null)
                    _NowPlayingBar(provider: provider),
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _listFocusNode.requestFocus(),
                      child: Focus(
                        focusNode: _listFocusNode,
                        canRequestFocus: true,
                        child: provider.results.isEmpty && !provider.isSearching
                            ? Padding(
                                padding: EdgeInsets.symmetric(
                                    horizontal: horizontalPadding),
                                child: Center(
                                  child: Text(
                                    'Wa orin lati gbọ',
                                    style: TextStyle(color: Colors.grey[500]),
                                  ),
                                ),
                              )
                            : ListView.builder(
                                controller: _listScrollController,
                                padding: EdgeInsets.symmetric(
                                    horizontal: horizontalPadding),
                                itemCount: provider.results.length,
                                itemBuilder: (context, index) {
                                  final track = provider.results[index];
                                  final active = provider.nowPlaying?.videoId ==
                                      track.videoId;
                                  return StreamTrackTile(
                                    track: track,
                                    isActive: active,
                                    isPlaying: active && provider.isPlaying,
                                    onTap: () => _onTrackTap(provider, track),
                                  );
                                },
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Intent used to scroll the results list via keyboard.
class _ScrollListIntent extends Intent {
  /// Positive = down, negative = up. Magnitude scales the scroll amount.
  final int pages;
  const _ScrollListIntent(this.pages);
}

class _NowPlayingBar extends StatelessWidget {
  final YtStreamProvider provider;

  const _NowPlayingBar({required this.provider});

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
      elevation: 4,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
                      icon: Icon(
                        provider.isPlaying ? Icons.pause : Icons.play_arrow,
                      ),
                      onPressed: () => provider.togglePlayPause(),
                    ),
                    IconButton(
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
        ),
      ),
    );
  }
}
