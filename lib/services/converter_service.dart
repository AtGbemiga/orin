// import 'dart:async';
// import 'dart:io';

// import 'package:ffmpeg_kit_flutter_new_audio/ffmpeg_kit.dart';
// import 'package:ffmpeg_kit_flutter_new_audio/return_code.dart';
// import 'package:path_provider/path_provider.dart';
// import 'package:youtube_explode_dart/youtube_explode_dart.dart';

// /// Downloads YouTube audio and converts it to MP3.
// ///
// /// The important differences from the original implementation are:
// /// - Uses explicit YouTube client fallbacks.
// /// - Avoids blindly relying on one manifest client.
// /// - Does not allow the stream to hang forever.
// /// - Detects stalled downloads.
// /// - Reports actual download progress.
// /// - Cleans up temporary files.
// class ConverterService {
//   final YoutubeExplode _yt;

//   ConverterService(this._yt);

//   static const Duration manifestTimeout = Duration(seconds: 30);
//   static const Duration downloadTimeout = Duration(minutes: 5);
//   static const Duration stallTimeout = Duration(seconds: 30);

//   Future<ConverterDownloadResult> downloadMp3(
//     Video video,
//     String destinationPath, {
//     void Function(String status, double progress)? onProgress,
//   }) async {
//     String? tempPath;

//     try {
//       onProgress?.call('Fetching audio stream...', 0.02);

//       final manifest = await _getManifest(video);

//       if (manifest.audioOnly.isEmpty) {
//         throw Exception(
//           'YouTube returned no audio-only streams for "${video.title}".',
//         );
//       }

//       print('Available audio streams:');

//       for (final audio in manifest.audioOnly) {
//         print(
//           '  - ${audio.container.name} '
//           '${audio.bitrate.kiloBitsPerSecond.toStringAsFixed(0)} kbps '
//           '${audio.size.totalBytes} bytes',
//         );
//       }

//       final audioStreamInfo = _selectAudioStream(manifest.audioOnly);

//       print(
//         'Selected audio stream: '
//         '${audioStreamInfo.container.name} '
//         '${audioStreamInfo.bitrate.kiloBitsPerSecond.toStringAsFixed(0)} kbps '
//         '${audioStreamInfo.size.totalBytes} bytes',
//       );

//       final totalBytes = audioStreamInfo.size.totalBytes;

//       if (totalBytes <= 0) {
//         throw Exception(
//           'YouTube returned an audio stream with an invalid content size.',
//         );
//       }

//       tempPath = await _createTempAudioPath(
//         audioStreamInfo.container.name,
//       );

//       onProgress?.call('Connecting to audio stream...', 0.04);

//       final stream = _yt.videos.streamsClient.get(audioStreamInfo);

//       onProgress?.call('Downloading audio...', 0.05);

//       await _downloadStream(
//         stream,
//         tempPath,
//         totalBytes: totalBytes,
//         onProgress: (downloadProgress) {
//           final overall = 0.05 + (downloadProgress * 0.60);

//           onProgress?.call(
//             'Downloading audio... '
//             '${(downloadProgress * 100).toStringAsFixed(0)}%',
//             overall,
//           );
//         },
//       );

//       final downloadedFile = File(tempPath);

//       final downloadedBytes = await downloadedFile.length();

//       print('Downloaded audio bytes: $downloadedBytes');

//       if (downloadedBytes == 0) {
//         throw Exception('YouTube audio download produced an empty file.');
//       }

//       onProgress?.call('Converting to MP3...', 0.70);

//       await _convertToMp3(
//         tempPath,
//         destinationPath,
//         onProgress: (progress) {
//           final overall = 0.70 + (progress * 0.29);
//           onProgress?.call('Converting to MP3...', overall);
//         },
//       );

//       final output = File(destinationPath);

//       if (!await output.exists()) {
//         throw Exception(
//           'MP3 conversion finished but the output file does not exist.',
//         );
//       }

//       final outputSize = await output.length();

//       if (outputSize == 0) {
//         throw Exception(
//           'MP3 conversion produced an empty output file.',
//         );
//       }

//       onProgress?.call('Download complete', 1.0);

//       return ConverterDownloadResult(
//         filePath: destinationPath,
//         title: video.title,
//         thumbnailUrl: video.thumbnails.highResUrl,
//       );
//     } catch (e) {
//       print('ConverterService error: $e');

//       if (tempPath != null) {
//         await _deleteFileQuietly(tempPath);
//       }

//       await _deleteFileQuietly(destinationPath);

//       rethrow;
//     }
//   }

//   Future<StreamManifest> _getManifest(Video video) async {
//     Exception? lastError;

//     final clients = <YoutubeApiClient>[
//       YoutubeApiClient.androidVr,
//       YoutubeApiClient.ios,
//     ];

//     for (final client in clients) {
//       try {
//         print('Trying YouTube client: $client');

//         final manifest = await _yt.videos.streamsClient.getManifest(
//           video.id,
//           ytClients: [client],
//         ).timeout(manifestTimeout);

//         if (manifest.audioOnly.isNotEmpty) {
//           print(
//             'Manifest succeeded with client: $client '
//             '(${manifest.audioOnly.length} audio streams)',
//           );

//           return manifest;
//         }

//         print(
//           'Client $client returned a manifest without audio streams.',
//         );
//       } catch (e) {
//         print(
//           'Manifest failed with client $client: $e',
//         );

//         lastError = Exception(
//           'Manifest request failed with client $client: $e',
//         );
//       }
//     }

//     throw lastError ??
//         Exception(
//           'Unable to obtain a YouTube audio manifest.',
//         );
//   }

//   StreamInfo _selectAudioStream(
//     Iterable<StreamInfo> audioStreams,
//   ) {
//     final streams = audioStreams.toList();

//     if (streams.isEmpty) {
//       throw Exception('No audio streams available.');
//     }

//     /*
//      * Don't automatically choose an enormous/highest bitrate stream.
//      *
//      * For a music downloader, 128-160 kbps Opus/M4A is already more
//      * than sufficient before MP3 conversion.
//      *
//      * Prefer a reasonably sized stream first, then fall back to the
//      * highest bitrate if necessary.
//      */

//     streams.sort(
//       (a, b) => a.bitrate.compareTo(b.bitrate),
//     );

//     StreamInfo? preferred;

//     for (final stream in streams) {
//       final bitrate = stream.bitrate.kiloBitsPerSecond;

//       if (bitrate >= 128 && bitrate <= 160) {
//         preferred = stream;
//         break;
//       }
//     }

//     if (preferred != null) {
//       return preferred;
//     }

//     return streams.last;
//   }

//   Future<String> _createTempAudioPath(
//     String containerName,
//   ) async {
//     final tempDir = await getTemporaryDirectory();

//     final extension = containerName.isEmpty ? 'tmp' : containerName;

//     return '${tempDir.path}/orin_audio_'
//         '${DateTime.now().millisecondsSinceEpoch}'
//         '.$extension';
//   }

//   Future<void> _downloadStream(
//     Stream<List<int>> stream,
//     String destinationPath, {
//     required int totalBytes,
//     void Function(double progress)? onProgress,
//   }) async {
//     final file = File(destinationPath);

//     if (await file.exists()) {
//       await file.delete();
//     }

//     final sink = file.openWrite();

//     int downloaded = 0;
//     DateTime lastDataAt = DateTime.now();
//     DateTime lastProgressAt = DateTime.now();

//     Timer? watchdog;

//     try {
//       watchdog = Timer.periodic(
//         const Duration(seconds: 5),
//         (_) {
//           final now = DateTime.now();

//           final timeSinceData = now.difference(lastDataAt);

//           if (timeSinceData >= stallTimeout) {
//             print(
//               'Download stalled for '
//               '${timeSinceData.inSeconds}s',
//             );
//           }

//           final timeSinceProgress = now.difference(lastProgressAt);

//           if (timeSinceProgress >= stallTimeout) {
//             print(
//               'Download has not reported progress for '
//               '${timeSinceProgress.inSeconds}s',
//             );
//           }
//         },
//       );

//       await stream.timeout(
//         stallTimeout,
//         onTimeout: (sink) {
//           sink.addError(
//             TimeoutException(
//               'YouTube audio stream stalled for '
//               '${stallTimeout.inSeconds} seconds.',
//             ),
//           );

//           sink.close();
//         },
//       ).forEach((chunk) {
//         lastDataAt = DateTime.now();

//         sink.add(chunk);

//         downloaded += chunk.length;

//         if (totalBytes > 0) {
//           final progress = (downloaded / totalBytes).clamp(0.0, 1.0);

//           lastProgressAt = DateTime.now();

//           onProgress?.call(progress);

//           print(
//             'Audio download: '
//             '${(progress * 100).toStringAsFixed(1)}% '
//             '($downloaded / $totalBytes)',
//           );
//         }
//       }).timeout(downloadTimeout);
//     } finally {
//       watchdog?.cancel();
//       await sink.close();
//     }

//     if (downloaded == 0) {
//       throw Exception(
//         'Audio download returned no data.',
//       );
//     }

//     print(
//       'Audio download finished: '
//       '$downloaded bytes',
//     );
//   }

//   Future<void> _convertToMp3(
//     String inputPath,
//     String outputPath, {
//     void Function(double progress)? onProgress,
//   }) async {
//     final output = File(outputPath);

//     if (await output.exists()) {
//       await output.delete();
//     }

//     /*
//      * Use VBR MP3 quality 2.
//      */
//     final command = '-y '
//         '-i "$inputPath" '
//         '-vn '
//         '-codec:a libmp3lame '
//         '-qscale:a 2 '
//         '"$outputPath"';

//     print('Running FFmpeg conversion...');

//     onProgress?.call(0.05);

//     final session = await FFmpegKit.execute(command);

//     onProgress?.call(0.90);

//     final returnCode = await session.getReturnCode();

//     try {
//       await File(inputPath).delete();
//     } catch (_) {
//       // Best effort cleanup.
//     }

//     if (!ReturnCode.isSuccess(returnCode)) {
//       final logs = await session.getAllLogsAsString();

//       throw Exception(
//         'MP3 conversion failed'
//         '${logs == null || logs.isEmpty ? '' : ': $logs'}',
//       );
//     }

//     print('FFmpeg conversion completed.');

//     onProgress?.call(1.0);
//   }

//   Future<void> _deleteFileQuietly(
//     String path,
//   ) async {
//     try {
//       final file = File(path);

//       if (await file.exists()) {
//         await file.delete();
//       }
//     } catch (_) {
//       // Best effort cleanup.
//     }
//   }
// }

// class ConverterDownloadResult {
//   final String filePath;
//   final String title;
//   final String thumbnailUrl;

//   const ConverterDownloadResult({
//     required this.filePath,
//     required this.title,
//     required this.thumbnailUrl,
//   });
// }
