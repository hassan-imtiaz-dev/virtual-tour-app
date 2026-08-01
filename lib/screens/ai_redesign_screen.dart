import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:panorama_viewer/panorama_viewer.dart';
import '../widgets/glass_box.dart';
import '../services/video_processing_service.dart';
import '../services/stitching_service.dart';

class AIRedesignScreen extends StatefulWidget {
  const AIRedesignScreen({super.key});
  @override
  State<AIRedesignScreen> createState() => _AIRedesignScreenState();
}

class _AIRedesignScreenState extends State<AIRedesignScreen> {
  File? _videoFile;
  bool _isProcessing = false;
  String _status = "Select a 360° video to start stitching";
  String? _stitchedImagePath;

  Future<void> _pickVideo() async {
    final pickedFile = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() {
        _videoFile = File(pickedFile.path);
        _stitchedImagePath = null;
        _status = "Video selected: ${pickedFile.name}";
      });
    }
  }

  Future<void> _processVideo() async {
    if (_videoFile == null) return;

    setState(() {
      _isProcessing = true;
      _status = "Phase 1: Extracting frames from video...";
    });

    try {
      final frames = await VideoProcessingService.extractFrames(_videoFile!.path);
      
      if (frames == null || frames.isEmpty) {
        setState(() {
          _isProcessing = false;
          _status = "Error: Could not extract frames from video.";
        });
        return;
      }

      setState(() {
        _status = "Phase 2: Stitching ${frames.length} frames using OpenCV...";
      });

      final resultPath = await StitchingService.stitchImages(frames);

      if (resultPath == null || resultPath.startsWith("Error")) {
        setState(() {
          _isProcessing = false;
          _status = "Error: $resultPath";
        });
      } else {
        setState(() {
          _isProcessing = false;
          _stitchedImagePath = resultPath;
          _status = "Phase 3: Panorama ready!";
        });
      }
    } catch (e) {
      setState(() {
        _isProcessing = false;
        _status = "Error: $e";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const Icon(Icons.panorama_horizontal_select, size: 60, color: Color(0xFF00C2B2)),
            const SizedBox(height: 10),
            const Text(
              "360° PANORAMA CREATOR",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Color(0xFF00C2B2),
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 30),
            
            Container(
              height: 300,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.white10,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFF00C2B2).withOpacity(0.3)),
              ),
              child: _stitchedImagePath != null
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: PanoramaViewer(
                        child: Image.file(File(_stitchedImagePath!)),
                      ),
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (_isProcessing)
                          const CircularProgressIndicator(color: Color(0xFF00C2B2))
                        else
                          const Icon(Icons.videocam_outlined, size: 50, color: Color(0xFF00C2B2)),
                        const SizedBox(height: 20),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Text(
                            _status,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ),
                      ],
                    ),
            ),
            const SizedBox(height: 30),

            if (!_isProcessing && _stitchedImagePath == null)
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00C2B2),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  ),
                  onPressed: _pickVideo,
                  icon: const Icon(Icons.video_library, color: Colors.white),
                  label: const Text("SELECT VIDEO", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                ),
              ),
            
            if (_videoFile != null && !_isProcessing && _stitchedImagePath == null)
              Padding(
                padding: const EdgeInsets.only(top: 20),
                child: SizedBox(
                  width: double.infinity,
                  height: 55,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white12,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                    ),
                    onPressed: _processVideo,
                    icon: const Icon(Icons.auto_awesome, color: Color(0xFF00C2B2)),
                    label: const Text("STITCH PANORAMA", style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF00C2B2))),
                  ),
                ),
              ),

            if (_stitchedImagePath != null)
              Padding(
                padding: const EdgeInsets.only(top: 20),
                child: Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 55,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white12,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                          ),
                          onPressed: () => setState(() {
                            _videoFile = null;
                            _stitchedImagePath = null;
                            _status = "Select a 360° video to start stitching";
                          }),
                          icon: const Icon(Icons.refresh, color: Colors.white70),
                          label: const Text("START OVER", style: TextStyle(color: Colors.white70)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            
            const SizedBox(height: 20),
            const GlassBox(
              child: Text(
                "Tip: Slow, steady 360° videos work best for high-quality panorama stitching.",
                style: TextStyle(fontSize: 12, color: Colors.white54, fontStyle: FontStyle.italic),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
