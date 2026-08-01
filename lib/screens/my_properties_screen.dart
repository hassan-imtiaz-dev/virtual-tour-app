import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import '../widgets/glass_box.dart';

class MyPropertiesScreen extends StatelessWidget {
  const MyPropertiesScreen({super.key});
  @override
  Widget build(BuildContext context) {
    String uid = FirebaseAuth.instance.currentUser?.uid ?? "";
    return AppBackground(
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, 10),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                "MY ADS",
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF00C2B2),
                  letterSpacing: 2,
                ),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder(
              stream: FirebaseDatabase.instance.ref("properties").orderByChild("userId").equalTo(uid).onValue,
              builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
                if (!snapshot.hasData || snapshot.data!.snapshot.value == null) {
                  return const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.home_work_outlined, size: 60, color: Colors.white30),
                        SizedBox(height: 15),
                        Text("Abhi koi ad nahi hai", style: TextStyle(color: Colors.white54, fontSize: 16)),
                      ],
                    ),
                  );
                }
                final rawValue = snapshot.data!.snapshot.value;
                Map data = {};
                if (rawValue is List) {
                  for (int i = 0; i < rawValue.length; i++) {
                    if (rawValue[i] != null) data[i.toString()] = rawValue[i];
                  }
                } else if (rawValue is Map) {
                  data = rawValue;
                }
                List entries = data.entries.toList();
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
                  itemCount: entries.length,
                  itemBuilder: (context, i) {
                    final key = entries[i].key;
                    final ad = entries[i].value;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      child: GlassBox(
                        padding: 0,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ClipRRect(
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(25)),
                              child: Image.network(
                                ad['image'] ?? "https://via.placeholder.com/300",
                                height: 160,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  height: 160,
                                  color: Colors.white10,
                                  child: const Icon(Icons.home, size: 60, color: Color(0xFF00C2B2)),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    ad['title'] ?? "No Title",
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white),
                                  ),
                                  const SizedBox(height: 5),
                                  Row(
                                    children: [
                                      const Icon(Icons.location_on, size: 14, color: Colors.white54),
                                      const SizedBox(width: 4),
                                      Text(ad['location'] ?? "", style: const TextStyle(color: Colors.white54, fontSize: 13)),
                                      const Spacer(),
                                      Text(
                                        "Rs. ${ad['price'] ?? '0'}",
                                        style: const TextStyle(color: Color(0xFF00C2B2), fontWeight: FontWeight.bold, fontSize: 14),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: ElevatedButton.icon(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: const Color(0xFF00C2B2),
                                            foregroundColor: Colors.white,
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                            padding: const EdgeInsets.symmetric(vertical: 10),
                                          ),
                                          icon: const Icon(Icons.edit, size: 16),
                                          label: const Text("Edit", style: TextStyle(fontWeight: FontWeight.bold)),
                                          onPressed: () => Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => EditAdScreen(adKey: key, adData: ad),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: ElevatedButton.icon(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.redAccent.withOpacity(0.85),
                                            foregroundColor: Colors.white,
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                            padding: const EdgeInsets.symmetric(vertical: 10),
                                          ),
                                          icon: const Icon(Icons.delete_outline, size: 16),
                                          label: const Text("Delete", style: TextStyle(fontWeight: FontWeight.bold)),
                                          onPressed: () async {
                                            final confirm = await showDialog<bool>(
                                              context: context,
                                              builder: (ctx) => AlertDialog(
                                                backgroundColor: const Color(0xFF0D1B2E),
                                                title: const Text("Delete Ad", style: TextStyle(color: Colors.white)),
                                                content: const Text("Kya aap ye ad delete karna chahte hain?", style: TextStyle(color: Colors.white70)),
                                                actions: [
                                                  TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Cancel", style: TextStyle(color: Colors.white54))),
                                                  TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text("Delete", style: TextStyle(color: Colors.redAccent))),
                                                ],
                                              ),
                                            );
                                            if (confirm == true) {
                                              FirebaseDatabase.instance.ref("properties/$key").remove();
                                            }
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class EditAdScreen extends StatefulWidget {
  final String adKey;
  final dynamic adData;
  const EditAdScreen({required this.adKey, required this.adData, super.key});
  @override
  State<EditAdScreen> createState() => _EditAdScreenState();
}

class _EditAdScreenState extends State<EditAdScreen> {
  late TextEditingController _title, _price, _location;
  final List<File> _newImages = [];
  List _existingImagesList = [];
  String _currentImageUrl = "";
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _title    = TextEditingController(text: widget.adData['title'] ?? "");
    _price    = TextEditingController(text: widget.adData['price'] ?? "");
    _location = TextEditingController(text: widget.adData['location'] ?? "");
    _currentImageUrl = widget.adData['image'] ?? "";
    _existingImagesList = widget.adData['imagesList'] != null ? List.from(widget.adData['imagesList']) : [];
    if (_existingImagesList.isEmpty && _currentImageUrl.isNotEmpty) {
      _existingImagesList.add({"url": _currentImageUrl});
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _price.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    if (source == ImageSource.gallery) {
      final List<XFile> pickedFiles = await picker.pickMultiImage();
      if (pickedFiles.isNotEmpty) {
        setState(() {
          for (var file in pickedFiles) {
            _newImages.add(File(file.path));
          }
        });
      }
    } else {
      final XFile? pickedFile = await picker.pickImage(source: source);
      if (pickedFile != null) {
        setState(() => _newImages.add(File(pickedFile.path)));
      }
    }
  }

  Widget _buildImageItem({String? networkUrl, File? file, VoidCallback? onRemove}) {
    return Stack(
      children: [
        Container(
          margin: const EdgeInsets.only(right: 10),
          width: 80, height: 80,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(10)),
          clipBehavior: Clip.hardEdge,
          child: networkUrl != null
              ? Image.network(networkUrl, fit: BoxFit.cover, errorBuilder: (_,__,___)=>Container(color: Colors.white10))
              : Image.file(file!, fit: BoxFit.cover),
        ),
        Positioned(
          top: 2, right: 12,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
              child: const Icon(Icons.close, size: 16, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _saveChanges() async {
    if (_title.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Title khali nahi hona chahiye!"), backgroundColor: Colors.redAccent));
      return;
    }
    setState(() => _saving = true);
    try {
      List finalImages = List.from(_existingImagesList);

      for (int i = 0; i < _newImages.length; i++) {
        var req = http.MultipartRequest('POST', Uri.parse('https://api.imgbb.com/1/upload?key=a807c4d32a229c8bcaf4318f9ade3aac'));
        req.files.add(await http.MultipartFile.fromPath('image', _newImages[i].path));
        var res = await req.send();
        var body = jsonDecode(await res.stream.bytesToString());
        if (body['data'] != null) finalImages.add({"url": body['data']['url']});
      }

      String mainImageUrl = finalImages.isNotEmpty ? finalImages[0]['url'] : _currentImageUrl;

      await FirebaseDatabase.instance.ref("properties/${widget.adKey}").update({
        "title":    _title.text.trim(),
        "price":    _price.text.trim(),
        "location": _location.text.trim(),
        "image":    mainImageUrl,
        "imagesList": finalImages,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("✅ Ad update ho gaya!"), backgroundColor: Color(0xFF00C2B2)),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e"), backgroundColor: Colors.redAccent),
        );
      }
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new, color: Color(0xFF00C2B2)),
                  onPressed: () => Navigator.pop(context),
                ),
                const Text(
                  "EDIT AD",
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF00C2B2), letterSpacing: 2),
                ),
              ],
            ),
            const SizedBox(height: 15),

            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => _pickImage(ImageSource.gallery),
                    child: Container(
                      width: 80, height: 80,
                      margin: const EdgeInsets.only(right: 10),
                      decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFF00C2B2))),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_photo_alternate, color: Color(0xFF00C2B2)),
                          Text("Add", style: TextStyle(color: Colors.white54, fontSize: 10))
                        ],
                      ),
                    ),
                  ),
                  ..._existingImagesList.asMap().entries.map((e) => _buildImageItem(
                    networkUrl: e.value['url'], 
                    onRemove: () => setState(() => _existingImagesList.removeAt(e.key))
                  )).toList(),
                  ..._newImages.asMap().entries.map((e) => _buildImageItem(
                    file: e.value, 
                    onRemove: () => setState(() => _newImages.removeAt(e.key))
                  )).toList(),
                ],
              ),
            ),
            const SizedBox(height: 20),

            GlassBox(
              child: Column(
                children: [
                  _buildField(_title, "Property Title", Icons.title),
                  const SizedBox(height: 15),
                  _buildField(_price, "Price (Rs.)", Icons.currency_rupee, keyboardType: TextInputType.number),
                  const SizedBox(height: 15),
                  _buildField(_location, "City / Location", Icons.location_on),
                ],
              ),
            ),
            const SizedBox(height: 25),

            SizedBox(
              width: double.infinity,
              height: 54,
              child: _saving
                  ? const Center(child: CircularProgressIndicator(color: Color(0xFF00C2B2)))
                  : ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF00C2B2),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                        elevation: 0,
                      ),
                      onPressed: _saveChanges,
                      icon: const Icon(Icons.save_rounded),
                      label: const Text("SAVE CHANGES", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildField(TextEditingController c, String hint, IconData icon, {TextInputType keyboardType = TextInputType.text}) {
    return TextField(
      controller: c,
      keyboardType: keyboardType,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Colors.white54),
        prefixIcon: Icon(icon, color: const Color(0xFF00C2B2)),
        filled: true,
        fillColor: Colors.white.withOpacity(0.06),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0xFF00C2B2), width: 1.5),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}
