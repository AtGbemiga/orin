import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:orin/providers/downloads_provider.dart';
import 'package:orin/providers/local_player_provider.dart';
import 'package:orin/providers/mobile_downloads_provider.dart';
import 'package:orin/providers/playlist_provider.dart';
import 'package:provider/provider.dart';
import 'providers/music_provider.dart';
import 'providers/yt_stream_provider.dart';
import 'screens/home_screen.dart';
import 'screens/web_stream_home.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = ThemeData(
      primarySwatch: Colors.blue,
      useMaterial3: true,
      brightness: Brightness.dark,
    );

    if (kIsWeb) {
      return MultiProvider(
        // Change this from ChangeNotifierProvider to MultiProvider
        providers: [
          ChangeNotifierProvider(create: (_) => YtStreamProvider()),
          ChangeNotifierProvider(create: (_) => DownloadsProvider()),
          ChangeNotifierProvider(create: (_) => PlaylistProvider()),
        ],
        child: MaterialApp(
          title: 'Ẹrọ orin — Afẹfẹ',
          theme: theme,
          home: const WebStreamHome(),
          debugShowCheckedModeBanner: false,
        ),
      );
    }

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => MusicProvider()),
        ChangeNotifierProvider(create: (_) => DownloadsProvider()),
        ChangeNotifierProvider(create: (_) => MobileDownloadsProvider()),
        ChangeNotifierProvider(create: (_) => LocalPlayerProvider()),
        ChangeNotifierProvider(create: (_) => YtStreamProvider()),
        ChangeNotifierProvider(create: (_) => PlaylistProvider()),
      ],
      child: MaterialApp(
        title: 'Orin',
        theme: theme,
        home: const HomeScreen(),
        debugShowCheckedModeBanner: false,
      ),
    );
  }
}
