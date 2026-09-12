// lib/models/music_model.dart
class Music {
  final String title;
  final String artist;
  final String album;
  final String genre;
  final int year;
  final String duration;
  final String filePath; // Local file path after download
  String youtubeUrl; // Will be auto-discovered if empty
  final bool isDownloaded;
  final String thumbnail;
  final int playCount;
  final DateTime lastPlayed;
  final String searchQuery; // Custom search query if needed

  Music({
    required this.title,
    required this.artist,
    required this.album,
    required this.genre,
    required this.year,
    required this.duration,
    this.filePath = '',
    this.youtubeUrl = '',
    this.isDownloaded = false,
    this.thumbnail = '',
    this.playCount = 0,
    DateTime? lastPlayed,
    this.searchQuery = '',
  }) : lastPlayed = lastPlayed ?? DateTime.now();

  factory Music.fromCsv(Map<String, dynamic> csvRow) {
    return Music(
      title: csvRow['title']?.toString() ?? '',
      artist: csvRow['artist']?.toString() ?? 'Unknown Artist',
      album: csvRow['album']?.toString() ?? 'Unknown Album',
      genre: csvRow['genre']?.toString() ?? 'Other',
      year: int.tryParse(csvRow['year']?.toString() ?? '0') ?? 0,
      duration: csvRow['duration']?.toString() ?? '0:00',
      youtubeUrl: csvRow['youtube_url']?.toString() ?? '',
      filePath: csvRow['file_path']?.toString() ?? '',
      isDownloaded: csvRow['is_downloaded']?.toString() == 'true',
      playCount: int.tryParse(csvRow['play_count']?.toString() ?? '0') ?? 0,
      searchQuery: csvRow['search_query']?.toString() ?? '',
      lastPlayed: csvRow['last_played'] != null
          ? DateTime.tryParse(csvRow['last_played'].toString()) ??
                DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toCsv() {
    return {
      'title': title,
      'artist': artist,
      'album': album,
      'genre': genre,
      'year': year.toString(),
      'duration': duration,
      'youtube_url': youtubeUrl,
      'file_path': filePath,
      'is_downloaded': isDownloaded ? 'true' : 'false',
      'play_count': playCount.toString(),
      'last_played': lastPlayed.toIso8601String(),
      'search_query': searchQuery,
    };
  }

  // Generate optimized search query for YouTube
  String getEffectiveSearchQuery() {
    if (searchQuery.isNotEmpty) {
      return searchQuery;
    }

    // Build smart search query
    List<String> queryParts = [];

    // Add title (remove common suffixes for better matching)
    String cleanTitle = title
        .replaceAll(RegExp(r'\(.*?\)'), '') // Remove parentheses content
        .replaceAll(RegExp(r'\[.*?\]'), '') // Remove bracket content
        .replaceAll(RegExp(r' - .*'), '') // Remove everything after " - "
        .replaceAll(RegExp(r' feat\..*'), '') // Remove "feat."
        .replaceAll(RegExp(r' ft\..*'), '') // Remove "ft."
        .trim();

    if (cleanTitle.isNotEmpty) {
      queryParts.add(cleanTitle);
    }

    // Add artist
    if (artist.isNotEmpty && artist != 'Unknown Artist') {
      queryParts.add(artist);
    }

    // Add "official" keywords for better results
    queryParts.add('official');
    queryParts.add('audio');

    // Add year for specificity
    if (year > 0) {
      queryParts.add(year.toString());
    }

    return queryParts.join(' ');
  }

  Music copyWith({
    String? title,
    String? artist,
    String? album,
    String? genre,
    int? year,
    String? duration,
    String? filePath,
    String? youtubeUrl,
    bool? isDownloaded,
    String? thumbnail,
    int? playCount,
    DateTime? lastPlayed,
    String? searchQuery,
  }) {
    return Music(
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      genre: genre ?? this.genre,
      year: year ?? this.year,
      duration: duration ?? this.duration,
      filePath: filePath ?? this.filePath,
      youtubeUrl: youtubeUrl ?? this.youtubeUrl,
      isDownloaded: isDownloaded ?? this.isDownloaded,
      thumbnail: thumbnail ?? this.thumbnail,
      playCount: playCount ?? this.playCount,
      lastPlayed: lastPlayed ?? this.lastPlayed,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }
}
