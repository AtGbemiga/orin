import 'package:flutter/material.dart';
import 'package:orin/screens/mobile_downloads_screen.dart';
import 'package:provider/provider.dart';
import '../providers/music_provider.dart';
import '../screens/player_screen.dart';
import '../screens/library_screen.dart';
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ẹrọ orin'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              Provider.of<MusicProvider>(context, listen: false).loadMusic();
            },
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
            icon: Icon(Icons.play_circle),
            label: 'Ẹrọ orin',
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
