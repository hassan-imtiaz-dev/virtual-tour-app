import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:panorama_viewer/panorama_viewer.dart';
import 'package:url_launcher/url_launcher.dart';
import '../widgets/glass_box.dart';
import 'chat_screen.dart';

class DetailScreen extends StatefulWidget {
  final dynamic p;
  final String propKey;
  const DetailScreen(this.p, {required this.propKey, super.key});
  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  String currentUrl = "";
  int currentRoomIndex = 0;
  DateTime? _lastTapTime;

  @override
  void initState() {
    super.initState();
    if (widget.p != null && widget.p is Map) {
      currentUrl = widget.p['image']?.toString() ?? "";
    }
  }

  void _onDoubleTapWalk() {
    if (widget.p == null || widget.p is! Map) return;
    List tourList = List.from(widget.p['imagesList'] ?? []);
    if (tourList.isEmpty) return;

    setState(() {
      currentRoomIndex = (currentRoomIndex + 1) % tourList.length;
      currentUrl = tourList[currentRoomIndex]['url'] ?? "";
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text("Walking forward..."),
          duration: Duration(milliseconds: 500),
          behavior: SnackBarBehavior.floating
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        child: Column(children: [
        Expanded(
          child: Listener(
            onPointerDown: (event) {
              final now = DateTime.now();
              if (_lastTapTime != null && now.difference(_lastTapTime!) < const Duration(milliseconds: 300)) {
                _onDoubleTapWalk();
                _lastTapTime = null;
              } else {
                _lastTapTime = now;
              }
            },
            child: Stack(
              children: [
                PanoramaViewer(
                  key: ValueKey(currentUrl),
                  zoom: 1,
                  minZoom: 0.5,
                  maxZoom: 5,
                  sensorControl: SensorControl.orientation,
                  child: Image.network(
                    currentUrl.isNotEmpty ? currentUrl : "https://via.placeholder.com/1",
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      return const Center(child: Icon(Icons.broken_image, size: 50, color: Colors.white30));
                    },
                  ),
                ),
                Positioned(
                  top: 10,
                  left: 10,
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
                if (widget.p != null && widget.p is Map && (widget.p['imagesList']?.length ?? 0) > 1)
                  Positioned(
                    left: 15,
                    top: 0, bottom: 0,
                    child: Center(
                      child: FloatingActionButton(
                        mini: true,
                        heroTag: "prevBtn",
                        backgroundColor: Colors.black45,
                        onPressed: () {
                          List tourList = List.from(widget.p['imagesList'] ?? []);
                          if (tourList.isEmpty) return;
                          setState(() {
                            currentRoomIndex = (currentRoomIndex - 1 + tourList.length) % tourList.length;
                            currentUrl = tourList[currentRoomIndex]['url'] ?? "";
                          });
                        },
                        child: const Icon(Icons.chevron_left, color: Colors.white, size: 30),
                      ),
                    ),
                  ),
                if (widget.p != null && widget.p is Map && (widget.p['imagesList']?.length ?? 0) > 1)
                  Positioned(
                    right: 15,
                    top: 0, bottom: 0,
                    child: Center(
                      child: FloatingActionButton(
                        mini: true,
                        heroTag: "nextBtn",
                        backgroundColor: Colors.black45,
                        onPressed: _onDoubleTapWalk,
                        child: const Icon(Icons.chevron_right, color: Colors.white, size: 30),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: GlassBox(
            child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Expanded(child: Text(widget.p['title'] ?? "Property", style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white), overflow: TextOverflow.ellipsis)),
                Text("Rs. ${widget.p['price']}", style: const TextStyle(color: Color(0xFF00C2B2), fontWeight: FontWeight.bold, fontSize: 18)),
              ]),
              const SizedBox(height: 10),
              const Text("(Double Tap screen to walk forward)", style: TextStyle(fontSize: 10, color: Color(0xFF00C2B2))),
              const SizedBox(height: 15),
              Row(children: [
                Expanded(child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00C2B2), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                    icon: const Icon(Icons.chat),
                    onPressed: () {
                      final user = FirebaseAuth.instance.currentUser;
                      if (user == null) {
                         ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Please login first")));
                         return;
                      }
                      String myId = user.uid;
                      String ownerId = widget.p['userId'] ?? "";
                      if(myId == ownerId) return;
                      List<String> ids = [myId, ownerId]; ids.sort();
                      String chatRoomId = "${widget.propKey}_${ids.join("_")}";
                      Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(
                        chatRoomId: chatRoomId,
                        receiverName: "Owner",
                        adTitle: widget.p['title'] ?? "Ad",
                        adImage: widget.p['image'] ?? "",
                        adKey: widget.propKey,
                        otherUid: ownerId,
                      )));
                    },
                    label: const Text("CHAT", style: TextStyle(fontWeight: FontWeight.bold))
                )),
                const SizedBox(width: 10),
                Expanded(child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.white10, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                    icon: const Icon(Icons.directions, color: Color(0xFF00C2B2)),
                    onPressed: () async => await launchUrl(Uri.parse("google.navigation:q=${widget.p['lat']},${widget.p['lng']}")),
                    label: const Text("ROUTE")
                )),
              ])
            ]),
          ),
        ),
        ]),
      ),
    );
  }
}
