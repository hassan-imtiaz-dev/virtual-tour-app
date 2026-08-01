import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:camera_360/camera_360.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:android_intent_plus/android_intent.dart';
import 'package:panorama_viewer/panorama_viewer.dart';
import '../widgets/glass_box.dart';
import 'main_navigation.dart';

class PropertyAddScreen extends StatefulWidget {
  const PropertyAddScreen({super.key});
  @override
  State<PropertyAddScreen> createState() => _PropertyAddScreenState();
}

class _PropertyAddScreenState extends State<PropertyAddScreen> {
  final t = TextEditingController(), p = TextEditingController(), l = TextEditingController(), desc = TextEditingController();
  final List<File> _images = [];
  bool up = false;
  LatLng pos = const LatLng(31.5204, 74.3587);
  GoogleMapController? mapController;

  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    if (source == ImageSource.gallery) {
      final List<XFile> pickedFiles = await picker.pickMultiImage();
      if (pickedFiles.isNotEmpty) {
        setState(() {
          for (var file in pickedFiles) {
            _images.add(File(file.path));
          }
        });
      }
    } else {
      final XFile? pickedFile = await picker.pickImage(source: source);
      if (pickedFile != null) {
        setState(() => _images.add(File(pickedFile.path)));
      }
    }
  }

  Future<void> _getCurrentLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }
    Position position = await Geolocator.getCurrentPosition();
    setState(() {
      pos = LatLng(position.latitude, position.longitude);
      mapController?.animateCamera(CameraUpdate.newLatLngZoom(pos, 15));
      _updateAddress(pos);
    });
  }

  Future<void> _updateAddress(LatLng p) async {
    try {
      List<Placemark> marks = await placemarkFromCoordinates(p.latitude, p.longitude);
      if(marks.isNotEmpty) setState(() => l.text = marks[0].locality ?? "");
    } catch(e) {
      debugPrint("Address update error: $e");
    }
  }

  void _openNativeCamera() async {
    try {
      if (Platform.isAndroid) {
        const intent = AndroidIntent(action: 'android.media.action.STILL_IMAGE_CAMERA');
        await intent.launch();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Native camera intent only supported on Android. Please open your camera app manually.")),
        );
      }
    } catch (e) {
      debugPrint("Error launching camera: $e");
    }
  }

  Widget _buildStepItem(IconData icon, String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF00C2B2).withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: const Color(0xFF00C2B2), size: 24),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 14)),
                Text(subtitle, style: const TextStyle(color: Colors.white60, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openPanoramaCapture() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => StatefulBuilder(
          builder: (context, setModalState) {
            double percent = 0;

            return Scaffold(
              backgroundColor: Colors.black,
              body: Stack(
                children: [
                  Camera360(
                    userCheckStitchingDuringCapture: false,
                    userLoadingText: "Panorama stitching ho raha hai...",
                    userHelperText: "Dot ke saath circle align karein",
                    userHelperTiltLeftText: "Phone Left jhukayein",
                    userHelperTiltRightText: "Phone Right jhukayein",
                    userSelectedCameraKey: 0,
                    cameraSelectorShow: true,
                    cameraSelectorInfoPopUpShow: true,
                    cameraNotReadyContent: const Center(
                      child: Text("Camera Error", style: TextStyle(color: Colors.white)),
                    ),
                    onCaptureEnded: (data) async {
                      if (data['success'] == true && data['panorama'] != null) {
                        XFile panorama = data['panorama'];
                        final result = await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PanoramaPreviewScreen(imagePath: panorama.path),
                          ),
                        );

                        if (result != null && result is String) {
                          setState(() => _images.add(File(result)));
                          if (mounted) Navigator.pop(context);
                        }
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text("Capture Failed"), backgroundColor: Colors.redAccent),
                        );
                      }
                    },
                    onProgressChanged: (progress) {
                      setModalState(() {
                        percent = progress / 100.0;
                      });
                      HapticFeedback.mediumImpact();
                    },
                  ),
                  IgnorePointer(
                    child: Center(
                      child: Container(
                        width: double.infinity,
                        height: 120,
                        decoration: BoxDecoration(
                          border: Border.symmetric(
                            horizontal: BorderSide(color: Colors.white.withOpacity(0.1), width: 1),
                          ),
                          color: Colors.white.withOpacity(0.02),
                        ),
                      ),
                    ),
                  ),
                  IgnorePointer(
                    child: Center(
                      child: Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          border: Border.all(color: const Color(0xFF00C2B2).withOpacity(0.5), width: 2),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Container(
                            width: 10, height: 10,
                            decoration: const BoxDecoration(color: Color(0xFF00C2B2), shape: BoxShape.circle),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 60, left: 20, right: 20,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                          decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white10)),
                          child: Row(
                            children: [
                              const Icon(Icons.panorama_horizontal_select, color: Color(0xFF00C2B2), size: 18),
                              const SizedBox(width: 8),
                              Text("${(percent * 100).toInt()}% Done", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                          decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white10)),
                          child: const Text("360° View", style: TextStyle(color: Colors.white70, fontSize: 12)),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    bottom: 40, left: 40, right: 40,
                    child: Column(
                      children: [
                        const Text("S-L-O-W-L-Y ROTATE YOUR BODY", style: TextStyle(color: Color(0xFF00C2B2), fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                        const SizedBox(height: 12),
                        Stack(
                          children: [
                            Container(
                              height: 6,
                              width: double.infinity,
                              decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(3)),
                            ),
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              height: 6,
                              width: (MediaQuery.of(context).size.width - 80) * percent,
                              decoration: BoxDecoration(
                                color: const Color(0xFF00C2B2),
                                borderRadius: BorderRadius.circular(3),
                                boxShadow: [BoxShadow(color: const Color(0xFF00C2B2).withOpacity(0.5), blurRadius: 10)],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    top: 50,
                    left: 20,
                    child: CircleAvatar(
                      backgroundColor: Colors.black54,
                      child: IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }
        ),
      ),
    );
  }

  void _showPanoramaInstructions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => GlassBox(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.auto_awesome_motion, size: 50, color: Color(0xFF00C2B2)),
              const SizedBox(height: 15),
              const Text("Capture 360° Panorama", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(height: 5),
              const Text("Asan tareeka (Easy Method)", style: TextStyle(color: Color(0xFF00C2B2), fontSize: 12)),
              const SizedBox(height: 25),
              _buildStepItem(Icons.vibration, "Steady Rakhein", "Phone ko bilkul seedha (upright) pakrein."),
              _buildStepItem(Icons.slow_motion_video, "Dheere Move Karein", "Dots ke upar camera layein aur thoda rukein."),
              _buildStepItem(Icons.rotate_right, "Full Circle", "Apne jism ko ghoomein, sirf hathon ko nahi."),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: Colors.white10),
                ),
                child: Column(
                  children: [
                    Row(
                      children: const [
                        Icon(Icons.lightbulb, color: Colors.amber, size: 20),
                        SizedBox(width: 10),
                        Expanded(child: Text("Tip: Agar 0.5x (Wide) camera hai to wo select karein, us se capture jaldi hoga.", style: TextStyle(color: Colors.white70, fontSize: 11))),
                      ],
                    ),
                    const Divider(color: Colors.white10, height: 15),
                    Row(
                      children: const [
                        Icon(Icons.info_outline, color: Color(0xFF00C2B2), size: 20),
                        SizedBox(width: 10),
                        Expanded(child: Text("Note: Seamless 360 ke liye pictures ka thora overlap hona zaroori hai.", style: TextStyle(color: Colors.white70, fontSize: 11))),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 25),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00C2B2),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                    elevation: 5,
                    shadowColor: const Color(0xFF00C2B2).withOpacity(0.5),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _openPanoramaCapture();
                  },
                  icon: const Icon(Icons.camera_rounded, size: 24),
                  label: const Text("START IN-APP CAPTURE", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFF00C2B2)),
                    foregroundColor: const Color(0xFF00C2B2),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _openNativeCamera();
                    showDialog(
                      context: context,
                      builder: (_) => AlertDialog(
                        backgroundColor: const Color(0xFF0D1B2E),
                        title: const Text("Native Camera Guide", style: TextStyle(color: Colors.white)),
                        content: const Text("1. Camera app mein 'Panorama' mode select karein.\n2. Pic capture karne ke baad wapas is app mein aayein.\n3. 'Gallery' button se wo photo select karein.", style: TextStyle(color: Colors.white70)),
                        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text("OK", style: TextStyle(color: Color(0xFF00C2B2))))],
                      ),
                    );
                  },
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: const Text("OPEN PHONE CAMERA (EASY)", style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(height: 15),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white10,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                      ),
                      onPressed: () { Navigator.pop(ctx); _pickImage(ImageSource.gallery); },
                      icon: const Icon(Icons.photo_library, color: Color(0xFF00C2B2)),
                      label: const Text("Gallery"),
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white10,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                      ),
                      onPressed: () { Navigator.pop(ctx); _pickImage(ImageSource.camera); },
                      icon: const Icon(Icons.camera_alt, color: Color(0xFF00C2B2)),
                      label: const Text("Photo"),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _publish() async {
    if (_images.isEmpty || t.text.isEmpty) return;
    setState(() => up = true);
    List<Map<String, String>> uploadedList = [];
    try {
      for (int i = 0; i < _images.length; i++) {
        var req = http.MultipartRequest('POST', Uri.parse('https://api.imgbb.com/1/upload?key=a807c4d32a229c8bcaf4318f9ade3aac'));
        req.files.add(await http.MultipartFile.fromPath('image', _images[i].path));
        var res = await req.send();
        var responseString = await res.stream.bytesToString();
        var decoded = jsonDecode(responseString);
        if(decoded['data'] != null) uploadedList.add({"url": decoded['data']['url']});
      }
      if (uploadedList.isEmpty) {
        if (mounted) {
           ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Failed to upload images. Please check your internet."), backgroundColor: Colors.redAccent));
           setState(() => up = false);
        }
        return;
      }
      
      final String myUid = FirebaseAuth.instance.currentUser?.uid ?? "";
      if (myUid.isEmpty) {
         if (mounted) {
           ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Error: User not logged in."), backgroundColor: Colors.redAccent));
           setState(() => up = false);
        }
        return;
      }

      await FirebaseDatabase.instance.ref("properties").push().set({
        "title": t.text.trim(), "price": p.text.trim(), "location": l.text.trim(),
        "description": desc.text.trim(),
        "image": uploadedList[0]['url'], "imagesList": uploadedList,
        "lat": pos.latitude, "lng": pos.longitude,
        "userId": myUid,
        "likes": 0,
        "postedAt": DateTime.now().millisecondsSinceEpoch,
      });
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNavigation()));
    } catch (e) { 
      if (mounted) setState(() => up = false);
      debugPrint("Publish error: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: GlassBox(child: Column(children: [
          const Text("UPLOAD PROPERTY", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Color(0xFF00C2B2), letterSpacing: 1.5)),
          const SizedBox(height: 15),
          GestureDetector(
            onTap: _showPanoramaInstructions,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(25),
              decoration: BoxDecoration(
                color: const Color(0xFF00C2B2).withOpacity(0.1),
                border: Border.all(color: const Color(0xFF00C2B2).withOpacity(0.5)),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: const [
                  Icon(Icons.panorama_horizontal, size: 40, color: Color(0xFF00C2B2)),
                  SizedBox(height: 10),
                  Text("Add 360° Panorama", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white)),
                  Text("Tap to capture or upload tour", style: TextStyle(color: Colors.white54, fontSize: 12)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 15),
          if (_images.isNotEmpty) 
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _images.asMap().entries.map((e) => Stack(
                  children: [
                    Container(
                      margin: const EdgeInsets.only(right: 10),
                      width: 80, height: 80,
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(10)),
                      clipBehavior: Clip.hardEdge,
                      child: Image.file(e.value, fit: BoxFit.cover),
                    ),
                    Positioned(
                      top: 2, right: 12,
                      child: GestureDetector(
                        onTap: () => setState(() => _images.removeAt(e.key)),
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                          child: const Icon(Icons.close, size: 16, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                )).toList(),
              ),
            ),
          _buildField(t, "Property Title", Icons.title),
          _buildField(p, "Price (Rs.)", Icons.currency_rupee, keyboardType: TextInputType.number),
          _buildField(l, "City/Location", Icons.location_on),
          const SizedBox(height: 10),
          TextField(
            controller: desc,
            maxLines: 4,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: "Property Description (e.g. rooms, features, condition...)",
              hintStyle: const TextStyle(color: Colors.white54, fontSize: 13),
              prefixIcon: const Padding(
                padding: EdgeInsets.only(bottom: 60),
                child: Icon(Icons.description_outlined, color: Color(0xFF00C2B2)),
              ),
              filled: true,
              fillColor: Colors.white10,
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: const BorderSide(color: Color(0xFF00C2B2), width: 1.5),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 15),
          ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00C2B2), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), onPressed: _getCurrentLocation, icon: const Icon(Icons.my_location), label: const Text("Pin Location", style: TextStyle(fontWeight: FontWeight.bold))),
          const SizedBox(height: 15),
          SizedBox(height: 180, child: ClipRRect(borderRadius: BorderRadius.circular(15), child: GoogleMap(initialCameraPosition: CameraPosition(target: pos, zoom: 12), onMapCreated: (c) => mapController = c, onTap: (n)=> setState(()=> pos = n), markers: {Marker(markerId: const MarkerId("1"), position: pos)}))),
          const SizedBox(height: 15),
          up ? const CircularProgressIndicator(color: Color(0xFF00C2B2)) : SizedBox(width: double.infinity, height: 50, child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00C2B2), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))), onPressed: _publish, child: const Text("PUBLISH AD", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)))),
        ])),
      ),
    );
  }

  Widget _buildField(TextEditingController c, String hint, IconData icon, {TextInputType keyboardType = TextInputType.text}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: c,
        keyboardType: keyboardType,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: Colors.white54),
          prefixIcon: Icon(icon, color: const Color(0xFF00C2B2)),
          filled: true,
          fillColor: Colors.white10,
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: const BorderSide(color: Color(0xFF00C2B2), width: 1.5)),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none)
        ),
      ),
    );
  }
}

class PanoramaPreviewScreen extends StatelessWidget {
  final String imagePath;
  const PanoramaPreviewScreen({required this.imagePath, super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PanoramaViewer(
            zoom: 1,
            minZoom: 0.5,
            maxZoom: 5,
            child: Image.file(File(imagePath)),
          ),
          Positioned(
            bottom: 40,
            left: 20, right: 20,
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white10,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                    ),
                    onPressed: () {
                      File(imagePath).delete();
                      Navigator.pop(context);
                    },
                    icon: const Icon(Icons.refresh),
                    label: const Text("Retake", style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF00C2B2),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                    ),
                    onPressed: () {
                      Navigator.pop(context, imagePath);
                    },
                    icon: const Icon(Icons.check_circle),
                    label: const Text("Save & Add", style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: 50,
            left: 20,
            child: const Text(
              "PREVIEW PANORAMA",
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold, letterSpacing: 1.2),
            ),
          ),
        ],
      ),
    );
  }
}
