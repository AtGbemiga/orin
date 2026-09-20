// lib/screens/library_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/music_model.dart';
import '../providers/music_provider.dart';
import '../widgets/music_tile.dart';
import '../widgets/search_bar.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  String _selectedGenre = 'Gbogbo';

  @override
  Widget build(BuildContext context) {
    return Consumer<MusicProvider>(
      builder: (context, provider, child) {
        if (provider.isLoading && !provider.isDownloading) {
          return const Center(child: CircularProgressIndicator());
        }

        return Column(
          children: [
            // Search bar
            SearchBarWidget(
              onSearch: (query) {
                provider.searchMusic(query);
              },
            ),

            // Status bar
            if (provider.downloadStatus.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                color: provider.downloadStatus.contains('Failed')
                    ? Colors.red[900]
                    : Colors.blue[900],
                child: Row(
                  children: [
                    if (provider.downloadProgress > 0)
                      Expanded(
                        child: LinearProgressIndicator(
                          value: provider.downloadProgress,
                          backgroundColor: Colors.grey[700],
                        ),
                      ),
                    if (provider.downloadProgress > 0) const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        provider.downloadStatus,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),

            // Genre filter
            _buildGenreFilter(provider),

            // Batch actions
            _buildBatchActions(provider),

            // Music list
            Expanded(
              child: provider.musicList.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.music_off,
                            size: 64,
                            color: Colors.grey[400],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'No music found',
                            style: TextStyle(
                              fontSize: 18,
                              color: Colors.grey[400],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Add music to your library or download from YouTube',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey[500],
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      itemCount: provider.musicList.length,
                      itemBuilder: (context, index) {
                        final music = provider.musicList[index];
                        return MusicTile(
                          music: music,
                          isDownloading: provider.isMusicDownloading(music),
                          onTap: () {
                            provider.playMusic(music);
                          },
                          onDownload: () {
                            provider.downloadMusic(music);
                          },
                          onRemoveDownload: () {
                            // Remove downloaded file
                            _showRemoveDialog(
                              context,
                              provider,
                              provider.musicList[index],
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildGenreFilter(MusicProvider provider) {
    return Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: provider.genres.length,
        itemBuilder: (context, index) {
          String genre = provider.genres[index];
          bool isSelected = _selectedGenre == genre;

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: FilterChip(
              label: Text(genre),
              selected: isSelected,
              onSelected: (selected) {
                setState(() {
                  _selectedGenre = genre;
                });
                provider.filterByGenre(genre);
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildBatchActions(MusicProvider provider) {
    final undownloadedCount =
        provider.allMusic.where((m) => !m.isDownloaded).length;
    final downloadedCount =
        provider.allMusic.where((m) => m.isDownloaded).length;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          if (undownloadedCount > 0)
            Expanded(
              child: ElevatedButton.icon(
                onPressed: provider.isDownloading
                    ? null
                    : () {
                        final undownloaded = provider.allMusic
                            .where((m) => !m.isDownloaded)
                            .toList();
                        provider.batchDownload(undownloaded);
                      },
                icon: const Icon(Icons.download),
                label: Text('Ṣe igbasilẹ Gbogbo ($undownloadedCount)'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange[700],
                ),
              ),
            )
          else
            const Expanded(
              child: Text(
                'All tracks downloaded',
                style: TextStyle(color: Colors.grey),
              ),
            ),
          const SizedBox(width: 8),
          IconButton(
            onPressed: downloadedCount == 0
                ? null
                : () => _showClearDownloadsDialog(context, provider),
            icon: const Icon(Icons.delete_sweep),
            tooltip: downloadedCount == 0
                ? 'Ko si nkankan lati ko'
                : 'Ko gbogbo awọn igbasilẹ kuro ($downloadedCount)',
            color: Colors.red[700],
          ),
        ],
      ),
    );
  }

  void _showRemoveDialog(
    BuildContext context,
    MusicProvider provider,
    Music music,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove Download'),
        content: Text('Remove downloaded file for "${music.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              provider.removeDownload(music);
              Navigator.pop(context);
            },
            child: const Text('Remove'),
          ),
        ],
      ),
    );
  }

  void _showClearDownloadsDialog(BuildContext context, MusicProvider provider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear All Downloads'),
        content: const Text(
          'Eyi yoo yọ gbogbo awọn faili orin ti o gba lati ayelujara kuro. Tẹsiwaju?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fagilee'),
          ),
          TextButton(
            onPressed: () {
              provider.clearDownloads();
              Navigator.pop(context);
            },
            child: const Text('Ko Gbogbo'),
          ),
        ],
      ),
    );
  }
}
