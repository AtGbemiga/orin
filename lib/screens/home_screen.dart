import 'package:flutter/material.dart';
import 'package:orin/screens/mobile_downloads_screen.dart';
import 'package:provider/provider.dart';

import '../providers/mobile_downloads_provider.dart';
import '../providers/music_provider.dart';
import '../providers/playlist_provider.dart';
import '../screens/player_screen.dart';
import '../screens/stream_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<MusicProvider>(context, listen: false).loadMusic();
    });
  }

  // Inside HomeScreen

  Future<void> _handleSync() async {
    final downloadProvider = context.read<MobileDownloadsProvider>();
    final playlistProvider = context.read<PlaylistProvider>();

    // 1. Push local playlist changes to server
    await playlistProvider.syncDirtyPlaylists();

    // 2. Pull new songs from server
    final hadNewSongs = await downloadProvider.syncWithSeaweed();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(hadNewSongs
            ? 'Tuntun ti gba sílẹ̀!'
            : 'Kò sí orin tuntun, ṣùgbọ́n a ti ṣàyẹ̀wò àwọn àkójọpọ̀'),
      ),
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

  @override
  Widget build(BuildContext context) {
    final downloadsProvider = context.watch<MobileDownloadsProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ẹrọ orin'),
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
      body: switch (_selectedIndex) {
        0 => const MobileDownloadsScreen(),
        1 => const PlayerScreen(),
        _ => const StreamScreen(),
      },
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.library_music),
            label: 'Ile ikawe',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.cloud),
            label: 'Afẹ́fẹ́',
          ),
        ],
      ),
    );
  }
}
