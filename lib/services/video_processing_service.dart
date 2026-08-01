import 'package:flutter/foundation.dart';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';

import 'dart:io';
import 'package:path_provider/path_provider.dart';

class VideoProcessingService {
  static Future<List<String>?> extractFrames(String videoPath) async {
    final Directory tempDir = await getTemporaryDirectory();
    final String outputPath = '${tempDir.path}/frames_${DateTime.now().millisecondsSinceEpoch}';
    final Directory framesDir = Directory(outputPath);
    
    if (!await framesDir.exists()) {
      await framesDir.create(recursive: true);
    }

    // Extract 2 frames per second
    final String command = "-i $videoPath -vf fps=2 $outputPath/frame_%04d.jpg";
    
    debugPrint("Executing FFmpeg command: $command");
    
    final session = await FFmpegKit.execute(command);
    final returnCode = await session.getReturnCode();

    if (ReturnCode.isSuccess(returnCode)) {
      debugPrint("Frames extracted successfully to $outputPath");
      final List<FileSystemEntity> files = framesDir.listSync();
      return files.map((file) => file.path).toList()..sort();
    } else {
      debugPrint("FFmpeg failed with return code: $returnCode");
      return null;
    }
  }
}
