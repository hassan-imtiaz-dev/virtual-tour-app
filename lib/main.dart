import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:panorama_viewer/panorama_viewer.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(brightness: Brightness.dark, fontFamily: 'sans-serif'),
      home: const SplashScreen(),
    );
  }
}

// ================= UI HELPERS =================
class AppBackground extends StatelessWidget {
  final Widget child;
  const AppBackground({required this.child, super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              image: DecorationImage(
                image: NetworkImage("https://images.unsplash.com/photo-1582268611958-ebfd161ef9cf?q=80&w=2070"),
                fit: BoxFit.cover,
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.black.withOpacity(0.4), const Color(0xFF0D1B2E).withOpacity(0.96)],
              ),
            ),
          ),
          SafeArea(child: child),
        ],
      ),
    );
  }
}

class GlassBox extends StatelessWidget {
  final Widget child;
  final double padding;
  const GlassBox({required this.child, this.padding = 20, super.key});
  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(25),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: EdgeInsets.all(padding),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.08),
            borderRadius: BorderRadius.circular(25),
            border: Border.all(color: Colors.white.withOpacity(0.15)),
          ),
          child: child,
        ),
      ),
    );
  }
}

// ================= 1. SPLASH SCREEN =================
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}
class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 3), () {
      if (FirebaseAuth.instance.currentUser != null) {
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNavigation()));
      } else {
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthScreen()));
      }
    });
  }
  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            Icon(Icons.home_work_rounded, size: 100, color: Color(0xFFFFD700)),
            SizedBox(height: 20),
            Text("Virtual Tour App", style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
            Text("Explore Properties in 360°", style: TextStyle(color: Colors.white54)),
          ],
        ),
      ),
    );
  }
}

// ================= 2. AUTH SCREEN =================
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}
class _AuthScreenState extends State<AuthScreen> {
  final _email = TextEditingController(), _pass = TextEditingController(), _name = TextEditingController();
  bool isLogin = true, loading = false;
  bool _showPassword = false;

  Future<void> _handleAuth() async {
    setState(() => loading = true);
    try {
      if (isLogin) {
        await FirebaseAuth.instance.signInWithEmailAndPassword(email: _email.text.trim(), password: _pass.text.trim());
      } else {
        UserCredential u = await FirebaseAuth.instance.createUserWithEmailAndPassword(email: _email.text.trim(), password: _pass.text.trim());
        await FirebaseDatabase.instance.ref("users/${u.user!.uid}").set({"name": _name.text.trim(), "email": _email.text.trim()});
      }
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNavigation()));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(30),
          child: GlassBox(
            child: Column(
              children: [
                Text(isLogin ? "Login" : "Register", style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                const SizedBox(height: 30),
                if (!isLogin) ...[_field(_name, "Full Name", Icons.person), const SizedBox(height: 15)],
                _field(_email, "Email", Icons.email),
                const SizedBox(height: 15),
                _field(_pass, "Password", Icons.lock, isPass: true),
                const SizedBox(height: 30),
                loading ? const CircularProgressIndicator() : Container(
                  width: double.infinity, height: 55,
                  decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF6A5AE0), Color(0xFF9086E9)]), borderRadius: BorderRadius.circular(15)),
                  child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.transparent, shadowColor: Colors.transparent), onPressed: _handleAuth, child: Text(isLogin ? "LOGIN" : "SIGN UP")),
                ),
                TextButton(onPressed: () => setState(() => isLogin = !isLogin), child: Text(isLogin ? "Create account" : "Back to Login", style: const TextStyle(color: Colors.white70))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(TextEditingController c, String h, IconData i, {bool isPass = false}) => TextField(
      controller: c,
      obscureText: isPass ? !_showPassword : false,
      decoration: InputDecoration(
          hintText: h,
          prefixIcon: Icon(i, color: Colors.white70),
          suffixIcon: isPass ? IconButton(
            icon: Icon(_showPassword ? Icons.visibility : Icons.visibility_off, color: Colors.white70),
            onPressed: () => setState(() => _showPassword = !_showPassword),
          ) : null,
          filled: true,
          fillColor: Colors.white10,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none)
      )
  );
}

// ================= 3. NAVIGATION =================
class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});
  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _idx = 0;
  String currentCity = "All";
  String searchQuery = "";
  final List<String> cityList = ["All", "Sargodha", "Lahore", "Islamabad", "Karachi", "Faisalabad"];

  late stt.SpeechToText _speech;
  bool _isListening = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _speech = stt.SpeechToText();
  }

  void _listen() async {
    if (!_isListening) {
      bool available = await _speech.initialize();
      if (available) {
        setState(() => _isListening = true);
        _speech.listen(onResult: (val) {
          setState(() {
            _searchController.text = val.recognizedWords;
            searchQuery = val.recognizedWords;
            if (val.finalResult) _isListening = false;
          });
        });
      }
    } else {
      setState(() => _isListening = false);
      _speech.stop();
    }
  }

  void _showCityDialog() {
    showDialog(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text("Select City"),
        backgroundColor: const Color(0xFF0D1B2E),
        children: cityList.map((c) => SimpleDialogOption(
          onPressed: () {
            setState(() => currentCity = c);
            Navigator.pop(context);
          },
          child: Text(c, style: TextStyle(color: currentCity == c ? Colors.amber : Colors.white)),
        )).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final _p = [
      PropertyList(filterCity: currentCity, query: searchQuery),
      const AIRedesignScreen(),
      const PropertyAddScreen(),
      const MyPropertiesScreen(),
      const UserProfileScreen()
    ];

    return Scaffold(
      extendBody: true,
      appBar: _idx == 0 ? AppBar(
        toolbarHeight: 80,
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: GlassBox(
          padding: 5,
          child: TextField(
            controller: _searchController,
            onChanged: (v) => setState(() => searchQuery = v),
            decoration: InputDecoration(
              hintText: _isListening ? "Listening..." : "Search properties...",
              prefixIcon: const Icon(Icons.search, color: Colors.amber),
              suffixIcon: IconButton(
                icon: Icon(_isListening ? Icons.mic : Icons.mic_none, color: _isListening ? Colors.red : Colors.white70),
                onPressed: _listen,
              ),
              border: InputBorder.none,
            ),
          ),
        ),
        actions: [IconButton(icon: const Icon(Icons.location_on, color: Colors.amber), onPressed: _showCityDialog)],
      ) : null,
      bottomNavigationBar: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: BottomNavigationBar(
            currentIndex: _idx, onTap: (i) => setState(() => _idx = i),
            type: BottomNavigationBarType.fixed, selectedItemColor: const Color(0xFFFFD700),
            unselectedItemColor: Colors.white54,
            backgroundColor: const Color(0xFF0D1B2E).withOpacity(0.8),
            items: const [
              BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
              BottomNavigationBarItem(icon: Icon(Icons.auto_awesome), label: "AI Design"),
              BottomNavigationBarItem(icon: Icon(Icons.add_box), label: "Post"),
              BottomNavigationBarItem(icon: Icon(Icons.list_alt), label: "Ads"),
              BottomNavigationBarItem(icon: Icon(Icons.person), label: "Profile"),
            ],
          ),
        ),
      ),
      body: _p[_idx],
    );
  }
}

// ================= 4. PROPERTY LIST =================
class PropertyList extends StatelessWidget {
  final String filterCity;
  final String query;
  const PropertyList({required this.filterCity, required this.query, super.key});

  @override
  Widget build(BuildContext context) {
    Query dbQuery = FirebaseDatabase.instance.ref("properties");
    if (filterCity != "All") dbQuery = dbQuery.orderByChild("location").equalTo(filterCity);

    return AppBackground(
      child: StreamBuilder(
        stream: dbQuery.onValue,
        builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
          if (!snapshot.hasData || snapshot.data!.snapshot.value == null) return Center(child: Text("No properties in $filterCity"));
          Map data = snapshot.data!.snapshot.value as Map;
          List items = data.entries.where((e) => e.value['title'].toString().toLowerCase().contains(query.toLowerCase())).toList();

          if (items.isEmpty) return const Center(child: Text("No matches found"));

          return ListView.builder(
            padding: const EdgeInsets.all(20),
            itemCount: items.length,
            itemBuilder: (context, i) {
              var p = items[i].value;
              return GestureDetector(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DetailScreen(p))),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 20),
                  child: GlassBox(padding: 0, child: Column(children: [
                    ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(25)), child: Image.network(p['image'] ?? "https://via.placeholder.com/150", height: 180, width: double.infinity, fit: BoxFit.cover)),
                    Padding(padding: const EdgeInsets.all(15), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(p['title'] ?? "No Title", style: const TextStyle(fontWeight: FontWeight.bold)),
                        Text(p['location'] ?? "No Location", style: const TextStyle(fontSize: 12, color: Colors.white54)),
                      ]),
                      Text("Rs. ${p['price'] ?? "0"}", style: const TextStyle(color: Colors.amber)),
                    ])),
                  ])),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// ================= 5. ADD PROPERTY (POST SCREEN - FIXED) =================
class PropertyAddScreen extends StatefulWidget {
  const PropertyAddScreen({super.key});
  @override
  State<PropertyAddScreen> createState() => _PropertyAddScreenState();
}

class _PropertyAddScreenState extends State<PropertyAddScreen> {
  final t = TextEditingController(), p = TextEditingController(), l = TextEditingController();
  List<File> _images = [];
  bool up = false;
  LatLng pos = const LatLng(31.5204, 74.3587); // Default Lahore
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
        setState(() {
          _images.add(File(pickedFile.path));
        });
      }
    }
  }

  // FIXED: Runtime Location Permission Handler
  Future<void> _getCurrentLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Please turn on GPS")));
      return;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Location permission denied")));
        return;
      }
    }

    try {
      Position position = await Geolocator.getCurrentPosition();
      setState(() {
        pos = LatLng(position.latitude, position.longitude);
        mapController?.animateCamera(CameraUpdate.newLatLngZoom(pos, 15));
        _updateAddress(pos);
      });
    } catch(e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
    }
  }

  Future<void> _updateAddress(LatLng p) async {
    try {
      List<Placemark> marks = await placemarkFromCoordinates(p.latitude, p.longitude);
      if(marks.isNotEmpty) setState(() => l.text = marks[0].locality ?? "");
    } catch(e) {}
  }

  Future<void> _publish() async {
    if (_images.isEmpty || t.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Please fill all details and add photos")));
      return;
    }
    setState(() => up = true);
    List<Map<String, String>> uploadedList = [];

    try {
      for (int i = 0; i < _images.length; i++) {
        var req = http.MultipartRequest('POST', Uri.parse('https://api.imgbb.com/1/upload?key=a807c4d32a229c8bcaf4318f9ade3aac'));
        req.files.add(await http.MultipartFile.fromPath('image', _images[i].path));
        var res = await req.send();
        var responseString = await res.stream.bytesToString();
        var decoded = jsonDecode(responseString);

        if(decoded['data'] != null) {
          uploadedList.add({"url": decoded['data']['url']});
        }
      }

      await FirebaseDatabase.instance.ref("properties").push().set({
        "title": t.text, "price": p.text, "location": l.text,
        "image": uploadedList[0]['url'],
        "imagesList": uploadedList,
        "lat": pos.latitude, "lng": pos.longitude,
        "userId": FirebaseAuth.instance.currentUser!.uid
      });
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNavigation()));
    } catch (e) {
      setState(() => up = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Upload Error: $e")));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: GlassBox(child: Column(children: [
          const Text("UPLOAD PROPERTY", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.amber)),
          const SizedBox(height: 15),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            ElevatedButton.icon(onPressed: () => _pickImage(ImageSource.camera), icon: const Icon(Icons.camera_alt), label: const Text("Camera")),
            ElevatedButton.icon(onPressed: () => _pickImage(ImageSource.gallery), icon: const Icon(Icons.photo_library), label: const Text("Gallery")),
          ]),
          const Padding(
            padding: EdgeInsets.only(top: 8.0),
            child: Text("Hint: Use Gallery for Panorama/360 photos", style: TextStyle(fontSize: 10, color: Colors.white54)),
          ),
          const SizedBox(height: 15),
          if(_images.isNotEmpty) SizedBox(
            height: 90,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _images.length,
              itemBuilder: (ctx, i) => Padding(
                padding: const EdgeInsets.only(right: 10),
                child: ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.file(_images[i], width: 70, height: 70, fit: BoxFit.cover)),
              ),
            ),
          ),
          TextField(controller: t, decoration: const InputDecoration(hintText: "Property Title (e.g. 5 Marla House)")),
          TextField(controller: p, decoration: const InputDecoration(hintText: "Price (Rs.)")),
          TextField(controller: l, decoration: const InputDecoration(hintText: "City/Location")),
          const SizedBox(height: 15),
          ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.amber, foregroundColor: Colors.black),
              onPressed: _getCurrentLocation, icon: const Icon(Icons.my_location), label: const Text("Pin Current Location")),
          const SizedBox(height: 15),
          SizedBox(height: 180, child: ClipRRect(borderRadius: BorderRadius.circular(15), child: GoogleMap(
              initialCameraPosition: CameraPosition(target: pos, zoom: 12),
              onMapCreated: (c) => mapController = c,
              onTap: (n)=> setState(()=> pos = n),
              markers: {Marker(markerId: const MarkerId("1"), position: pos)}
          ))),
          const SizedBox(height: 15),
          up ? const CircularProgressIndicator() : Container(
              width: double.infinity, height: 50,
              child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                  onPressed: _publish, child: const Text("PUBLISH AD", style: TextStyle(fontWeight: FontWeight.bold)))),
        ])),
      ),
    );
  }
}

// ================= 6. DETAIL SCREEN =================
class DetailScreen extends StatefulWidget {
  final dynamic p;
  const DetailScreen(this.p, {super.key});
  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  late String currentUrl;
  int currentRoomIndex = 0;

  @override
  void initState() {
    super.initState();
    currentUrl = widget.p['image'] ?? "";
  }

  void _handleDoubleTap() {
    List tourList = List.from(widget.p['imagesList'] ?? []);
    if (tourList.isEmpty) return;
    setState(() {
      currentRoomIndex = (currentRoomIndex + 1) % tourList.length;
      currentUrl = tourList[currentRoomIndex]['url'];
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Walking forward..."), duration: Duration(milliseconds: 500), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Column(children: [
        Expanded(
          child: GestureDetector(
            onDoubleTap: _handleDoubleTap,
            child: PanoramaViewer(
              key: ValueKey(currentUrl),
              sensorControl: SensorControl.orientation,
              child: Image.network(currentUrl, fit: BoxFit.contain),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: GlassBox(
            child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(widget.p['title'] ?? "Property", style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                Text("Rs. ${widget.p['price']}", style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
              ]),
              const SizedBox(height: 10),
              const Text("(Double Tap screen to walk forward)", style: TextStyle(fontSize: 10, color: Colors.amberAccent)),
              const SizedBox(height: 15),
              Row(children: [
                Expanded(child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6A5AE0)),
                    icon: const Icon(Icons.chat),
                    onPressed: () {
                      String myId = FirebaseAuth.instance.currentUser!.uid;
                      String ownerId = widget.p['userId'] ?? "";
                      if(myId == ownerId) return;
                      List<String> ids = [myId, ownerId]; ids.sort();
                      Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(chatRoomId: ids.join("_"), receiverName: widget.p['title'])));
                    },
                    label: const Text("CHAT")
                )),
                const SizedBox(width: 10),
                Expanded(child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                    icon: const Icon(Icons.directions),
                    onPressed: () async => await launchUrl(Uri.parse("google.navigation:q=${widget.p['lat']},${widget.p['lng']}")),
                    label: const Text("ROUTE")
                )),
              ])
            ]),
          ),
        )
      ]),
    );
  }
}

// ================= 7. CHAT SCREEN =================
class ChatScreen extends StatefulWidget {
  final String chatRoomId;
  final String receiverName;
  const ChatScreen({required this.chatRoomId, required this.receiverName, super.key});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}
class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _msg = TextEditingController();
  final String myUid = FirebaseAuth.instance.currentUser!.uid;
  void _send() {
    if (_msg.text.trim().isEmpty) return;
    FirebaseDatabase.instance.ref("chats/${widget.chatRoomId}").push().set({"sender": myUid, "text": _msg.text.trim(), "time": ServerValue.timestamp});
    _msg.clear();
  }
  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Column(children: [
        AppBar(title: Text(widget.receiverName), backgroundColor: Colors.transparent, elevation: 0),
        Expanded(child: StreamBuilder(
          stream: FirebaseDatabase.instance.ref("chats/${widget.chatRoomId}").onValue,
          builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
            if (!snapshot.hasData || snapshot.data!.snapshot.value == null) return const Center(child: Text("Start Chatting..."));
            Map data = snapshot.data!.snapshot.value as Map;
            var list = data.entries.toList()..sort((a,b) => b.value['time'].compareTo(a.value['time']));
            return ListView.builder(reverse: true, itemCount: list.length, itemBuilder: (context, i) {
              bool isMe = list[i].value['sender'] == myUid;
              return Align(alignment: isMe ? Alignment.centerRight : Alignment.centerLeft, child: Container(padding: const EdgeInsets.all(12), margin: const EdgeInsets.all(8), decoration: BoxDecoration(color: isMe ? const Color(0xFF6A5AE0) : Colors.white10, borderRadius: BorderRadius.circular(15)), child: Text(list[i].value['text'])));
            });
          },
        )),
        Padding(padding: const EdgeInsets.all(15), child: Row(children: [
          Expanded(child: GlassBox(padding: 5, child: TextField(controller: _msg, decoration: const InputDecoration(hintText: "Message...", border: InputBorder.none)))),
          const SizedBox(width: 10),
          FloatingActionButton(onPressed: _send, backgroundColor: Colors.amber, child: const Icon(Icons.send, color: Colors.black))
        ]))
      ]),
    );
  }
}

// ================= 8. AI REDESIGN SCREEN =================
class AIRedesignScreen extends StatefulWidget {
  const AIRedesignScreen({super.key});
  @override
  State<AIRedesignScreen> createState() => _AIRedesignScreenState();
}
class _AIRedesignScreenState extends State<AIRedesignScreen> {
  File? _selectedImage;
  String _aiAdvice = "Upload photo and get AI advice!";
  bool _loading = false;
  final String _apiKey = "AIzaSyAiR5vxV_od2COOTMT26MWmVIBJ-jLlva4";

  Future<void> _pickImage() async {
    final pickedFile = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (pickedFile != null) setState(() => _selectedImage = File(pickedFile.path));
  }

  void _analyzeDesign() async {
    if (_selectedImage == null) return;
    setState(() { _loading = true; _aiAdvice = "AI is thinking..."; });
    try {
      final model = GenerativeModel(model: 'gemini-1.5-flash-latest', apiKey: _apiKey);
      final imageBytes = await _selectedImage!.readAsBytes();
      final content = [Content.multi([TextPart("Suggest interior design for this room."), DataPart('image/jpeg', imageBytes)])];
      final response = await model.generateContent(content);
      setState(() { _aiAdvice = response.text ?? "No suggestions."; _loading = false; });
    } catch (e) { setState(() { _aiAdvice = "Error: $e"; _loading = false; }); }
  }

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(children: [
          const Icon(Icons.auto_awesome, size: 60, color: Colors.amber),
          const SizedBox(height: 10),
          const Text("AI INTERIOR DESIGNER", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 30),
          GestureDetector(
            onTap: _pickImage,
            child: Container(height: 250, width: double.infinity, decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(20)), child: _selectedImage == null ? const Icon(Icons.add_a_photo, size: 50) : ClipRRect(borderRadius: BorderRadius.circular(20), child: Image.file(_selectedImage!, fit: BoxFit.cover))),
          ),
          const SizedBox(height: 20),
          _loading ? const CircularProgressIndicator() : ElevatedButton(onPressed: _analyzeDesign, child: const Text("ANALYZE")),
          const SizedBox(height: 20),
          GlassBox(child: Text(_aiAdvice)),
        ]),
      ),
    );
  }
}

// ================= 9. MY ADS & PROFILE =================
class MyPropertiesScreen extends StatelessWidget {
  const MyPropertiesScreen({super.key});
  @override
  Widget build(BuildContext context) {
    String uid = FirebaseAuth.instance.currentUser!.uid;
    return AppBackground(
      child: StreamBuilder(
        stream: FirebaseDatabase.instance.ref("properties").orderByChild("userId").equalTo(uid).onValue,
        builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
          if (!snapshot.hasData || snapshot.data!.snapshot.value == null) return const Center(child: Text("No ads yet"));
          Map data = snapshot.data!.snapshot.value as Map;
          return ListView(padding: const EdgeInsets.all(20), children: data.entries.map((e) => Card(child: ListTile(leading: Image.network(e.value['image'] ?? "", width: 50), title: Text(e.value['title'] ?? "No Title"), trailing: IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => FirebaseDatabase.instance.ref("properties/${e.key}").remove())))).toList());
        },
      ),
    );
  }
}
class UserProfileScreen extends StatelessWidget {
  const UserProfileScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Center(child: ElevatedButton(onPressed: () { FirebaseAuth.instance.signOut(); Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthScreen())); }, child: const Text("Logout"))),
    );
  }
}




// import 'dart:convert';
// import 'dart:io';
// import 'dart:ui';
// import 'package:flutter/material.dart';
// import 'package:image_picker/image_picker.dart';
// import 'package:http/http.dart' as http;
// import 'package:firebase_core/firebase_core.dart';
// import 'package:firebase_database/firebase_database.dart';
// import 'package:firebase_auth/firebase_auth.dart';
// import 'package:panorama_viewer/panorama_viewer.dart';
// import 'package:url_launcher/url_launcher.dart';
// import 'package:speech_to_text/speech_to_text.dart' as stt;
// import 'package:google_generative_ai/google_generative_ai.dart';
// import 'package:geolocator/geolocator.dart';
// import 'package:geocoding/geocoding.dart';
// import 'package:google_maps_flutter/google_maps_flutter.dart';
//
// void main() async {
//   WidgetsFlutterBinding.ensureInitialized();
//   await Firebase.initializeApp();
//   runApp(const MyApp());
// }
//
// class MyApp extends StatelessWidget {
//   const MyApp({super.key});
//   @override
//   Widget build(BuildContext context) {
//     return MaterialApp(
//       debugShowCheckedModeBanner: false,
//       theme: ThemeData(brightness: Brightness.dark, fontFamily: 'sans-serif'),
//       home: const SplashScreen(),
//     );
//   }
// }
//
// // ================= UI HELPERS =================
// class AppBackground extends StatelessWidget {
//   final Widget child;
//   const AppBackground({required this.child, super.key});
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       body: Stack(
//         children: [
//           Container(
//             decoration: const BoxDecoration(
//               image: DecorationImage(
//                 image: NetworkImage("https://images.unsplash.com/photo-1582268611958-ebfd161ef9cf?q=80&w=2070"),
//                 fit: BoxFit.cover,
//               ),
//             ),
//           ),
//           Container(
//             decoration: BoxDecoration(
//               gradient: LinearGradient(
//                 begin: Alignment.topCenter,
//                 end: Alignment.bottomCenter,
//                 colors: [Colors.black.withOpacity(0.4), const Color(0xFF0D1B2E).withOpacity(0.96)],
//               ),
//             ),
//           ),
//           SafeArea(child: child),
//         ],
//       ),
//     );
//   }
// }
//
// class GlassBox extends StatelessWidget {
//   final Widget child;
//   final double padding;
//   const GlassBox({required this.child, this.padding = 20, super.key});
//   @override
//   Widget build(BuildContext context) {
//     return ClipRRect(
//       borderRadius: BorderRadius.circular(25),
//       child: BackdropFilter(
//         filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
//         child: Container(
//           padding: EdgeInsets.all(padding),
//           decoration: BoxDecoration(
//             color: Colors.white.withOpacity(0.08),
//             borderRadius: BorderRadius.circular(25),
//             border: Border.all(color: Colors.white.withOpacity(0.15)),
//           ),
//           child: child,
//         ),
//       ),
//     );
//   }
// }
//
// // ================= 1. SPLASH SCREEN =================
// class SplashScreen extends StatefulWidget {
//   const SplashScreen({super.key});
//   @override
//   State<SplashScreen> createState() => _SplashScreenState();
// }
// class _SplashScreenState extends State<SplashScreen> {
//   @override
//   void initState() {
//     super.initState();
//     Future.delayed(const Duration(seconds: 3), () {
//       if (FirebaseAuth.instance.currentUser != null) {
//         Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNavigation()));
//       } else {
//         Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthScreen()));
//       }
//     });
//   }
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Center(
//         child: Column(
//           mainAxisAlignment: MainAxisAlignment.center,
//           children: const [
//             Icon(Icons.home_work_rounded, size: 100, color: Color(0xFFFFD700)),
//             SizedBox(height: 20),
//             Text("Virtual Tour App", style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
//             Text("Explore Properties in 360°", style: TextStyle(color: Colors.white54)),
//           ],
//         ),
//       ),
//     );
//   }
// }
//
// // ================= 2. AUTH SCREEN (EYE ICON ADDED) =================
// class AuthScreen extends StatefulWidget {
//   const AuthScreen({super.key});
//   @override
//   State<AuthScreen> createState() => _AuthScreenState();
// }
// class _AuthScreenState extends State<AuthScreen> {
//   final _email = TextEditingController(), _pass = TextEditingController(), _name = TextEditingController();
//   bool isLogin = true, loading = false;
//   bool _showPassword = false;
//
//   Future<void> _handleAuth() async {
//     setState(() => loading = true);
//     try {
//       if (isLogin) {
//         await FirebaseAuth.instance.signInWithEmailAndPassword(email: _email.text.trim(), password: _pass.text.trim());
//       } else {
//         UserCredential u = await FirebaseAuth.instance.createUserWithEmailAndPassword(email: _email.text.trim(), password: _pass.text.trim());
//         await FirebaseDatabase.instance.ref("users/${u.user!.uid}").set({"name": _name.text.trim(), "email": _email.text.trim()});
//       }
//       Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNavigation()));
//     } catch (e) {
//       ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
//     }
//     setState(() => loading = false);
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Center(
//         child: SingleChildScrollView(
//           padding: const EdgeInsets.all(30),
//           child: GlassBox(
//             child: Column(
//               children: [
//                 Text(isLogin ? "Login" : "Register", style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
//                 const SizedBox(height: 30),
//                 if (!isLogin) ...[_field(_name, "Full Name", Icons.person), const SizedBox(height: 15)],
//                 _field(_email, "Email", Icons.email),
//                 const SizedBox(height: 15),
//                 _field(_pass, "Password", Icons.lock, isPass: true),
//                 const SizedBox(height: 30),
//                 loading ? const CircularProgressIndicator() : Container(
//                   width: double.infinity, height: 55,
//                   decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF6A5AE0), Color(0xFF9086E9)]), borderRadius: BorderRadius.circular(15)),
//                   child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.transparent, shadowColor: Colors.transparent), onPressed: _handleAuth, child: Text(isLogin ? "LOGIN" : "SIGN UP")),
//                 ),
//                 TextButton(onPressed: () => setState(() => isLogin = !isLogin), child: Text(isLogin ? "Create account" : "Back to Login", style: const TextStyle(color: Colors.white70))),
//               ],
//             ),
//           ),
//         ),
//       ),
//     );
//   }
//
//   Widget _field(TextEditingController c, String h, IconData i, {bool isPass = false}) => TextField(
//       controller: c,
//       obscureText: isPass ? !_showPassword : false,
//       decoration: InputDecoration(
//           hintText: h,
//           prefixIcon: Icon(i, color: Colors.white70),
//           suffixIcon: isPass ? IconButton(
//             icon: Icon(_showPassword ? Icons.visibility : Icons.visibility_off, color: Colors.white70),
//             onPressed: () => setState(() => _showPassword = !_showPassword),
//           ) : null,
//           filled: true,
//           fillColor: Colors.white10,
//           border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none)
//       )
//   );
// }
//
// // ================= 3. NAVIGATION =================
// class MainNavigation extends StatefulWidget {
//   const MainNavigation({super.key});
//   @override
//   State<MainNavigation> createState() => _MainNavigationState();
// }
//
// class _MainNavigationState extends State<MainNavigation> {
//   int _idx = 0;
//   String currentCity = "All";
//   String searchQuery = "";
//   final List<String> cityList = ["All", "Sargodha", "Lahore", "Islamabad", "Karachi", "Faisalabad"];
//
//   late stt.SpeechToText _speech;
//   bool _isListening = false;
//   final TextEditingController _searchController = TextEditingController();
//
//   @override
//   void initState() {
//     super.initState();
//     _speech = stt.SpeechToText();
//   }
//
//   void _listen() async {
//     if (!_isListening) {
//       bool available = await _speech.initialize();
//       if (available) {
//         setState(() => _isListening = true);
//         _speech.listen(onResult: (val) {
//           setState(() {
//             _searchController.text = val.recognizedWords;
//             searchQuery = val.recognizedWords;
//             if (val.finalResult) _isListening = false;
//           });
//         });
//       }
//     } else {
//       setState(() => _isListening = false);
//       _speech.stop();
//     }
//   }
//
//   void _showCityDialog() {
//     showDialog(
//       context: context,
//       builder: (context) => SimpleDialog(
//         title: const Text("Select City"),
//         backgroundColor: const Color(0xFF0D1B2E),
//         children: cityList.map((c) => SimpleDialogOption(
//           onPressed: () {
//             setState(() => currentCity = c);
//             Navigator.pop(context);
//           },
//           child: Text(c, style: TextStyle(color: currentCity == c ? Colors.amber : Colors.white)),
//         )).toList(),
//       ),
//     );
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     final _p = [
//       PropertyList(filterCity: currentCity, query: searchQuery),
//       const AIRedesignScreen(),
//       const PropertyAddScreen(),
//       const MyPropertiesScreen(),
//       const UserProfileScreen()
//     ];
//
//     return Scaffold(
//       extendBody: true,
//       appBar: _idx == 0 ? AppBar(
//         toolbarHeight: 80,
//         backgroundColor: Colors.transparent,
//         elevation: 0,
//         title: GlassBox(
//           padding: 5,
//           child: TextField(
//             controller: _searchController,
//             onChanged: (v) => setState(() => searchQuery = v),
//             decoration: InputDecoration(
//               hintText: _isListening ? "Listening..." : "Search properties...",
//               prefixIcon: const Icon(Icons.search, color: Colors.amber),
//               suffixIcon: IconButton(
//                 icon: Icon(_isListening ? Icons.mic : Icons.mic_none, color: _isListening ? Colors.red : Colors.white70),
//                 onPressed: _listen,
//               ),
//               border: InputBorder.none,
//             ),
//           ),
//         ),
//         actions: [IconButton(icon: const Icon(Icons.location_on, color: Colors.amber), onPressed: _showCityDialog)],
//       ) : null,
//       bottomNavigationBar: ClipRect(
//         child: BackdropFilter(
//           filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
//           child: BottomNavigationBar(
//             currentIndex: _idx, onTap: (i) => setState(() => _idx = i),
//             type: BottomNavigationBarType.fixed, selectedItemColor: const Color(0xFFFFD700),
//             unselectedItemColor: Colors.white54,
//             backgroundColor: const Color(0xFF0D1B2E).withOpacity(0.8),
//             items: const [
//               BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
//               BottomNavigationBarItem(icon: Icon(Icons.auto_awesome), label: "AI Design"),
//               BottomNavigationBarItem(icon: Icon(Icons.add_box), label: "Post"),
//               BottomNavigationBarItem(icon: Icon(Icons.list_alt), label: "Ads"),
//               BottomNavigationBarItem(icon: Icon(Icons.person), label: "Profile"),
//             ],
//           ),
//         ),
//       ),
//       body: _p[_idx],
//     );
//   }
// }
//
// // ================= 4. PROPERTY LIST =================
// class PropertyList extends StatelessWidget {
//   final String filterCity;
//   final String query;
//   const PropertyList({required this.filterCity, required this.query, super.key});
//
//   @override
//   Widget build(BuildContext context) {
//     Query dbQuery = FirebaseDatabase.instance.ref("properties");
//     if (filterCity != "All") dbQuery = dbQuery.orderByChild("location").equalTo(filterCity);
//
//     return AppBackground(
//       child: StreamBuilder(
//         stream: dbQuery.onValue,
//         builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
//           if (!snapshot.hasData || snapshot.data!.snapshot.value == null) return Center(child: Text("No properties in $filterCity"));
//           Map data = snapshot.data!.snapshot.value as Map;
//           List items = data.entries.where((e) => e.value['title'].toString().toLowerCase().contains(query.toLowerCase())).toList();
//
//           if (items.isEmpty) return const Center(child: Text("No matches found"));
//
//           return ListView.builder(
//             padding: const EdgeInsets.all(20),
//             itemCount: items.length,
//             itemBuilder: (context, i) {
//               var p = items[i].value;
//               return GestureDetector(
//                 onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DetailScreen(p))),
//                 child: Container(
//                   margin: const EdgeInsets.only(bottom: 20),
//                   child: GlassBox(padding: 0, child: Column(children: [
//                     ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(25)), child: Image.network(p['image'] ?? "https://via.placeholder.com/150", height: 180, width: double.infinity, fit: BoxFit.cover)),
//                     Padding(padding: const EdgeInsets.all(15), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
//                       Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
//                         Text(p['title'] ?? "No Title", style: const TextStyle(fontWeight: FontWeight.bold)),
//                         Text(p['location'] ?? "No Location", style: const TextStyle(fontSize: 12, color: Colors.white54)),
//                       ]),
//                       Text("Rs. ${p['price'] ?? "0"}", style: const TextStyle(color: Colors.amber)),
//                     ])),
//                   ])),
//                 ),
//               );
//             },
//           );
//         },
//       ),
//     );
//   }
// }
//
// // ================= 5. ADD PROPERTY (LABELS REMOVED) =================
// class PropertyAddScreen extends StatefulWidget {
//   const PropertyAddScreen({super.key});
//   @override
//   State<PropertyAddScreen> createState() => _PropertyAddScreenState();
// }
//
// class _PropertyAddScreenState extends State<PropertyAddScreen> {
//   final t = TextEditingController(), p = TextEditingController(), l = TextEditingController();
//   List<File> _images = [];
//   bool up = false;
//   LatLng pos = const LatLng(31.5204, 74.3587);
//   GoogleMapController? mapController;
//
//   Future<void> _pickImage(ImageSource source) async {
//     final picker = ImagePicker();
//     if (source == ImageSource.gallery) {
//       final List<XFile> pickedFiles = await picker.pickMultiImage();
//       if (pickedFiles.isNotEmpty) {
//         setState(() {
//           for (var file in pickedFiles) {
//             _images.add(File(file.path));
//           }
//         });
//       }
//     } else {
//       final XFile? pickedFile = await picker.pickImage(source: source);
//       if (pickedFile != null) {
//         setState(() {
//           _images.add(File(pickedFile.path));
//         });
//       }
//     }
//   }
//
//   Future<void> _getCurrentLocation() async {
//     try {
//       Position position = await Geolocator.getCurrentPosition();
//       setState(() {
//         pos = LatLng(position.latitude, position.longitude);
//         mapController?.animateCamera(CameraUpdate.newLatLng(pos));
//         _updateAddress(pos);
//       });
//     } catch(e) {
//       ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Location Error: $e")));
//     }
//   }
//
//   Future<void> _updateAddress(LatLng p) async {
//     List<Placemark> marks = await placemarkFromCoordinates(p.latitude, p.longitude);
//     if(marks.isNotEmpty) setState(() => l.text = marks[0].locality ?? "");
//   }
//
//   Future<void> _publish() async {
//     if (_images.isEmpty || t.text.isEmpty) return;
//     setState(() => up = true);
//     List<Map<String, String>> uploadedList = [];
//
//     try {
//       for (int i = 0; i < _images.length; i++) {
//         var req = http.MultipartRequest('POST', Uri.parse('https://api.imgbb.com/1/upload?key=a807c4d32a229c8bcaf4318f9ade3aac'));
//         req.files.add(await http.MultipartFile.fromPath('image', _images[i].path));
//         var res = await req.send();
//         var responseString = await res.stream.bytesToString();
//         var decoded = jsonDecode(responseString);
//
//         if(decoded['data'] != null) {
//           uploadedList.add({"url": decoded['data']['url']});
//         }
//       }
//
//       await FirebaseDatabase.instance.ref("properties").push().set({
//         "title": t.text, "price": p.text, "location": l.text,
//         "image": uploadedList[0]['url'],
//         "imagesList": uploadedList,
//         "lat": pos.latitude, "lng": pos.longitude,
//         "userId": FirebaseAuth.instance.currentUser!.uid
//       });
//       Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNavigation()));
//     } catch (e) {
//       setState(() => up = false);
//       ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
//     }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: SingleChildScrollView(
//         padding: const EdgeInsets.all(20),
//         child: GlassBox(child: Column(children: [
//           const Text("Select 360° Photos", style: TextStyle(fontWeight: FontWeight.bold)),
//           const SizedBox(height: 10),
//           Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
//             ElevatedButton.icon(onPressed: () => _pickImage(ImageSource.camera), icon: const Icon(Icons.camera_alt), label: const Text("Camera")),
//             ElevatedButton.icon(onPressed: () => _pickImage(ImageSource.gallery), icon: const Icon(Icons.photo_library), label: const Text("Gallery")),
//           ]),
//           const SizedBox(height: 15),
//           if(_images.isNotEmpty) SizedBox(
//             height: 90,
//             child: ListView.builder(
//               scrollDirection: Axis.horizontal,
//               itemCount: _images.length,
//               itemBuilder: (ctx, i) => Padding(
//                 padding: const EdgeInsets.only(right: 10),
//                 child: ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.file(_images[i], width: 70, height: 70, fit: BoxFit.cover)),
//               ),
//             ),
//           ),
//           TextField(controller: t, decoration: const InputDecoration(hintText: "Title")),
//           TextField(controller: p, decoration: const InputDecoration(hintText: "Price")),
//           TextField(controller: l, decoration: const InputDecoration(hintText: "Location")),
//           const SizedBox(height: 10),
//           ElevatedButton.icon(onPressed: _getCurrentLocation, icon: const Icon(Icons.my_location), label: const Text("Get GPS Location")),
//           const SizedBox(height: 15),
//           SizedBox(height: 150, child: ClipRRect(borderRadius: BorderRadius.circular(15), child: GoogleMap(initialCameraPosition: CameraPosition(target: pos, zoom: 12), onMapCreated: (c) => mapController = c, onTap: (n)=> setState(()=> pos = n), markers: {Marker(markerId: const MarkerId("1"), position: pos)}))),
//           const SizedBox(height: 15),
//           up ? const CircularProgressIndicator() : ElevatedButton(onPressed: _publish, child: const Text("PUBLISH"))
//         ])),
//       ),
//     );
//   }
// }
//
// // ================= 6. DETAIL SCREEN (CLEAN & DOUBLE-TAP) =================
// class DetailScreen extends StatefulWidget {
//   final dynamic p;
//   const DetailScreen(this.p, {super.key});
//   @override
//   State<DetailScreen> createState() => _DetailScreenState();
// }
//
// class _DetailScreenState extends State<DetailScreen> {
//   late String currentUrl;
//   int currentRoomIndex = 0;
//
//   @override
//   void initState() {
//     super.initState();
//     currentUrl = widget.p['image'] ?? "";
//   }
//
//   void _handleDoubleTap() {
//     List tourList = List.from(widget.p['imagesList'] ?? []);
//     if (tourList.isEmpty) return;
//     setState(() {
//       currentRoomIndex = (currentRoomIndex + 1) % tourList.length;
//       currentUrl = tourList[currentRoomIndex]['url'];
//     });
//     ScaffoldMessenger.of(context).showSnackBar(
//       const SnackBar(content: Text("Walking forward..."), duration: Duration(milliseconds: 500), behavior: SnackBarBehavior.floating),
//     );
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Column(children: [
//         Expanded(
//           child: GestureDetector(
//             onDoubleTap: _handleDoubleTap,
//             child: PanoramaViewer(
//               key: ValueKey(currentUrl),
//               sensorControl: SensorControl.orientation,
//               child: Image.network(currentUrl, fit: BoxFit.contain),
//               hotspots: [], // Removed labels for clean look
//             ),
//           ),
//         ),
//         Padding(
//           padding: const EdgeInsets.all(20),
//           child: GlassBox(
//             child: Column(children: [
//               Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
//                 Text(widget.p['title'] ?? "Property", style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
//                 Text("Rs. ${widget.p['price']}", style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
//               ]),
//               const SizedBox(height: 10),
//               const Text("(Double Tap screen to walk forward)", style: TextStyle(fontSize: 10, color: Colors.amberAccent)),
//               const SizedBox(height: 15),
//               Row(children: [
//                 Expanded(child: ElevatedButton.icon(
//                     style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6A5AE0)),
//                     icon: const Icon(Icons.chat),
//                     onPressed: () {
//                       String myId = FirebaseAuth.instance.currentUser!.uid;
//                       String ownerId = widget.p['userId'] ?? "";
//                       if(myId == ownerId) return;
//                       List<String> ids = [myId, ownerId]; ids.sort();
//                       Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(chatRoomId: ids.join("_"), receiverName: widget.p['title'])));
//                     },
//                     label: const Text("CHAT")
//                 )),
//                 const SizedBox(width: 10),
//                 Expanded(child: ElevatedButton.icon(
//                     style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
//                     icon: const Icon(Icons.directions),
//                     onPressed: () async => await launchUrl(Uri.parse("google.navigation:q=${widget.p['lat']},${widget.p['lng']}")),
//                     label: const Text("ROUTE")
//                 )),
//               ])
//             ]),
//           ),
//         )
//       ]),
//     );
//   }
// }
//
// // ================= 7. CHAT SCREEN =================
// class ChatScreen extends StatefulWidget {
//   final String chatRoomId;
//   final String receiverName;
//   const ChatScreen({required this.chatRoomId, required this.receiverName, super.key});
//   @override
//   State<ChatScreen> createState() => _ChatScreenState();
// }
// class _ChatScreenState extends State<ChatScreen> {
//   final TextEditingController _msg = TextEditingController();
//   final String myUid = FirebaseAuth.instance.currentUser!.uid;
//   void _send() {
//     if (_msg.text.trim().isEmpty) return;
//     FirebaseDatabase.instance.ref("chats/${widget.chatRoomId}").push().set({"sender": myUid, "text": _msg.text.trim(), "time": ServerValue.timestamp});
//     _msg.clear();
//   }
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Column(children: [
//         AppBar(title: Text(widget.receiverName), backgroundColor: Colors.transparent, elevation: 0),
//         Expanded(child: StreamBuilder(
//           stream: FirebaseDatabase.instance.ref("chats/${widget.chatRoomId}").onValue,
//           builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
//             if (!snapshot.hasData || snapshot.data!.snapshot.value == null) return const Center(child: Text("Start Chatting..."));
//             Map data = snapshot.data!.snapshot.value as Map;
//             var list = data.entries.toList()..sort((a,b) => b.value['time'].compareTo(a.value['time']));
//             return ListView.builder(reverse: true, itemCount: list.length, itemBuilder: (context, i) {
//               bool isMe = list[i].value['sender'] == myUid;
//               return Align(alignment: isMe ? Alignment.centerRight : Alignment.centerLeft, child: Container(padding: const EdgeInsets.all(12), margin: const EdgeInsets.all(8), decoration: BoxDecoration(color: isMe ? const Color(0xFF6A5AE0) : Colors.white10, borderRadius: BorderRadius.circular(15)), child: Text(list[i].value['text'])));
//             });
//           },
//         )),
//         Padding(padding: const EdgeInsets.all(15), child: Row(children: [
//           Expanded(child: GlassBox(padding: 5, child: TextField(controller: _msg, decoration: const InputDecoration(hintText: "Message...", border: InputBorder.none)))),
//           const SizedBox(width: 10),
//           FloatingActionButton(onPressed: _send, backgroundColor: Colors.amber, child: const Icon(Icons.send, color: Colors.black))
//         ]))
//       ]),
//     );
//   }
// }
//
// // ================= 8. AI REDESIGN SCREEN =================
// class AIRedesignScreen extends StatefulWidget {
//   const AIRedesignScreen({super.key});
//   @override
//   State<AIRedesignScreen> createState() => _AIRedesignScreenState();
// }
// class _AIRedesignScreenState extends State<AIRedesignScreen> {
//   File? _selectedImage;
//   String _aiAdvice = "Upload photo and get AI advice!";
//   bool _loading = false;
//   final String _apiKey = "AIzaSyAiR5vxV_od2COOTMT26MWmVIBJ-jLlva4";
//
//   Future<void> _pickImage() async {
//     final pickedFile = await ImagePicker().pickImage(source: ImageSource.gallery);
//     if (pickedFile != null) setState(() => _selectedImage = File(pickedFile.path));
//   }
//
//   void _analyzeDesign() async {
//     if (_selectedImage == null) return;
//     setState(() { _loading = true; _aiAdvice = "AI is thinking..."; });
//     try {
//       final model = GenerativeModel(model: 'gemini-1.5-flash-latest', apiKey: _apiKey);
//       final imageBytes = await _selectedImage!.readAsBytes();
//       final content = [Content.multi([TextPart("Suggest interior design for this room."), DataPart('image/jpeg', imageBytes)])];
//       final response = await model.generateContent(content);
//       setState(() { _aiAdvice = response.text ?? "No suggestions."; _loading = false; });
//     } catch (e) { setState(() { _aiAdvice = "Error: $e"; _loading = false; }); }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: SingleChildScrollView(
//         padding: const EdgeInsets.all(20),
//         child: Column(children: [
//           const Icon(Icons.auto_awesome, size: 60, color: Colors.amber),
//           const SizedBox(height: 10),
//           const Text("AI INTERIOR DESIGNER", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
//           const SizedBox(height: 30),
//           GestureDetector(
//             onTap: _pickImage,
//             child: Container(height: 250, width: double.infinity, decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(20)), child: _selectedImage == null ? const Icon(Icons.add_a_photo, size: 50) : ClipRRect(borderRadius: BorderRadius.circular(20), child: Image.file(_selectedImage!, fit: BoxFit.cover))),
//           ),
//           const SizedBox(height: 20),
//           _loading ? const CircularProgressIndicator() : ElevatedButton(onPressed: _analyzeDesign, child: const Text("ANALYZE")),
//           const SizedBox(height: 20),
//           GlassBox(child: Text(_aiAdvice)),
//         ]),
//       ),
//     );
//   }
// }
//
// // ================= 9. MY ADS & PROFILE =================
// class MyPropertiesScreen extends StatelessWidget {
//   const MyPropertiesScreen({super.key});
//   @override
//   Widget build(BuildContext context) {
//     String uid = FirebaseAuth.instance.currentUser!.uid;
//     return AppBackground(
//       child: StreamBuilder(
//         stream: FirebaseDatabase.instance.ref("properties").orderByChild("userId").equalTo(uid).onValue,
//         builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
//           if (!snapshot.hasData || snapshot.data!.snapshot.value == null) return const Center(child: Text("No ads yet"));
//           Map data = snapshot.data!.snapshot.value as Map;
//           return ListView(padding: const EdgeInsets.all(20), children: data.entries.map((e) => Card(child: ListTile(leading: Image.network(e.value['image'] ?? "", width: 50), title: Text(e.value['title'] ?? "No Title"), trailing: IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => FirebaseDatabase.instance.ref("properties/${e.key}").remove())))).toList());
//         },
//       ),
//     );
//   }
// }
// class UserProfileScreen extends StatelessWidget {
//   const UserProfileScreen({super.key});
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Center(child: ElevatedButton(onPressed: () { FirebaseAuth.instance.signOut(); Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthScreen())); }, child: const Text("Logout"))),
//     );
//   }
// }


// import 'dart:convert';
// import 'dart:io';
// import 'dart:ui';
// import 'package:flutter/material.dart';
// import 'package:image_picker/image_picker.dart';
// import 'package:http/http.dart' as http;
// import 'package:firebase_core/firebase_core.dart';
// import 'package:firebase_database/firebase_database.dart';
// import 'package:firebase_auth/firebase_auth.dart';
// import 'package:panorama_viewer/panorama_viewer.dart';
// import 'package:url_launcher/url_launcher.dart';
// import 'package:speech_to_text/speech_to_text.dart' as stt;
// import 'package:google_generative_ai/google_generative_ai.dart';
// import 'package:geolocator/geolocator.dart';
// import 'package:geocoding/geocoding.dart';
// import 'package:google_maps_flutter/google_maps_flutter.dart';
//
// void main() async {
//   WidgetsFlutterBinding.ensureInitialized();
//   await Firebase.initializeApp();
//   runApp(const MyApp());
// }
//
// class MyApp extends StatelessWidget {
//   const MyApp({super.key});
//   @override
//   Widget build(BuildContext context) {
//     return MaterialApp(
//       debugShowCheckedModeBanner: false,
//       theme: ThemeData(brightness: Brightness.dark, fontFamily: 'sans-serif'),
//       home: const SplashScreen(),
//     );
//   }
// }
//
// // ================= UI HELPERS =================
// class AppBackground extends StatelessWidget {
//   final Widget child;
//   const AppBackground({required this.child, super.key});
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       body: Stack(
//         children: [
//           Container(
//             decoration: const BoxDecoration(
//               image: DecorationImage(
//                 image: NetworkImage("https://images.unsplash.com/photo-1582268611958-ebfd161ef9cf?q=80&w=2070"),
//                 fit: BoxFit.cover,
//               ),
//             ),
//           ),
//           Container(
//             decoration: BoxDecoration(
//               gradient: LinearGradient(
//                 begin: Alignment.topCenter,
//                 end: Alignment.bottomCenter,
//                 colors: [Colors.black.withOpacity(0.4), const Color(0xFF0D1B2E).withOpacity(0.96)],
//               ),
//             ),
//           ),
//           SafeArea(child: child),
//         ],
//       ),
//     );
//   }
// }
//
// class GlassBox extends StatelessWidget {
//   final Widget child;
//   final double padding;
//   const GlassBox({required this.child, this.padding = 20, super.key});
//   @override
//   Widget build(BuildContext context) {
//     return ClipRRect(
//       borderRadius: BorderRadius.circular(25),
//       child: BackdropFilter(
//         filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
//         child: Container(
//           padding: EdgeInsets.all(padding),
//           decoration: BoxDecoration(
//             color: Colors.white.withOpacity(0.08),
//             borderRadius: BorderRadius.circular(25),
//             border: Border.all(color: Colors.white.withOpacity(0.15)),
//           ),
//           child: child,
//         ),
//       ),
//     );
//   }
// }
//
// // ================= 1. SPLASH SCREEN =================
// class SplashScreen extends StatefulWidget {
//   const SplashScreen({super.key});
//   @override
//   State<SplashScreen> createState() => _SplashScreenState();
// }
// class _SplashScreenState extends State<SplashScreen> {
//   @override
//   void initState() {
//     super.initState();
//     Future.delayed(const Duration(seconds: 3), () {
//       if (FirebaseAuth.instance.currentUser != null) {
//         Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNavigation()));
//       } else {
//         Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthScreen()));
//       }
//     });
//   }
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Center(
//         child: Column(
//           mainAxisAlignment: MainAxisAlignment.center,
//           children: const [
//             Icon(Icons.home_work_rounded, size: 100, color: Color(0xFFFFD700)),
//             SizedBox(height: 20),
//             Text("Virtual Tour App", style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
//             Text("Explore Properties in 360°", style: TextStyle(color: Colors.white54)),
//           ],
//         ),
//       ),
//     );
//   }
// }
//
// // ================= 2. AUTH SCREEN =================
// class AuthScreen extends StatefulWidget {
//   const AuthScreen({super.key});
//   @override
//   State<AuthScreen> createState() => _AuthScreenState();
// }
// class _AuthScreenState extends State<AuthScreen> {
//   final _email = TextEditingController(), _pass = TextEditingController(), _name = TextEditingController();
//   bool isLogin = true, loading = false;
//
//   Future<void> _handleAuth() async {
//     setState(() => loading = true);
//     try {
//       if (isLogin) {
//         await FirebaseAuth.instance.signInWithEmailAndPassword(email: _email.text.trim(), password: _pass.text.trim());
//       } else {
//         UserCredential u = await FirebaseAuth.instance.createUserWithEmailAndPassword(email: _email.text.trim(), password: _pass.text.trim());
//         await FirebaseDatabase.instance.ref("users/${u.user!.uid}").set({"name": _name.text.trim(), "email": _email.text.trim()});
//       }
//       Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNavigation()));
//     } catch (e) {
//       ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
//     }
//     setState(() => loading = false);
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Center(
//         child: SingleChildScrollView(
//           padding: const EdgeInsets.all(30),
//           child: GlassBox(
//             child: Column(
//               children: [
//                 Text(isLogin ? "Login" : "Register", style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
//                 const SizedBox(height: 30),
//                 if (!isLogin) ...[_field(_name, "Full Name", Icons.person), const SizedBox(height: 15)],
//                 _field(_email, "Email", Icons.email),
//                 const SizedBox(height: 15),
//                 _field(_pass, "Password", Icons.lock, isPass: true),
//                 const SizedBox(height: 30),
//                 loading ? const CircularProgressIndicator() : Container(
//                   width: double.infinity, height: 55,
//                   decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF6A5AE0), Color(0xFF9086E9)]), borderRadius: BorderRadius.circular(15)),
//                   child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.transparent, shadowColor: Colors.transparent), onPressed: _handleAuth, child: Text(isLogin ? "LOGIN" : "SIGN UP")),
//                 ),
//                 TextButton(onPressed: () => setState(() => isLogin = !isLogin), child: Text(isLogin ? "Create account" : "Back to Login", style: const TextStyle(color: Colors.white70))),
//               ],
//             ),
//           ),
//         ),
//       ),
//     );
//   }
//   Widget _field(TextEditingController c, String h, IconData i, {bool isPass = false}) => TextField(controller: c, obscureText: isPass, decoration: InputDecoration(hintText: h, prefixIcon: Icon(i, color: Colors.white70), filled: true, fillColor: Colors.white10, border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none)));
// }
//
// // ================= 3. NAVIGATION =================
// class MainNavigation extends StatefulWidget {
//   const MainNavigation({super.key});
//   @override
//   State<MainNavigation> createState() => _MainNavigationState();
// }
//
// class _MainNavigationState extends State<MainNavigation> {
//   int _idx = 0;
//   String currentCity = "All";
//   String searchQuery = "";
//   final List<String> cityList = ["All", "Sargodha", "Lahore", "Islamabad", "Karachi", "Faisalabad"];
//
//   late stt.SpeechToText _speech;
//   bool _isListening = false;
//   final TextEditingController _searchController = TextEditingController();
//
//   @override
//   void initState() {
//     super.initState();
//     _speech = stt.SpeechToText();
//   }
//
//   void _listen() async {
//     if (!_isListening) {
//       bool available = await _speech.initialize();
//       if (available) {
//         setState(() => _isListening = true);
//         _speech.listen(onResult: (val) {
//           setState(() {
//             _searchController.text = val.recognizedWords;
//             searchQuery = val.recognizedWords;
//             if (val.finalResult) _isListening = false;
//           });
//         });
//       }
//     } else {
//       setState(() => _isListening = false);
//       _speech.stop();
//     }
//   }
//
//   void _showCityDialog() {
//     showDialog(
//       context: context,
//       builder: (context) => SimpleDialog(
//         title: const Text("Select City"),
//         backgroundColor: const Color(0xFF0D1B2E),
//         children: cityList.map((c) => SimpleDialogOption(
//           onPressed: () {
//             setState(() => currentCity = c);
//             Navigator.pop(context);
//           },
//           child: Text(c, style: TextStyle(color: currentCity == c ? Colors.amber : Colors.white)),
//         )).toList(),
//       ),
//     );
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     final _p = [
//       PropertyList(filterCity: currentCity, query: searchQuery),
//       const AIRedesignScreen(),
//       const PropertyAddScreen(),
//       const MyPropertiesScreen(),
//       const UserProfileScreen()
//     ];
//
//     return Scaffold(
//       extendBody: true,
//       appBar: _idx == 0 ? AppBar(
//         toolbarHeight: 80,
//         backgroundColor: Colors.transparent,
//         elevation: 0,
//         title: GlassBox(
//           padding: 5,
//           child: TextField(
//             controller: _searchController,
//             onChanged: (v) => setState(() => searchQuery = v),
//             decoration: InputDecoration(
//               hintText: _isListening ? "Listening..." : "Search properties...",
//               prefixIcon: const Icon(Icons.search, color: Colors.amber),
//               suffixIcon: IconButton(
//                 icon: Icon(_isListening ? Icons.mic : Icons.mic_none, color: _isListening ? Colors.red : Colors.white70),
//                 onPressed: _listen,
//               ),
//               border: InputBorder.none,
//             ),
//           ),
//         ),
//         actions: [IconButton(icon: const Icon(Icons.location_on, color: Colors.amber), onPressed: _showCityDialog)],
//       ) : null,
//       bottomNavigationBar: ClipRect(
//         child: BackdropFilter(
//           filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
//           child: BottomNavigationBar(
//             currentIndex: _idx, onTap: (i) => setState(() => _idx = i),
//             type: BottomNavigationBarType.fixed, selectedItemColor: const Color(0xFFFFD700),
//             unselectedItemColor: Colors.white54,
//             backgroundColor: const Color(0xFF0D1B2E).withOpacity(0.8),
//             items: const [
//               BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
//               BottomNavigationBarItem(icon: Icon(Icons.auto_awesome), label: "AI Design"),
//               BottomNavigationBarItem(icon: Icon(Icons.add_box), label: "Post"),
//               BottomNavigationBarItem(icon: Icon(Icons.list_alt), label: "Ads"),
//               BottomNavigationBarItem(icon: Icon(Icons.person), label: "Profile"),
//             ],
//           ),
//         ),
//       ),
//       body: _p[_idx],
//     );
//   }
// }
//
// // ================= 4. PROPERTY LIST =================
// class PropertyList extends StatelessWidget {
//   final String filterCity;
//   final String query;
//   const PropertyList({required this.filterCity, required this.query, super.key});
//
//   @override
//   Widget build(BuildContext context) {
//     Query dbQuery = FirebaseDatabase.instance.ref("properties");
//     if (filterCity != "All") dbQuery = dbQuery.orderByChild("location").equalTo(filterCity);
//
//     return AppBackground(
//       child: StreamBuilder(
//         stream: dbQuery.onValue,
//         builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
//           if (!snapshot.hasData || snapshot.data!.snapshot.value == null) return Center(child: Text("No properties in $filterCity"));
//           Map data = snapshot.data!.snapshot.value as Map;
//           List items = data.entries.where((e) => e.value['title'].toString().toLowerCase().contains(query.toLowerCase())).toList();
//
//           if (items.isEmpty) return const Center(child: Text("No matches found"));
//
//           return ListView.builder(
//             padding: const EdgeInsets.all(20),
//             itemCount: items.length,
//             itemBuilder: (context, i) {
//               var p = items[i].value;
//               return GestureDetector(
//                 onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DetailScreen(p))),
//                 child: Container(
//                   margin: const EdgeInsets.only(bottom: 20),
//                   child: GlassBox(padding: 0, child: Column(children: [
//                     ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(25)), child: Image.network(p['image'] ?? "https://via.placeholder.com/150", height: 180, width: double.infinity, fit: BoxFit.cover)),
//                     Padding(padding: const EdgeInsets.all(15), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
//                       Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
//                         Text(p['title'] ?? "No Title", style: const TextStyle(fontWeight: FontWeight.bold)),
//                         Text(p['location'] ?? "No Location", style: const TextStyle(fontSize: 12, color: Colors.white54)),
//                       ]),
//                       Text("Rs. ${p['price'] ?? "0"}", style: const TextStyle(color: Colors.amber)),
//                     ])),
//                   ])),
//                 ),
//               );
//             },
//           );
//         },
//       ),
//     );
//   }
// }
//
// // ================= 5. ADD PROPERTY =================
// class PropertyAddScreen extends StatefulWidget {
//   const PropertyAddScreen({super.key});
//   @override
//   State<PropertyAddScreen> createState() => _PropertyAddScreenState();
// }
//
// class _PropertyAddScreenState extends State<PropertyAddScreen> {
//   final t = TextEditingController(), p = TextEditingController(), l = TextEditingController();
//   List<File> _images = [];
//   List<TextEditingController> _labels = [];
//   bool up = false;
//   LatLng pos = const LatLng(31.5204, 74.3587);
//   GoogleMapController? mapController;
//
//   Future<void> _pickImage(ImageSource source) async {
//     final picker = ImagePicker();
//     if (source == ImageSource.gallery) {
//       final List<XFile> pickedFiles = await picker.pickMultiImage();
//       if (pickedFiles.isNotEmpty) {
//         setState(() {
//           for (var file in pickedFiles) {
//             _images.add(File(file.path));
//             _labels.add(TextEditingController(text: "Room ${_images.length}"));
//           }
//         });
//       }
//     } else {
//       final XFile? pickedFile = await picker.pickImage(source: ImageSource.camera);
//       if (pickedFile != null) {
//         setState(() {
//           _images.add(File(pickedFile.path));
//           _labels.add(TextEditingController(text: "Room ${_images.length}"));
//         });
//       }
//     }
//   }
//
//   Future<void> _getCurrentLocation() async {
//     try {
//       Position position = await Geolocator.getCurrentPosition();
//       setState(() {
//         pos = LatLng(position.latitude, position.longitude);
//         mapController?.animateCamera(CameraUpdate.newLatLng(pos));
//         _updateAddress(pos);
//       });
//     } catch(e) {
//       ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Location Error: $e")));
//     }
//   }
//
//   Future<void> _updateAddress(LatLng p) async {
//     List<Placemark> marks = await placemarkFromCoordinates(p.latitude, p.longitude);
//     if(marks.isNotEmpty) setState(() => l.text = marks[0].locality ?? "");
//   }
//
//   Future<void> _publish() async {
//     if (_images.isEmpty || t.text.isEmpty) return;
//     setState(() => up = true);
//     List<Map<String, String>> uploadedList = [];
//
//     try {
//       for (int i = 0; i < _images.length; i++) {
//         var req = http.MultipartRequest('POST', Uri.parse('https://api.imgbb.com/1/upload?key=a807c4d32a229c8bcaf4318f9ade3aac'));
//         req.files.add(await http.MultipartFile.fromPath('image', _images[i].path));
//         var res = await req.send();
//         var responseString = await res.stream.bytesToString();
//         var decoded = jsonDecode(responseString);
//
//         if(decoded['data'] != null) {
//           var link = decoded['data']['url'];
//           uploadedList.add({"url": link, "label": _labels[i].text});
//         } else {
//           throw "ImgBB Upload Failed: ${decoded['error']['message']}";
//         }
//       }
//
//       await FirebaseDatabase.instance.ref("properties").push().set({
//         "title": t.text, "price": p.text, "location": l.text,
//         "image": uploadedList[0]['url'],
//         "imagesList": uploadedList,
//         "lat": pos.latitude, "lng": pos.longitude,
//         "userId": FirebaseAuth.instance.currentUser!.uid
//       });
//       Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNavigation()));
//     } catch (e) {
//       setState(() => up = false);
//       ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
//     }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: SingleChildScrollView(
//         padding: const EdgeInsets.all(20),
//         child: GlassBox(child: Column(children: [
//           const Text("Select 360° Photos", style: TextStyle(fontWeight: FontWeight.bold)),
//           const SizedBox(height: 10),
//           Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
//             ElevatedButton.icon(onPressed: () => _pickImage(ImageSource.camera), icon: const Icon(Icons.camera_alt), label: const Text("Camera")),
//             ElevatedButton.icon(onPressed: () => _pickImage(ImageSource.gallery), icon: const Icon(Icons.photo_library), label: const Text("Gallery")),
//           ]),
//           const SizedBox(height: 15),
//           if(_images.isNotEmpty) SizedBox(
//             height: 130,
//             child: ListView.builder(
//               scrollDirection: Axis.horizontal,
//               itemCount: _images.length,
//               itemBuilder: (ctx, i) => Padding(
//                 padding: const EdgeInsets.only(right: 10),
//                 child: Column(children: [
//                   ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.file(_images[i], width: 70, height: 70, fit: BoxFit.cover)),
//                   SizedBox(width: 70, child: TextField(controller: _labels[i], style: const TextStyle(fontSize: 10), decoration: const InputDecoration(hintText: "Label")))
//                 ]),
//               ),
//             ),
//           ),
//           TextField(controller: t, decoration: const InputDecoration(hintText: "Title")),
//           TextField(controller: p, decoration: const InputDecoration(hintText: "Price")),
//           TextField(controller: l, decoration: const InputDecoration(hintText: "Location")),
//           const SizedBox(height: 10),
//           ElevatedButton.icon(onPressed: _getCurrentLocation, icon: const Icon(Icons.my_location), label: const Text("Get GPS Location")),
//           const SizedBox(height: 15),
//           SizedBox(height: 150, child: ClipRRect(borderRadius: BorderRadius.circular(15), child: GoogleMap(initialCameraPosition: CameraPosition(target: pos, zoom: 12), onMapCreated: (c) => mapController = c, onTap: (n)=> setState(()=> pos = n), markers: {Marker(markerId: const MarkerId("1"), position: pos)}))),
//           const SizedBox(height: 15),
//           up ? const CircularProgressIndicator() : ElevatedButton(onPressed: _publish, child: const Text("PUBLISH"))
//         ])),
//       ),
//     );
//   }
// }
//
// // ================= 6. DETAIL SCREEN (DOUBLE-TAP & SENSOR FIX) =================
// class DetailScreen extends StatefulWidget {
//   final dynamic p;
//   const DetailScreen(this.p, {super.key});
//   @override
//   State<DetailScreen> createState() => _DetailScreenState();
// }
//
// class _DetailScreenState extends State<DetailScreen> {
//   late String currentUrl;
//   late String currentLabel;
//   int currentRoomIndex = 0;
//
//   @override
//   void initState() {
//     super.initState();
//     currentUrl = widget.p['image'] ?? "";
//     currentLabel = "Main View";
//   }
//
//   // Sir ke feedback ke mutabiq Double Tap logic
//   void _handleDoubleTap() {
//     List tourList = List.from(widget.p['imagesList'] ?? []);
//     if (tourList.isEmpty) return;
//
//     setState(() {
//       // Agle room par jump karne ka logic
//       currentRoomIndex = (currentRoomIndex + 1) % tourList.length;
//       currentUrl = tourList[currentRoomIndex]['url'];
//       currentLabel = tourList[currentRoomIndex]['label'] ?? "Next Room";
//     });
//
//     ScaffoldMessenger.of(context).showSnackBar(
//       SnackBar(
//         content: Text("Moving to: $currentLabel"),
//         duration: const Duration(milliseconds: 500),
//         behavior: SnackBarBehavior.floating,
//       ),
//     );
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     List tourList = List.from(widget.p['imagesList'] ?? []);
//     tourList.sort((a, b) => (a['label'] ?? "").toString().compareTo((b['label'] ?? "").toString()));
//
//     return AppBackground(
//       child: Column(children: [
//         Expanded(
//           child: GestureDetector(
//             onDoubleTap: _handleDoubleTap,
//             child: PanoramaViewer(
//               key: ValueKey(currentUrl),
//               zoom: 1.0,
//               minZoom: 1.0,
//               maxZoom: 5.0,
//               sensitivity: 2.0,
//               animSpeed: 0.1,
//               // Error Fix: 'orientation' (small 'o')
//               sensorControl: SensorControl.orientation,
//               child: Image.network(
//                 currentUrl,
//                 fit: BoxFit.contain,
//               ),
//               hotspots: tourList.map((item) {
//                 if (item['url'] == currentUrl) return Hotspot(latitude: 0, longitude: 0, widget: const SizedBox());
//
//                 return Hotspot(
//                   latitude: -20.0,
//                   longitude: (tourList.indexOf(item) * 60.0) - 180,
//                   width: 80,
//                   height: 80,
//                   widget: Column(
//                     children: [
//                       const Icon(Icons.double_arrow_rounded, color: Colors.amber, size: 45),
//                       Container(
//                         padding: const EdgeInsets.all(4),
//                         decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
//                         child: Text(item['label'] ?? "Room", style: const TextStyle(fontSize: 10)),
//                       ),
//                     ],
//                   ),
//                 );
//               }).toList(),
//             ),
//           ),
//         ),
//         Padding(
//           padding: const EdgeInsets.all(20),
//           child: GlassBox(
//             child: Column(children: [
//               Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
//                 Text(widget.p['title'] ?? "Property", style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
//                 Text("Rs. ${widget.p['price']}", style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
//               ]),
//               const SizedBox(height: 5),
//               Text("Viewing: $currentLabel", style: const TextStyle(color: Colors.white70)),
//               const SizedBox(height: 10),
//               const Text("(Double Tap screen to walk forward)", style: TextStyle(fontSize: 10, color: Colors.amberAccent)),
//               const SizedBox(height: 15),
//               Row(children: [
//                 Expanded(child: ElevatedButton.icon(
//                     style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6A5AE0)),
//                     icon: const Icon(Icons.chat),
//                     onPressed: () {
//                       String myId = FirebaseAuth.instance.currentUser!.uid;
//                       String ownerId = widget.p['userId'] ?? "";
//                       if(myId == ownerId) return;
//                       List<String> ids = [myId, ownerId]; ids.sort();
//                       Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(chatRoomId: ids.join("_"), receiverName: widget.p['title'])));
//                     },
//                     label: const Text("CHAT")
//                 )),
//                 const SizedBox(width: 10),
//                 Expanded(child: ElevatedButton.icon(
//                     style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
//                     icon: const Icon(Icons.directions),
//                     onPressed: () async => await launchUrl(Uri.parse("google.navigation:q=${widget.p['lat']},${widget.p['lng']}")),
//                     label: const Text("ROUTE")
//                 )),
//               ])
//             ]),
//           ),
//         )
//       ]),
//     );
//   }
// }
//
// // ================= 7. CHAT SCREEN =================
// class ChatScreen extends StatefulWidget {
//   final String chatRoomId;
//   final String receiverName;
//   const ChatScreen({required this.chatRoomId, required this.receiverName, super.key});
//   @override
//   State<ChatScreen> createState() => _ChatScreenState();
// }
// class _ChatScreenState extends State<ChatScreen> {
//   final TextEditingController _msg = TextEditingController();
//   final String myUid = FirebaseAuth.instance.currentUser!.uid;
//   void _send() {
//     if (_msg.text.trim().isEmpty) return;
//     FirebaseDatabase.instance.ref("chats/${widget.chatRoomId}").push().set({"sender": myUid, "text": _msg.text.trim(), "time": ServerValue.timestamp});
//     _msg.clear();
//   }
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Column(children: [
//         AppBar(title: Text(widget.receiverName), backgroundColor: Colors.transparent, elevation: 0),
//         Expanded(child: StreamBuilder(
//           stream: FirebaseDatabase.instance.ref("chats/${widget.chatRoomId}").onValue,
//           builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
//             if (!snapshot.hasData || snapshot.data!.snapshot.value == null) return const Center(child: Text("Start Chatting..."));
//             Map data = snapshot.data!.snapshot.value as Map;
//             var list = data.entries.toList()..sort((a,b) => b.value['time'].compareTo(a.value['time']));
//             return ListView.builder(reverse: true, itemCount: list.length, itemBuilder: (context, i) {
//               bool isMe = list[i].value['sender'] == myUid;
//               return Align(alignment: isMe ? Alignment.centerRight : Alignment.centerLeft, child: Container(padding: const EdgeInsets.all(12), margin: const EdgeInsets.all(8), decoration: BoxDecoration(color: isMe ? const Color(0xFF6A5AE0) : Colors.white10, borderRadius: BorderRadius.circular(15)), child: Text(list[i].value['text'])));
//             });
//           },
//         )),
//         Padding(padding: const EdgeInsets.all(15), child: Row(children: [
//           Expanded(child: GlassBox(padding: 5, child: TextField(controller: _msg, decoration: const InputDecoration(hintText: "Message...", border: InputBorder.none)))),
//           const SizedBox(width: 10),
//           FloatingActionButton(onPressed: _send, backgroundColor: Colors.amber, child: const Icon(Icons.send, color: Colors.black))
//         ]))
//       ]),
//     );
//   }
// }
//
// // ================= 8. AI REDESIGN SCREEN =================
// class AIRedesignScreen extends StatefulWidget {
//   const AIRedesignScreen({super.key});
//   @override
//   State<AIRedesignScreen> createState() => _AIRedesignScreenState();
// }
// class _AIRedesignScreenState extends State<AIRedesignScreen> {
//   File? _selectedImage;
//   String _aiAdvice = "Upload photo and get AI advice!";
//   bool _loading = false;
//   final String _apiKey = "AIzaSyAiR5vxV_od2COOTMT26MWmVIBJ-jLlva4";
//
//   Future<void> _pickImage() async {
//     final pickedFile = await ImagePicker().pickImage(source: ImageSource.gallery);
//     if (pickedFile != null) setState(() => _selectedImage = File(pickedFile.path));
//   }
//
//   void _analyzeDesign() async {
//     if (_selectedImage == null) return;
//     setState(() { _loading = true; _aiAdvice = "AI is thinking..."; });
//     try {
//       final model = GenerativeModel(model: 'gemini-1.5-flash-latest', apiKey: _apiKey);
//       final imageBytes = await _selectedImage!.readAsBytes();
//       final content = [Content.multi([TextPart("Suggest interior design for this room."), DataPart('image/jpeg', imageBytes)])];
//       final response = await model.generateContent(content);
//       setState(() { _aiAdvice = response.text ?? "No suggestions."; _loading = false; });
//     } catch (e) { setState(() { _aiAdvice = "Error: $e"; _loading = false; }); }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: SingleChildScrollView(
//         padding: const EdgeInsets.all(20),
//         child: Column(children: [
//           const Icon(Icons.auto_awesome, size: 60, color: Colors.amber),
//           const SizedBox(height: 10),
//           const Text("AI INTERIOR DESIGNER", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
//           const SizedBox(height: 30),
//           GestureDetector(
//             onTap: _pickImage,
//             child: Container(height: 250, width: double.infinity, decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(20)), child: _selectedImage == null ? const Icon(Icons.add_a_photo, size: 50) : ClipRRect(borderRadius: BorderRadius.circular(20), child: Image.file(_selectedImage!, fit: BoxFit.cover))),
//           ),
//           const SizedBox(height: 20),
//           _loading ? const CircularProgressIndicator() : ElevatedButton(onPressed: _analyzeDesign, child: const Text("ANALYZE")),
//           const SizedBox(height: 20),
//           GlassBox(child: Text(_aiAdvice)),
//         ]),
//       ),
//     );
//   }
// }
//
// // ================= 9. MY ADS & PROFILE =================
// class MyPropertiesScreen extends StatelessWidget {
//   const MyPropertiesScreen({super.key});
//   @override
//   Widget build(BuildContext context) {
//     String uid = FirebaseAuth.instance.currentUser!.uid;
//     return AppBackground(
//       child: StreamBuilder(
//         stream: FirebaseDatabase.instance.ref("properties").orderByChild("userId").equalTo(uid).onValue,
//         builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
//           if (!snapshot.hasData || snapshot.data!.snapshot.value == null) return const Center(child: Text("No ads yet"));
//           Map data = snapshot.data!.snapshot.value as Map;
//           return ListView(padding: const EdgeInsets.all(20), children: data.entries.map((e) => Card(child: ListTile(leading: Image.network(e.value['image'] ?? "", width: 50), title: Text(e.value['title'] ?? "No Title"), trailing: IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => FirebaseDatabase.instance.ref("properties/${e.key}").remove())))).toList());
//         },
//       ),
//     );
//   }
// }
// class UserProfileScreen extends StatelessWidget {
//   const UserProfileScreen({super.key});
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Center(child: ElevatedButton(onPressed: () { FirebaseAuth.instance.signOut(); Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthScreen())); }, child: const Text("Logout"))),
//     );
//   }
// }


// complete code second last
// import 'dart:convert';
// import 'dart:io';
// import 'dart:ui';
// import 'package:flutter/material.dart';
// import 'package:image_picker/image_picker.dart';
// import 'package:http/http.dart' as http;
// import 'package:firebase_core/firebase_core.dart';
// import 'package:firebase_database/firebase_database.dart';
// import 'package:firebase_auth/firebase_auth.dart';
// import 'package:panorama_viewer/panorama_viewer.dart';
// import 'package:url_launcher/url_launcher.dart';
// import 'package:speech_to_text/speech_to_text.dart' as stt;
// import 'package:google_generative_ai/google_generative_ai.dart';
// import 'package:geolocator/geolocator.dart';
// import 'package:geocoding/geocoding.dart';
// import 'package:google_maps_flutter/google_maps_flutter.dart';
//
// void main() async {
//   WidgetsFlutterBinding.ensureInitialized();
//   await Firebase.initializeApp();
//   runApp(const MyApp());
// }
//
// class MyApp extends StatelessWidget {
//   const MyApp({super.key});
//   @override
//   Widget build(BuildContext context) {
//     return MaterialApp(
//       debugShowCheckedModeBanner: false,
//       theme: ThemeData(brightness: Brightness.dark, fontFamily: 'sans-serif'),
//       home: const SplashScreen(),
//     );
//   }
// }
//
// // ================= UI HELPERS =================
// class AppBackground extends StatelessWidget {
//   final Widget child;
//   const AppBackground({required this.child, super.key});
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       body: Stack(
//         children: [
//           Container(
//             decoration: const BoxDecoration(
//               image: DecorationImage(
//                 image: NetworkImage("https://images.unsplash.com/photo-1582268611958-ebfd161ef9cf?q=80&w=2070"),
//                 fit: BoxFit.cover,
//               ),
//             ),
//           ),
//           Container(
//             decoration: BoxDecoration(
//               gradient: LinearGradient(
//                 begin: Alignment.topCenter,
//                 end: Alignment.bottomCenter,
//                 colors: [Colors.black.withOpacity(0.4), const Color(0xFF0D1B2E).withOpacity(0.96)],
//               ),
//             ),
//           ),
//           SafeArea(child: child),
//         ],
//       ),
//     );
//   }
// }
//
// class GlassBox extends StatelessWidget {
//   final Widget child;
//   final double padding;
//   const GlassBox({required this.child, this.padding = 20, super.key});
//   @override
//   Widget build(BuildContext context) {
//     return ClipRRect(
//       borderRadius: BorderRadius.circular(25),
//       child: BackdropFilter(
//         filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
//         child: Container(
//           padding: EdgeInsets.all(padding),
//           decoration: BoxDecoration(
//             color: Colors.white.withOpacity(0.08),
//             borderRadius: BorderRadius.circular(25),
//             border: Border.all(color: Colors.white.withOpacity(0.15)),
//           ),
//           child: child,
//         ),
//       ),
//     );
//   }
// }
//
// // ================= 1. SPLASH SCREEN =================
// class SplashScreen extends StatefulWidget {
//   const SplashScreen({super.key});
//   @override
//   State<SplashScreen> createState() => _SplashScreenState();
// }
// class _SplashScreenState extends State<SplashScreen> {
//   @override
//   void initState() {
//     super.initState();
//     Future.delayed(const Duration(seconds: 3), () {
//       if (FirebaseAuth.instance.currentUser != null) {
//         Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNavigation()));
//       } else {
//         Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthScreen()));
//       }
//     });
//   }
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Center(
//         child: Column(
//           mainAxisAlignment: MainAxisAlignment.center,
//           children: const [
//             Icon(Icons.home_work_rounded, size: 100, color: Color(0xFFFFD700)),
//             SizedBox(height: 20),
//             Text("Virtual Tour App", style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
//             Text("Explore Properties in 360°", style: TextStyle(color: Colors.white54)),
//           ],
//         ),
//       ),
//     );
//   }
// }
//
// // ================= 2. AUTH SCREEN =================
// class AuthScreen extends StatefulWidget {
//   const AuthScreen({super.key});
//   @override
//   State<AuthScreen> createState() => _AuthScreenState();
// }
// class _AuthScreenState extends State<AuthScreen> {
//   final _email = TextEditingController(), _pass = TextEditingController(), _name = TextEditingController();
//   bool isLogin = true, loading = false;
//
//   Future<void> _handleAuth() async {
//     setState(() => loading = true);
//     try {
//       if (isLogin) {
//         await FirebaseAuth.instance.signInWithEmailAndPassword(email: _email.text.trim(), password: _pass.text.trim());
//       } else {
//         UserCredential u = await FirebaseAuth.instance.createUserWithEmailAndPassword(email: _email.text.trim(), password: _pass.text.trim());
//         await FirebaseDatabase.instance.ref("users/${u.user!.uid}").set({"name": _name.text.trim(), "email": _email.text.trim()});
//       }
//       Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNavigation()));
//     } catch (e) {
//       ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
//     }
//     setState(() => loading = false);
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Center(
//         child: SingleChildScrollView(
//           padding: const EdgeInsets.all(30),
//           child: GlassBox(
//             child: Column(
//               children: [
//                 Text(isLogin ? "Login" : "Register", style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
//                 const SizedBox(height: 30),
//                 if (!isLogin) ...[_field(_name, "Full Name", Icons.person), const SizedBox(height: 15)],
//                 _field(_email, "Email", Icons.email),
//                 const SizedBox(height: 15),
//                 _field(_pass, "Password", Icons.lock, isPass: true),
//                 const SizedBox(height: 30),
//                 loading ? const CircularProgressIndicator() : Container(
//                   width: double.infinity, height: 55,
//                   decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF6A5AE0), Color(0xFF9086E9)]), borderRadius: BorderRadius.circular(15)),
//                   child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.transparent, shadowColor: Colors.transparent), onPressed: _handleAuth, child: Text(isLogin ? "LOGIN" : "SIGN UP")),
//                 ),
//                 TextButton(onPressed: () => setState(() => isLogin = !isLogin), child: Text(isLogin ? "Create account" : "Back to Login", style: const TextStyle(color: Colors.white70))),
//               ],
//             ),
//           ),
//         ),
//       ),
//     );
//   }
//   Widget _field(TextEditingController c, String h, IconData i, {bool isPass = false}) => TextField(controller: c, obscureText: isPass, decoration: InputDecoration(hintText: h, prefixIcon: Icon(i, color: Colors.white70), filled: true, fillColor: Colors.white10, border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none)));
// }
//
// // ================= 3. NAVIGATION =================
// class MainNavigation extends StatefulWidget {
//   const MainNavigation({super.key});
//   @override
//   State<MainNavigation> createState() => _MainNavigationState();
// }
//
// class _MainNavigationState extends State<MainNavigation> {
//   int _idx = 0;
//   String currentCity = "All";
//   String searchQuery = "";
//   final List<String> cityList = ["All", "Sargodha", "Lahore", "Islamabad", "Karachi", "Faisalabad"];
//
//   late stt.SpeechToText _speech;
//   bool _isListening = false;
//   final TextEditingController _searchController = TextEditingController();
//
//   @override
//   void initState() {
//     super.initState();
//     _speech = stt.SpeechToText();
//   }
//
//   void _listen() async {
//     if (!_isListening) {
//       bool available = await _speech.initialize();
//       if (available) {
//         setState(() => _isListening = true);
//         _speech.listen(onResult: (val) {
//           setState(() {
//             _searchController.text = val.recognizedWords;
//             searchQuery = val.recognizedWords;
//             if (val.finalResult) _isListening = false;
//           });
//         });
//       }
//     } else {
//       setState(() => _isListening = false);
//       _speech.stop();
//     }
//   }
//
//   void _showCityDialog() {
//     showDialog(
//       context: context,
//       builder: (context) => SimpleDialog(
//         title: const Text("Select City"),
//         backgroundColor: const Color(0xFF0D1B2E),
//         children: cityList.map((c) => SimpleDialogOption(
//           onPressed: () {
//             setState(() => currentCity = c);
//             Navigator.pop(context);
//           },
//           child: Text(c, style: TextStyle(color: currentCity == c ? Colors.amber : Colors.white)),
//         )).toList(),
//       ),
//     );
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     final _p = [
//       PropertyList(filterCity: currentCity, query: searchQuery),
//       const AIRedesignScreen(),
//       const PropertyAddScreen(),
//       const MyPropertiesScreen(),
//       const UserProfileScreen()
//     ];
//
//     return Scaffold(
//       extendBody: true,
//       appBar: _idx == 0 ? AppBar(
//         toolbarHeight: 80,
//         backgroundColor: Colors.transparent,
//         elevation: 0,
//         title: GlassBox(
//           padding: 5,
//           child: TextField(
//             controller: _searchController,
//             onChanged: (v) => setState(() => searchQuery = v),
//             decoration: InputDecoration(
//               hintText: _isListening ? "Listening..." : "Search properties...",
//               prefixIcon: const Icon(Icons.search, color: Colors.amber),
//               suffixIcon: IconButton(
//                 icon: Icon(_isListening ? Icons.mic : Icons.mic_none, color: _isListening ? Colors.red : Colors.white70),
//                 onPressed: _listen,
//               ),
//               border: InputBorder.none,
//             ),
//           ),
//         ),
//         actions: [IconButton(icon: const Icon(Icons.location_on, color: Colors.amber), onPressed: _showCityDialog)],
//       ) : null,
//       bottomNavigationBar: ClipRect(
//         child: BackdropFilter(
//           filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
//           child: BottomNavigationBar(
//             currentIndex: _idx, onTap: (i) => setState(() => _idx = i),
//             type: BottomNavigationBarType.fixed, selectedItemColor: const Color(0xFFFFD700),
//             unselectedItemColor: Colors.white54,
//             backgroundColor: const Color(0xFF0D1B2E).withOpacity(0.8),
//             items: const [
//               BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
//               BottomNavigationBarItem(icon: Icon(Icons.auto_awesome), label: "AI Design"),
//               BottomNavigationBarItem(icon: Icon(Icons.add_box), label: "Post"),
//               BottomNavigationBarItem(icon: Icon(Icons.list_alt), label: "Ads"),
//               BottomNavigationBarItem(icon: Icon(Icons.person), label: "Profile"),
//             ],
//           ),
//         ),
//       ),
//       body: _p[_idx],
//     );
//   }
// }
//
// // ================= 4. PROPERTY LIST =================
// class PropertyList extends StatelessWidget {
//   final String filterCity;
//   final String query;
//   const PropertyList({required this.filterCity, required this.query, super.key});
//
//   @override
//   Widget build(BuildContext context) {
//     Query dbQuery = FirebaseDatabase.instance.ref("properties");
//     if (filterCity != "All") dbQuery = dbQuery.orderByChild("location").equalTo(filterCity);
//
//     return AppBackground(
//       child: StreamBuilder(
//         stream: dbQuery.onValue,
//         builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
//           if (!snapshot.hasData || snapshot.data!.snapshot.value == null) return Center(child: Text("No properties in $filterCity"));
//           Map data = snapshot.data!.snapshot.value as Map;
//           List items = data.entries.where((e) => e.value['title'].toString().toLowerCase().contains(query.toLowerCase())).toList();
//
//           if (items.isEmpty) return const Center(child: Text("No matches found"));
//
//           return ListView.builder(
//             padding: const EdgeInsets.all(20),
//             itemCount: items.length,
//             itemBuilder: (context, i) {
//               var p = items[i].value;
//               return GestureDetector(
//                 onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DetailScreen(p))),
//                 child: Container(
//                   margin: const EdgeInsets.only(bottom: 20),
//                   child: GlassBox(padding: 0, child: Column(children: [
//                     ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(25)), child: Image.network(p['image'] ?? "https://via.placeholder.com/150", height: 180, width: double.infinity, fit: BoxFit.cover)),
//                     Padding(padding: const EdgeInsets.all(15), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
//                       Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
//                         Text(p['title'] ?? "No Title", style: const TextStyle(fontWeight: FontWeight.bold)),
//                         Text(p['location'] ?? "No Location", style: const TextStyle(fontSize: 12, color: Colors.white54)),
//                       ]),
//                       Text("Rs. ${p['price'] ?? "0"}", style: const TextStyle(color: Colors.amber)),
//                     ])),
//                   ])),
//                 ),
//               );
//             },
//           );
//         },
//       ),
//     );
//   }
// }
//
// // ================= 5. ADD PROPERTY =================
// class PropertyAddScreen extends StatefulWidget {
//   const PropertyAddScreen({super.key});
//   @override
//   State<PropertyAddScreen> createState() => _PropertyAddScreenState();
// }
//
// class _PropertyAddScreenState extends State<PropertyAddScreen> {
//   final t = TextEditingController(), p = TextEditingController(), l = TextEditingController();
//   List<File> _images = [];
//   List<TextEditingController> _labels = [];
//   bool up = false;
//   LatLng pos = const LatLng(31.5204, 74.3587);
//   GoogleMapController? mapController;
//
//   Future<void> _pickImage(ImageSource source) async {
//     final picker = ImagePicker();
//     if (source == ImageSource.gallery) {
//       final List<XFile> pickedFiles = await picker.pickMultiImage();
//       if (pickedFiles.isNotEmpty) {
//         setState(() {
//           for (var file in pickedFiles) {
//             _images.add(File(file.path));
//             _labels.add(TextEditingController(text: "Room ${_images.length}"));
//           }
//         });
//       }
//     } else {
//       final XFile? pickedFile = await picker.pickImage(source: ImageSource.camera);
//       if (pickedFile != null) {
//         setState(() {
//           _images.add(File(pickedFile.path));
//           _labels.add(TextEditingController(text: "Room ${_images.length}"));
//         });
//       }
//     }
//   }
//
//   Future<void> _getCurrentLocation() async {
//     try {
//       Position position = await Geolocator.getCurrentPosition();
//       setState(() {
//         pos = LatLng(position.latitude, position.longitude);
//         mapController?.animateCamera(CameraUpdate.newLatLng(pos));
//         _updateAddress(pos);
//       });
//     } catch(e) {
//       ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Location Error: $e")));
//     }
//   }
//
//   Future<void> _updateAddress(LatLng p) async {
//     List<Placemark> marks = await placemarkFromCoordinates(p.latitude, p.longitude);
//     if(marks.isNotEmpty) setState(() => l.text = marks[0].locality ?? "");
//   }
//
//   Future<void> _publish() async {
//     if (_images.isEmpty || t.text.isEmpty) return;
//     setState(() => up = true);
//     List<Map<String, String>> uploadedList = [];
//
//     try {
//       for (int i = 0; i < _images.length; i++) {
//         var req = http.MultipartRequest('POST', Uri.parse('https://api.imgbb.com/1/upload?key=a807c4d32a229c8bcaf4318f9ade3aac'));
//         req.files.add(await http.MultipartFile.fromPath('image', _images[i].path));
//         var res = await req.send();
//         var responseString = await res.stream.bytesToString();
//         var decoded = jsonDecode(responseString);
//
//         if(decoded['data'] != null) {
//           var link = decoded['data']['url'];
//           uploadedList.add({"url": link, "label": _labels[i].text});
//         } else {
//           throw "ImgBB Upload Failed: ${decoded['error']['message']}";
//         }
//       }
//
//       await FirebaseDatabase.instance.ref("properties").push().set({
//         "title": t.text, "price": p.text, "location": l.text,
//         "image": uploadedList[0]['url'],
//         "imagesList": uploadedList,
//         "lat": pos.latitude, "lng": pos.longitude,
//         "userId": FirebaseAuth.instance.currentUser!.uid
//       });
//       Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNavigation()));
//     } catch (e) {
//       setState(() => up = false);
//       ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
//     }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: SingleChildScrollView(
//         padding: const EdgeInsets.all(20),
//         child: GlassBox(child: Column(children: [
//           const Text("Select 360° Photos", style: TextStyle(fontWeight: FontWeight.bold)),
//           const SizedBox(height: 10),
//           Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
//             ElevatedButton.icon(onPressed: () => _pickImage(ImageSource.camera), icon: const Icon(Icons.camera_alt), label: const Text("Camera")),
//             ElevatedButton.icon(onPressed: () => _pickImage(ImageSource.gallery), icon: const Icon(Icons.photo_library), label: const Text("Gallery")),
//           ]),
//           const SizedBox(height: 15),
//           if(_images.isNotEmpty) SizedBox(
//             height: 130,
//             child: ListView.builder(
//               scrollDirection: Axis.horizontal,
//               itemCount: _images.length,
//               itemBuilder: (ctx, i) => Padding(
//                 padding: const EdgeInsets.only(right: 10),
//                 child: Column(children: [
//                   ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.file(_images[i], width: 70, height: 70, fit: BoxFit.cover)),
//                   SizedBox(width: 70, child: TextField(controller: _labels[i], style: const TextStyle(fontSize: 10), decoration: const InputDecoration(hintText: "Label")))
//                 ]),
//               ),
//             ),
//           ),
//           TextField(controller: t, decoration: const InputDecoration(hintText: "Title")),
//           TextField(controller: p, decoration: const InputDecoration(hintText: "Price")),
//           TextField(controller: l, decoration: const InputDecoration(hintText: "Location")),
//           const SizedBox(height: 10),
//           ElevatedButton.icon(onPressed: _getCurrentLocation, icon: const Icon(Icons.my_location), label: const Text("Get GPS Location")),
//           const SizedBox(height: 15),
//           SizedBox(height: 150, child: ClipRRect(borderRadius: BorderRadius.circular(15), child: GoogleMap(initialCameraPosition: CameraPosition(target: pos, zoom: 12), onMapCreated: (c) => mapController = c, onTap: (n)=> setState(()=> pos = n), markers: {Marker(markerId: const MarkerId("1"), position: pos)}))),
//           const SizedBox(height: 15),
//           up ? const CircularProgressIndicator() : ElevatedButton(onPressed: _publish, child: const Text("PUBLISH"))
//         ])),
//       ),
//     );
//   }
// }
//
// // ================= 6. DETAIL SCREEN (FIXED FOR DISTORTION & SEQUENCE) =================
// class DetailScreen extends StatefulWidget {
//   final dynamic p;
//   const DetailScreen(this.p, {super.key});
//   @override
//   State<DetailScreen> createState() => _DetailScreenState();
// }
//
// class _DetailScreenState extends State<DetailScreen> {
//   late String currentUrl;
//   late String currentLabel;
//
//   @override
//   void initState() {
//     super.initState();
//     currentUrl = widget.p['image'] ?? "";
//     currentLabel = "Main View";
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     // Labels ke mutabiq images ko sort karna
//     List tourList = List.from(widget.p['imagesList'] ?? []);
//     tourList.sort((a, b) => (a['label'] ?? "").toString().compareTo((b['label'] ?? "").toString()));
//
//     return AppBackground(
//       child: Column(children: [
//         Expanded(
//           child: PanoramaViewer(
//             key: ValueKey(currentUrl),
//             zoom: 1.0,
//             minZoom: 1.0, // Distortion kam karne ke liye min zoom fix kiya
//             maxZoom: 1.5,
//             sensitivity: 1.5,
//             animSpeed: 0.1,
//             sensorControl: SensorControl.orientation,
//             child: Image.network(
//               currentUrl,
//               fit: BoxFit.contain, // Wide angle photos ke liye best fit
//             ),
//             hotspots: tourList.map((item) {
//               int index = tourList.indexOf(item);
//               if (item['url'] == currentUrl) return Hotspot(latitude: 0, longitude: 0, widget: const SizedBox());
//
//               return Hotspot(
//                 latitude: -20.0,
//                 longitude: (index * (360 / tourList.length)) - 180, // Icons ko poore view mein phaila diya
//                 width: 80,
//                 height: 80,
//                 widget: GestureDetector(
//                   onTap: () {
//                     setState(() {
//                       currentUrl = item['url'];
//                       currentLabel = item['label'];
//                     });
//                   },
//                   child: Column(
//                     mainAxisSize: MainAxisSize.min,
//                     children: [
//                       const Icon(Icons.double_arrow_rounded, color: Colors.amber, size: 45),
//                       Container(
//                         padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
//                         decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(10)),
//                         child: Text(item['label'] ?? "Next", style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold)),
//                       ),
//                     ],
//                   ),
//                 ),
//               );
//             }).toList(),
//           ),
//         ),
//         Padding(
//           padding: const EdgeInsets.all(20),
//           child: GlassBox(child: Column(children: [
//             Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
//               Text(widget.p['title'] ?? "Property", style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
//               Text("Rs. ${widget.p['price']}", style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
//             ]),
//             const SizedBox(height: 5),
//             Text("Viewing: $currentLabel", style: const TextStyle(color: Colors.white70)),
//             const SizedBox(height: 15),
//             Row(children: [
//               Expanded(child: ElevatedButton.icon(
//                   style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6A5AE0)),
//                   icon: const Icon(Icons.chat),
//                   onPressed: () {
//                     String myId = FirebaseAuth.instance.currentUser!.uid;
//                     String ownerId = widget.p['userId'] ?? "";
//                     if(myId == ownerId) return;
//                     List<String> ids = [myId, ownerId]; ids.sort();
//                     Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(chatRoomId: ids.join("_"), receiverName: widget.p['title'])));
//                   },
//                   label: const Text("CHAT")
//               )),
//               const SizedBox(width: 10),
//               Expanded(child: ElevatedButton.icon(
//                   style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
//                   icon: const Icon(Icons.directions),
//                   onPressed: () async => await launchUrl(Uri.parse("google.navigation:q=${widget.p['lat']},${widget.p['lng']}")),
//                   label: const Text("ROUTE")
//               )),
//             ])
//           ])),
//         )
//       ]),
//     );
//   }
// }
//
// // ================= 7. CHAT SCREEN =================
// class ChatScreen extends StatefulWidget {
//   final String chatRoomId;
//   final String receiverName;
//   const ChatScreen({required this.chatRoomId, required this.receiverName, super.key});
//   @override
//   State<ChatScreen> createState() => _ChatScreenState();
// }
// class _ChatScreenState extends State<ChatScreen> {
//   final TextEditingController _msg = TextEditingController();
//   final String myUid = FirebaseAuth.instance.currentUser!.uid;
//   void _send() {
//     if (_msg.text.trim().isEmpty) return;
//     FirebaseDatabase.instance.ref("chats/${widget.chatRoomId}").push().set({"sender": myUid, "text": _msg.text.trim(), "time": ServerValue.timestamp});
//     _msg.clear();
//   }
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Column(children: [
//         AppBar(title: Text(widget.receiverName), backgroundColor: Colors.transparent, elevation: 0),
//         Expanded(child: StreamBuilder(
//           stream: FirebaseDatabase.instance.ref("chats/${widget.chatRoomId}").onValue,
//           builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
//             if (!snapshot.hasData || snapshot.data!.snapshot.value == null) return const Center(child: Text("Start Chatting..."));
//             Map data = snapshot.data!.snapshot.value as Map;
//             var list = data.entries.toList()..sort((a,b) => b.value['time'].compareTo(a.value['time']));
//             return ListView.builder(reverse: true, itemCount: list.length, itemBuilder: (context, i) {
//               bool isMe = list[i].value['sender'] == myUid;
//               return Align(alignment: isMe ? Alignment.centerRight : Alignment.centerLeft, child: Container(padding: const EdgeInsets.all(12), margin: const EdgeInsets.all(8), decoration: BoxDecoration(color: isMe ? const Color(0xFF6A5AE0) : Colors.white10, borderRadius: BorderRadius.circular(15)), child: Text(list[i].value['text'])));
//             });
//           },
//         )),
//         Padding(padding: const EdgeInsets.all(15), child: Row(children: [
//           Expanded(child: GlassBox(padding: 5, child: TextField(controller: _msg, decoration: const InputDecoration(hintText: "Message...", border: InputBorder.none)))),
//           const SizedBox(width: 10),
//           FloatingActionButton(onPressed: _send, backgroundColor: Colors.amber, child: const Icon(Icons.send, color: Colors.black))
//         ]))
//       ]),
//     );
//   }
// }
//
// // ================= 8. AI REDESIGN SCREEN =================
// class AIRedesignScreen extends StatefulWidget {
//   const AIRedesignScreen({super.key});
//   @override
//   State<AIRedesignScreen> createState() => _AIRedesignScreenState();
// }
// class _AIRedesignScreenState extends State<AIRedesignScreen> {
//   File? _selectedImage;
//   String _aiAdvice = "Upload photo and get AI advice!";
//   bool _loading = false;
//   final String _apiKey = "AIzaSyAiR5vxV_od2COOTMT26MWmVIBJ-jLlva4";
//
//   Future<void> _pickImage() async {
//     final pickedFile = await ImagePicker().pickImage(source: ImageSource.gallery);
//     if (pickedFile != null) setState(() => _selectedImage = File(pickedFile.path));
//   }
//
//   void _analyzeDesign() async {
//     if (_selectedImage == null) return;
//     setState(() { _loading = true; _aiAdvice = "AI is thinking..."; });
//     try {
//       final model = GenerativeModel(model: 'gemini-1.5-flash-latest', apiKey: _apiKey);
//       final imageBytes = await _selectedImage!.readAsBytes();
//       final content = [Content.multi([TextPart("Suggest interior design for this room."), DataPart('image/jpeg', imageBytes)])];
//       final response = await model.generateContent(content);
//       setState(() { _aiAdvice = response.text ?? "No suggestions."; _loading = false; });
//     } catch (e) { setState(() { _aiAdvice = "Error: $e"; _loading = false; }); }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: SingleChildScrollView(
//         padding: const EdgeInsets.all(20),
//         child: Column(children: [
//           const Icon(Icons.auto_awesome, size: 60, color: Colors.amber),
//           const SizedBox(height: 10),
//           const Text("AI INTERIOR DESIGNER", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
//           const SizedBox(height: 30),
//           GestureDetector(
//             onTap: _pickImage,
//             child: Container(height: 250, width: double.infinity, decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(20)), child: _selectedImage == null ? const Icon(Icons.add_a_photo, size: 50) : ClipRRect(borderRadius: BorderRadius.circular(20), child: Image.file(_selectedImage!, fit: BoxFit.cover))),
//           ),
//           const SizedBox(height: 20),
//           _loading ? const CircularProgressIndicator() : ElevatedButton(onPressed: _analyzeDesign, child: const Text("ANALYZE")),
//           const SizedBox(height: 20),
//           GlassBox(child: Text(_aiAdvice)),
//         ]),
//       ),
//     );
//   }
// }
//
// // ================= 9. MY ADS & PROFILE =================
// class MyPropertiesScreen extends StatelessWidget {
//   const MyPropertiesScreen({super.key});
//   @override
//   Widget build(BuildContext context) {
//     String uid = FirebaseAuth.instance.currentUser!.uid;
//     return AppBackground(
//       child: StreamBuilder(
//         stream: FirebaseDatabase.instance.ref("properties").orderByChild("userId").equalTo(uid).onValue,
//         builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
//           if (!snapshot.hasData || snapshot.data!.snapshot.value == null) return const Center(child: Text("No ads yet"));
//           Map data = snapshot.data!.snapshot.value as Map;
//           return ListView(padding: const EdgeInsets.all(20), children: data.entries.map((e) => Card(child: ListTile(leading: Image.network(e.value['image'] ?? "", width: 50), title: Text(e.value['title'] ?? "No Title"), trailing: IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => FirebaseDatabase.instance.ref("properties/${e.key}").remove())))).toList());
//         },
//       ),
//     );
//   }
// }
// class UserProfileScreen extends StatelessWidget {
//   const UserProfileScreen({super.key});
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Center(child: ElevatedButton(onPressed: () { FirebaseAuth.instance.signOut(); Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthScreen())); }, child: const Text("Logout"))),
//     );
//   }
// }


// import 'dart:convert';
// import 'dart:io';
// import 'dart:ui';
// import 'package:flutter/material.dart';
// import 'package:image_picker/image_picker.dart';
// import 'package:http/http.dart' as http;
// import 'package:firebase_core/firebase_core.dart';
// import 'package:firebase_database/firebase_database.dart';
// import 'package:firebase_auth/firebase_auth.dart';
// import 'package:panorama_viewer/panorama_viewer.dart';
// import 'package:url_launcher/url_launcher.dart';
// import 'package:speech_to_text/speech_to_text.dart' as stt;
// import 'package:google_generative_ai/google_generative_ai.dart';
// import 'package:geolocator/geolocator.dart';
// import 'package:geocoding/geocoding.dart';
// import 'package:google_maps_flutter/google_maps_flutter.dart';
//
// void main() async {
//   WidgetsFlutterBinding.ensureInitialized();
//   await Firebase.initializeApp();
//   runApp(const MyApp());
// }
//
// class MyApp extends StatelessWidget {
//   const MyApp({super.key});
//   @override
//   Widget build(BuildContext context) {
//     return MaterialApp(
//       debugShowCheckedModeBanner: false,
//       theme: ThemeData(brightness: Brightness.dark, fontFamily: 'sans-serif'),
//       home: const SplashScreen(),
//     );
//   }
// }
//
// // ================= UI HELPERS =================
// class AppBackground extends StatelessWidget {
//   final Widget child;
//   const AppBackground({required this.child, super.key});
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       body: Stack(
//         children: [
//           Container(
//             decoration: const BoxDecoration(
//               image: DecorationImage(
//                 image: NetworkImage("https://images.unsplash.com/photo-1582268611958-ebfd161ef9cf?q=80&w=2070"),
//                 fit: BoxFit.cover,
//               ),
//             ),
//           ),
//           Container(
//             decoration: BoxDecoration(
//               gradient: LinearGradient(
//                 begin: Alignment.topCenter,
//                 end: Alignment.bottomCenter,
//                 colors: [Colors.black.withOpacity(0.4), const Color(0xFF0D1B2E).withOpacity(0.96)],
//               ),
//             ),
//           ),
//           SafeArea(child: child),
//         ],
//       ),
//     );
//   }
// }
//
// class GlassBox extends StatelessWidget {
//   final Widget child;
//   final double padding;
//   const GlassBox({required this.child, this.padding = 20, super.key});
//   @override
//   Widget build(BuildContext context) {
//     return ClipRRect(
//       borderRadius: BorderRadius.circular(25),
//       child: BackdropFilter(
//         filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
//         child: Container(
//           padding: EdgeInsets.all(padding),
//           decoration: BoxDecoration(
//             color: Colors.white.withOpacity(0.08),
//             borderRadius: BorderRadius.circular(25),
//             border: Border.all(color: Colors.white.withOpacity(0.15)),
//           ),
//           child: child,
//         ),
//       ),
//     );
//   }
// }
//
// // ================= 1. SPLASH SCREEN =================
// class SplashScreen extends StatefulWidget {
//   const SplashScreen({super.key});
//   @override
//   State<SplashScreen> createState() => _SplashScreenState();
// }
// class _SplashScreenState extends State<SplashScreen> {
//   @override
//   void initState() {
//     super.initState();
//     Future.delayed(const Duration(seconds: 3), () {
//       if (FirebaseAuth.instance.currentUser != null) {
//         Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNavigation()));
//       } else {
//         Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthScreen()));
//       }
//     });
//   }
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Center(
//         child: Column(
//           mainAxisAlignment: MainAxisAlignment.center,
//           children: const [
//             Icon(Icons.home_work_rounded, size: 100, color: Color(0xFFFFD700)),
//             SizedBox(height: 20),
//             Text("Virtual Tour App", style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
//             Text("Explore Properties in 360°", style: TextStyle(color: Colors.white54)),
//           ],
//         ),
//       ),
//     );
//   }
// }
//
// // ================= 2. AUTH SCREEN =================
// class AuthScreen extends StatefulWidget {
//   const AuthScreen({super.key});
//   @override
//   State<AuthScreen> createState() => _AuthScreenState();
// }
// class _AuthScreenState extends State<AuthScreen> {
//   final _email = TextEditingController(), _pass = TextEditingController(), _name = TextEditingController();
//   bool isLogin = true, loading = false;
//
//   Future<void> _handleAuth() async {
//     setState(() => loading = true);
//     try {
//       if (isLogin) {
//         await FirebaseAuth.instance.signInWithEmailAndPassword(email: _email.text.trim(), password: _pass.text.trim());
//       } else {
//         UserCredential u = await FirebaseAuth.instance.createUserWithEmailAndPassword(email: _email.text.trim(), password: _pass.text.trim());
//         await FirebaseDatabase.instance.ref("users/${u.user!.uid}").set({"name": _name.text.trim(), "email": _email.text.trim()});
//       }
//       Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNavigation()));
//     } catch (e) {
//       ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
//     }
//     setState(() => loading = false);
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Center(
//         child: SingleChildScrollView(
//           padding: const EdgeInsets.all(30),
//           child: GlassBox(
//             child: Column(
//               children: [
//                 Text(isLogin ? "Login" : "Register", style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
//                 const SizedBox(height: 30),
//                 if (!isLogin) ...[_field(_name, "Full Name", Icons.person), const SizedBox(height: 15)],
//                 _field(_email, "Email", Icons.email),
//                 const SizedBox(height: 15),
//                 _field(_pass, "Password", Icons.lock, isPass: true),
//                 const SizedBox(height: 30),
//                 loading ? const CircularProgressIndicator() : Container(
//                   width: double.infinity, height: 55,
//                   decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF6A5AE0), Color(0xFF9086E9)]), borderRadius: BorderRadius.circular(15)),
//                   child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.transparent, shadowColor: Colors.transparent), onPressed: _handleAuth, child: Text(isLogin ? "LOGIN" : "SIGN UP")),
//                 ),
//                 TextButton(onPressed: () => setState(() => isLogin = !isLogin), child: Text(isLogin ? "Create account" : "Back to Login", style: const TextStyle(color: Colors.white70))),
//               ],
//             ),
//           ),
//         ),
//       ),
//     );
//   }
//   Widget _field(TextEditingController c, String h, IconData i, {bool isPass = false}) => TextField(controller: c, obscureText: isPass, decoration: InputDecoration(hintText: h, prefixIcon: Icon(i, color: Colors.white70), filled: true, fillColor: Colors.white10, border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none)));
// }
//
// // ================= 3. NAVIGATION =================
// class MainNavigation extends StatefulWidget {
//   const MainNavigation({super.key});
//   @override
//   State<MainNavigation> createState() => _MainNavigationState();
// }
//
// class _MainNavigationState extends State<MainNavigation> {
//   int _idx = 0;
//   String currentCity = "All";
//   String searchQuery = "";
//   final List<String> cityList = ["All", "Sargodha", "Lahore", "Islamabad", "Karachi", "Faisalabad"];
//
//   late stt.SpeechToText _speech;
//   bool _isListening = false;
//   final TextEditingController _searchController = TextEditingController();
//
//   @override
//   void initState() {
//     super.initState();
//     _speech = stt.SpeechToText();
//   }
//
//   void _listen() async {
//     if (!_isListening) {
//       bool available = await _speech.initialize();
//       if (available) {
//         setState(() => _isListening = true);
//         _speech.listen(onResult: (val) {
//           setState(() {
//             _searchController.text = val.recognizedWords;
//             searchQuery = val.recognizedWords;
//             if (val.finalResult) _isListening = false;
//           });
//         });
//       }
//     } else {
//       setState(() => _isListening = false);
//       _speech.stop();
//     }
//   }
//
//   void _showCityDialog() {
//     showDialog(
//       context: context,
//       builder: (context) => SimpleDialog(
//         title: const Text("Select City"),
//         backgroundColor: const Color(0xFF0D1B2E),
//         children: cityList.map((c) => SimpleDialogOption(
//           onPressed: () {
//             setState(() => currentCity = c);
//             Navigator.pop(context);
//           },
//           child: Text(c, style: TextStyle(color: currentCity == c ? Colors.amber : Colors.white)),
//         )).toList(),
//       ),
//     );
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     final _p = [
//       PropertyList(filterCity: currentCity, query: searchQuery),
//       const AIRedesignScreen(),
//       const PropertyAddScreen(),
//       const MyPropertiesScreen(),
//       const UserProfileScreen()
//     ];
//
//     return Scaffold(
//       extendBody: true,
//       appBar: _idx == 0 ? AppBar(
//         toolbarHeight: 80,
//         backgroundColor: Colors.transparent,
//         elevation: 0,
//         title: GlassBox(
//           padding: 5,
//           child: TextField(
//             controller: _searchController,
//             onChanged: (v) => setState(() => searchQuery = v),
//             decoration: InputDecoration(
//               hintText: _isListening ? "Listening..." : "Search properties...",
//               prefixIcon: const Icon(Icons.search, color: Colors.amber),
//               suffixIcon: IconButton(
//                 icon: Icon(_isListening ? Icons.mic : Icons.mic_none, color: _isListening ? Colors.red : Colors.white70),
//                 onPressed: _listen,
//               ),
//               border: InputBorder.none,
//             ),
//           ),
//         ),
//         actions: [IconButton(icon: const Icon(Icons.location_on, color: Colors.amber), onPressed: _showCityDialog)],
//       ) : null,
//       bottomNavigationBar: ClipRect(
//         child: BackdropFilter(
//           filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
//           child: BottomNavigationBar(
//             currentIndex: _idx, onTap: (i) => setState(() => _idx = i),
//             type: BottomNavigationBarType.fixed, selectedItemColor: const Color(0xFFFFD700),
//             unselectedItemColor: Colors.white54,
//             backgroundColor: const Color(0xFF0D1B2E).withOpacity(0.8),
//             items: const [
//               BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
//               BottomNavigationBarItem(icon: Icon(Icons.auto_awesome), label: "AI Design"),
//               BottomNavigationBarItem(icon: Icon(Icons.add_box), label: "Post"),
//               BottomNavigationBarItem(icon: Icon(Icons.list_alt), label: "Ads"),
//               BottomNavigationBarItem(icon: Icon(Icons.person), label: "Profile"),
//             ],
//           ),
//         ),
//       ),
//       body: _p[_idx],
//     );
//   }
// }
//
// // ================= 4. PROPERTY LIST =================
// class PropertyList extends StatelessWidget {
//   final String filterCity;
//   final String query;
//   const PropertyList({required this.filterCity, required this.query, super.key});
//
//   @override
//   Widget build(BuildContext context) {
//     Query dbQuery = FirebaseDatabase.instance.ref("properties");
//     if (filterCity != "All") dbQuery = dbQuery.orderByChild("location").equalTo(filterCity);
//
//     return AppBackground(
//       child: StreamBuilder(
//         stream: dbQuery.onValue,
//         builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
//           if (!snapshot.hasData || snapshot.data!.snapshot.value == null) return Center(child: Text("No properties in $filterCity"));
//           Map data = snapshot.data!.snapshot.value as Map;
//           List items = data.entries.where((e) => e.value['title'].toString().toLowerCase().contains(query.toLowerCase())).toList();
//
//           if (items.isEmpty) return const Center(child: Text("No matches found"));
//
//           return ListView.builder(
//             padding: const EdgeInsets.all(20),
//             itemCount: items.length,
//             itemBuilder: (context, i) {
//               var p = items[i].value;
//               return GestureDetector(
//                 onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DetailScreen(p))),
//                 child: Container(
//                   margin: const EdgeInsets.only(bottom: 20),
//                   child: GlassBox(padding: 0, child: Column(children: [
//                     ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(25)), child: Image.network(p['image'] ?? "https://via.placeholder.com/150", height: 180, width: double.infinity, fit: BoxFit.cover)),
//                     Padding(padding: const EdgeInsets.all(15), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
//                       Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
//                         Text(p['title'] ?? "No Title", style: const TextStyle(fontWeight: FontWeight.bold)),
//                         Text(p['location'] ?? "No Location", style: const TextStyle(fontSize: 12, color: Colors.white54)),
//                       ]),
//                       Text("Rs. ${p['price'] ?? "0"}", style: const TextStyle(color: Colors.amber)),
//                     ])),
//                   ])),
//                 ),
//               );
//             },
//           );
//         },
//       ),
//     );
//   }
// }
//
// // ================= 5. ADD PROPERTY =================
// class PropertyAddScreen extends StatefulWidget {
//   const PropertyAddScreen({super.key});
//   @override
//   State<PropertyAddScreen> createState() => _PropertyAddScreenState();
// }
//
// class _PropertyAddScreenState extends State<PropertyAddScreen> {
//   final t = TextEditingController(), p = TextEditingController(), l = TextEditingController();
//   List<File> _images = [];
//   List<TextEditingController> _labels = [];
//   bool up = false;
//   LatLng pos = const LatLng(31.5204, 74.3587);
//   GoogleMapController? mapController;
//
//   Future<void> _pickImage(ImageSource source) async {
//     final picker = ImagePicker();
//     if (source == ImageSource.gallery) {
//       final List<XFile> pickedFiles = await picker.pickMultiImage();
//       if (pickedFiles.isNotEmpty) {
//         setState(() {
//           for (var file in pickedFiles) {
//             _images.add(File(file.path));
//             _labels.add(TextEditingController(text: "Room ${_images.length}"));
//           }
//         });
//       }
//     } else {
//       final XFile? pickedFile = await picker.pickImage(source: ImageSource.camera);
//       if (pickedFile != null) {
//         setState(() {
//           _images.add(File(pickedFile.path));
//           _labels.add(TextEditingController(text: "Room ${_images.length}"));
//         });
//       }
//     }
//   }
//
//   Future<void> _getCurrentLocation() async {
//     try {
//       Position position = await Geolocator.getCurrentPosition();
//       setState(() {
//         pos = LatLng(position.latitude, position.longitude);
//         mapController?.animateCamera(CameraUpdate.newLatLng(pos));
//         _updateAddress(pos);
//       });
//     } catch(e) {
//       ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Location Error: $e")));
//     }
//   }
//
//   Future<void> _updateAddress(LatLng p) async {
//     List<Placemark> marks = await placemarkFromCoordinates(p.latitude, p.longitude);
//     if(marks.isNotEmpty) setState(() => l.text = marks[0].locality ?? "");
//   }
//
//   Future<void> _publish() async {
//     if (_images.isEmpty || t.text.isEmpty) return;
//     setState(() => up = true);
//     List<Map<String, String>> uploadedList = [];
//
//     try {
//       for (int i = 0; i < _images.length; i++) {
//         var req = http.MultipartRequest('POST', Uri.parse('https://api.imgbb.com/1/upload?key=a807c4d32a229c8bcaf4318f9ade3aac'));
//         req.files.add(await http.MultipartFile.fromPath('image', _images[i].path));
//         var res = await req.send();
//         var responseString = await res.stream.bytesToString();
//         var decoded = jsonDecode(responseString);
//
//         if(decoded['data'] != null) {
//           var link = decoded['data']['url'];
//           uploadedList.add({"url": link, "label": _labels[i].text});
//         } else {
//           throw "ImgBB Upload Failed: ${decoded['error']['message']}";
//         }
//       }
//
//       await FirebaseDatabase.instance.ref("properties").push().set({
//         "title": t.text, "price": p.text, "location": l.text,
//         "image": uploadedList[0]['url'],
//         "imagesList": uploadedList,
//         "lat": pos.latitude, "lng": pos.longitude,
//         "userId": FirebaseAuth.instance.currentUser!.uid
//       });
//       Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNavigation()));
//     } catch (e) {
//       setState(() => up = false);
//       ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
//     }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: SingleChildScrollView(
//         padding: const EdgeInsets.all(20),
//         child: GlassBox(child: Column(children: [
//           const Text("Select 360° Photos", style: TextStyle(fontWeight: FontWeight.bold)),
//           const SizedBox(height: 10),
//           Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
//             ElevatedButton.icon(onPressed: () => _pickImage(ImageSource.camera), icon: const Icon(Icons.camera_alt), label: const Text("Camera")),
//             ElevatedButton.icon(onPressed: () => _pickImage(ImageSource.gallery), icon: const Icon(Icons.photo_library), label: const Text("Gallery")),
//           ]),
//           const SizedBox(height: 15),
//           if(_images.isNotEmpty) SizedBox(
//             height: 130,
//             child: ListView.builder(
//               scrollDirection: Axis.horizontal,
//               itemCount: _images.length,
//               itemBuilder: (ctx, i) => Padding(
//                 padding: const EdgeInsets.only(right: 10),
//                 child: Column(children: [
//                   ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.file(_images[i], width: 70, height: 70, fit: BoxFit.cover)),
//                   SizedBox(width: 70, child: TextField(controller: _labels[i], style: const TextStyle(fontSize: 10), decoration: const InputDecoration(hintText: "Label")))
//                 ]),
//               ),
//             ),
//           ),
//           TextField(controller: t, decoration: const InputDecoration(hintText: "Title")),
//           TextField(controller: p, decoration: const InputDecoration(hintText: "Price")),
//           TextField(controller: l, decoration: const InputDecoration(hintText: "Location")),
//           const SizedBox(height: 10),
//           ElevatedButton.icon(onPressed: _getCurrentLocation, icon: const Icon(Icons.my_location), label: const Text("Get GPS Location")),
//           const SizedBox(height: 15),
//           SizedBox(height: 150, child: ClipRRect(borderRadius: BorderRadius.circular(15), child: GoogleMap(initialCameraPosition: CameraPosition(target: pos, zoom: 12), onMapCreated: (c) => mapController = c, onTap: (n)=> setState(()=> pos = n), markers: {Marker(markerId: const MarkerId("1"), position: pos)}))),
//           const SizedBox(height: 15),
//           up ? const CircularProgressIndicator() : ElevatedButton(onPressed: _publish, child: const Text("PUBLISH"))
//         ])),
//       ),
//     );
//   }
// }
//
// // ================= 6. DETAIL SCREEN (FIXED) =================
// class DetailScreen extends StatefulWidget {
//   final dynamic p;
//   const DetailScreen(this.p, {super.key});
//   @override
//   State<DetailScreen> createState() => _DetailScreenState();
// }
//
// class _DetailScreenState extends State<DetailScreen> {
//   late String currentUrl;
//   late String currentLabel;
//
//   @override
//   void initState() {
//     super.initState();
//     currentUrl = widget.p['image'] ?? "";
//     currentLabel = "Main View";
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     List tourList = widget.p['imagesList'] ?? [];
//
//     return AppBackground(
//       child: Column(children: [
//         Expanded(
//           child: PanoramaViewer(
//             key: ValueKey(currentUrl), // Image change hone pe view reset hoga
//             zoom: 1.0,
//             minZoom: 1.0,
//             maxZoom: 1.8,
//             sensitivity: 1.5,
//             animSpeed: 0.1,
//             sensorControl: SensorControl.orientation, // Error Fixed: Bari O ko chota o kiya
//             child: Image.network(currentUrl),
//             hotspots: tourList.map((item) {
//               int index = tourList.indexOf(item);
//               if (item['url'] == currentUrl) return Hotspot(latitude: 0, longitude: 0, widget: const SizedBox());
//
//               return Hotspot(
//                 latitude: -15.0,
//                 longitude: index * 60.0,
//                 width: 70,
//                 height: 70,
//                 widget: GestureDetector(
//                   onTap: () {
//                     setState(() {
//                       currentUrl = item['url'];
//                       currentLabel = item['label'];
//                     });
//                   },
//                   child: Column(
//                     mainAxisSize: MainAxisSize.min,
//                     children: [
//                       const Icon(Icons.arrow_circle_right, color: Colors.amber, size: 40),
//                       Container(
//                         padding: const EdgeInsets.all(4),
//                         decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(5)),
//                         child: Text(item['label'] ?? "Go", style: const TextStyle(fontSize: 10, color: Colors.white)),
//                       ),
//                     ],
//                   ),
//                 ),
//               );
//             }).toList(),
//           ),
//         ),
//         Padding(
//           padding: const EdgeInsets.all(20),
//           child: GlassBox(child: Column(children: [
//             Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
//               Text(widget.p['title'] ?? "Property", style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
//               Text("Rs. ${widget.p['price']}", style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
//             ]),
//             const SizedBox(height: 5),
//             Text("Viewing: $currentLabel", style: const TextStyle(color: Colors.white70)),
//             const SizedBox(height: 15),
//             Row(children: [
//               Expanded(child: ElevatedButton.icon(icon: const Icon(Icons.chat), onPressed: () {
//                 String myId = FirebaseAuth.instance.currentUser!.uid;
//                 String ownerId = widget.p['userId'] ?? "";
//                 if(myId == ownerId) return;
//                 List<String> ids = [myId, ownerId]; ids.sort();
//                 Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(chatRoomId: ids.join("_"), receiverName: widget.p['title'])));
//               }, label: const Text("CHAT"))),
//               const SizedBox(width: 10),
//               Expanded(child: ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: Colors.green), icon: const Icon(Icons.directions), onPressed: () async => await launchUrl(Uri.parse("google.navigation:q=${widget.p['lat']},${widget.p['lng']}")), label: const Text("ROUTE"))),
//             ])
//           ])),
//         )
//       ]),
//     );
//   }
// }
//
// // ================= 7. CHAT SCREEN =================
// class ChatScreen extends StatefulWidget {
//   final String chatRoomId;
//   final String receiverName;
//   const ChatScreen({required this.chatRoomId, required this.receiverName, super.key});
//   @override
//   State<ChatScreen> createState() => _ChatScreenState();
// }
// class _ChatScreenState extends State<ChatScreen> {
//   final TextEditingController _msg = TextEditingController();
//   final String myUid = FirebaseAuth.instance.currentUser!.uid;
//   void _send() {
//     if (_msg.text.trim().isEmpty) return;
//     FirebaseDatabase.instance.ref("chats/${widget.chatRoomId}").push().set({"sender": myUid, "text": _msg.text.trim(), "time": ServerValue.timestamp});
//     _msg.clear();
//   }
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Column(children: [
//         AppBar(title: Text(widget.receiverName), backgroundColor: Colors.transparent, elevation: 0),
//         Expanded(child: StreamBuilder(
//           stream: FirebaseDatabase.instance.ref("chats/${widget.chatRoomId}").onValue,
//           builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
//             if (!snapshot.hasData || snapshot.data!.snapshot.value == null) return const Center(child: Text("Start Chatting..."));
//             Map data = snapshot.data!.snapshot.value as Map;
//             var list = data.entries.toList()..sort((a,b) => b.value['time'].compareTo(a.value['time']));
//             return ListView.builder(reverse: true, itemCount: list.length, itemBuilder: (context, i) {
//               bool isMe = list[i].value['sender'] == myUid;
//               return Align(alignment: isMe ? Alignment.centerRight : Alignment.centerLeft, child: Container(padding: const EdgeInsets.all(12), margin: const EdgeInsets.all(8), decoration: BoxDecoration(color: isMe ? const Color(0xFF6A5AE0) : Colors.white10, borderRadius: BorderRadius.circular(15)), child: Text(list[i].value['text'])));
//             });
//           },
//         )),
//         Padding(padding: const EdgeInsets.all(15), child: Row(children: [
//           Expanded(child: GlassBox(padding: 5, child: TextField(controller: _msg, decoration: const InputDecoration(hintText: "Message...", border: InputBorder.none)))),
//           const SizedBox(width: 10),
//           FloatingActionButton(onPressed: _send, backgroundColor: Colors.amber, child: const Icon(Icons.send, color: Colors.black))
//         ]))
//       ]),
//     );
//   }
// }
//
// // ================= 8. AI REDESIGN SCREEN =================
// class AIRedesignScreen extends StatefulWidget {
//   const AIRedesignScreen({super.key});
//   @override
//   State<AIRedesignScreen> createState() => _AIRedesignScreenState();
// }
// class _AIRedesignScreenState extends State<AIRedesignScreen> {
//   File? _selectedImage;
//   String _aiAdvice = "Upload photo and get AI advice!";
//   bool _loading = false;
//   final String _apiKey = "AIzaSyAiR5vxV_od2COOTMT26MWmVIBJ-jLlva4";
//
//   Future<void> _pickImage() async {
//     final pickedFile = await ImagePicker().pickImage(source: ImageSource.gallery);
//     if (pickedFile != null) setState(() => _selectedImage = File(pickedFile.path));
//   }
//
//   void _analyzeDesign() async {
//     if (_selectedImage == null) return;
//     setState(() { _loading = true; _aiAdvice = "AI is thinking..."; });
//     try {
//       final model = GenerativeModel(model: 'gemini-1.5-flash-latest', apiKey: _apiKey);
//       final imageBytes = await _selectedImage!.readAsBytes();
//       final content = [Content.multi([TextPart("Suggest interior design for this room."), DataPart('image/jpeg', imageBytes)])];
//       final response = await model.generateContent(content);
//       setState(() { _aiAdvice = response.text ?? "No suggestions."; _loading = false; });
//     } catch (e) { setState(() { _aiAdvice = "Error: $e"; _loading = false; }); }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: SingleChildScrollView(
//         padding: const EdgeInsets.all(20),
//         child: Column(children: [
//           const Icon(Icons.auto_awesome, size: 60, color: Colors.amber),
//           const SizedBox(height: 10),
//           const Text("AI INTERIOR DESIGNER", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
//           const SizedBox(height: 30),
//           GestureDetector(
//             onTap: _pickImage,
//             child: Container(height: 250, width: double.infinity, decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(20)), child: _selectedImage == null ? const Icon(Icons.add_a_photo, size: 50) : ClipRRect(borderRadius: BorderRadius.circular(20), child: Image.file(_selectedImage!, fit: BoxFit.cover))),
//           ),
//           const SizedBox(height: 20),
//           _loading ? const CircularProgressIndicator() : ElevatedButton(onPressed: _analyzeDesign, child: const Text("ANALYZE")),
//           const SizedBox(height: 20),
//           GlassBox(child: Text(_aiAdvice)),
//         ]),
//       ),
//     );
//   }
// }
//
// // ================= 9. MY ADS & PROFILE =================
// class MyPropertiesScreen extends StatelessWidget {
//   const MyPropertiesScreen({super.key});
//   @override
//   Widget build(BuildContext context) {
//     String uid = FirebaseAuth.instance.currentUser!.uid;
//     return AppBackground(
//       child: StreamBuilder(
//         stream: FirebaseDatabase.instance.ref("properties").orderByChild("userId").equalTo(uid).onValue,
//         builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
//           if (!snapshot.hasData || snapshot.data!.snapshot.value == null) return const Center(child: Text("No ads yet"));
//           Map data = snapshot.data!.snapshot.value as Map;
//           return ListView(padding: const EdgeInsets.all(20), children: data.entries.map((e) => Card(child: ListTile(leading: Image.network(e.value['image'] ?? "", width: 50), title: Text(e.value['title'] ?? "No Title"), trailing: IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => FirebaseDatabase.instance.ref("properties/${e.key}").remove())))).toList());
//         },
//       ),
//     );
//   }
// }
// class UserProfileScreen extends StatelessWidget {
//   const UserProfileScreen({super.key});
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Center(child: ElevatedButton(onPressed: () { FirebaseAuth.instance.signOut(); Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthScreen())); }, child: const Text("Logout"))),
//     );
//   }
// }


// import 'dart:convert';
// import 'dart:io';
// import 'dart:ui';
// import 'package:flutter/material.dart';
// import 'package:image_picker/image_picker.dart';
// import 'package:http/http.dart' as http;
// import 'package:firebase_core/firebase_core.dart';
// import 'package:firebase_database/firebase_database.dart';
// import 'package:firebase_auth/firebase_auth.dart';
// import 'package:panorama_viewer/panorama_viewer.dart';
// import 'package:url_launcher/url_launcher.dart';
// import 'package:speech_to_text/speech_to_text.dart' as stt;
// import 'package:google_generative_ai/google_generative_ai.dart';
// import 'package:geolocator/geolocator.dart';
// import 'package:geocoding/geocoding.dart';
// import 'package:google_maps_flutter/google_maps_flutter.dart';
//
// void main() async {
//   WidgetsFlutterBinding.ensureInitialized();
//   await Firebase.initializeApp();
//   runApp(const MyApp());
// }
//
// class MyApp extends StatelessWidget {
//   const MyApp({super.key});
//   @override
//   Widget build(BuildContext context) {
//     return MaterialApp(
//       debugShowCheckedModeBanner: false,
//       theme: ThemeData(brightness: Brightness.dark, fontFamily: 'sans-serif'),
//       home: const SplashScreen(),
//     );
//   }
// }
//
// // ================= UI HELPERS =================
// class AppBackground extends StatelessWidget {
//   final Widget child;
//   const AppBackground({required this.child, super.key});
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       body: Stack(
//         children: [
//           Container(
//             decoration: const BoxDecoration(
//               image: DecorationImage(
//                 image: NetworkImage("https://images.unsplash.com/photo-1582268611958-ebfd161ef9cf?q=80&w=2070"),
//                 fit: BoxFit.cover,
//               ),
//             ),
//           ),
//           Container(
//             decoration: BoxDecoration(
//               gradient: LinearGradient(
//                 begin: Alignment.topCenter,
//                 end: Alignment.bottomCenter,
//                 colors: [Colors.black.withOpacity(0.4), const Color(0xFF0D1B2E).withOpacity(0.96)],
//               ),
//             ),
//           ),
//           SafeArea(child: child),
//         ],
//       ),
//     );
//   }
// }
//
// class GlassBox extends StatelessWidget {
//   final Widget child;
//   final double padding;
//   const GlassBox({required this.child, this.padding = 20, super.key});
//   @override
//   Widget build(BuildContext context) {
//     return ClipRRect(
//       borderRadius: BorderRadius.circular(25),
//       child: BackdropFilter(
//         filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
//         child: Container(
//           padding: EdgeInsets.all(padding),
//           decoration: BoxDecoration(
//             color: Colors.white.withOpacity(0.08),
//             borderRadius: BorderRadius.circular(25),
//             border: Border.all(color: Colors.white.withOpacity(0.15)),
//           ),
//           child: child,
//         ),
//       ),
//     );
//   }
// }
//
// // ================= 1. SPLASH SCREEN =================
// class SplashScreen extends StatefulWidget {
//   const SplashScreen({super.key});
//   @override
//   State<SplashScreen> createState() => _SplashScreenState();
// }
// class _SplashScreenState extends State<SplashScreen> {
//   @override
//   void initState() {
//     super.initState();
//     Future.delayed(const Duration(seconds: 3), () {
//       if (FirebaseAuth.instance.currentUser != null) {
//         Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNavigation()));
//       } else {
//         Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthScreen()));
//       }
//     });
//   }
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Center(
//         child: Column(
//           mainAxisAlignment: MainAxisAlignment.center,
//           children: const [
//             Icon(Icons.home_work_rounded, size: 100, color: Color(0xFFFFD700)),
//             SizedBox(height: 20),
//             Text("Virtual Tour App", style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
//             Text("Explore Properties in 360°", style: TextStyle(color: Colors.white54)),
//           ],
//         ),
//       ),
//     );
//   }
// }
//
// // ================= 2. AUTH SCREEN =================
// class AuthScreen extends StatefulWidget {
//   const AuthScreen({super.key});
//   @override
//   State<AuthScreen> createState() => _AuthScreenState();
// }
// class _AuthScreenState extends State<AuthScreen> {
//   final _email = TextEditingController(), _pass = TextEditingController(), _name = TextEditingController();
//   bool isLogin = true, loading = false;
//
//   Future<void> _handleAuth() async {
//     setState(() => loading = true);
//     try {
//       if (isLogin) {
//         await FirebaseAuth.instance.signInWithEmailAndPassword(email: _email.text.trim(), password: _pass.text.trim());
//       } else {
//         UserCredential u = await FirebaseAuth.instance.createUserWithEmailAndPassword(email: _email.text.trim(), password: _pass.text.trim());
//         await FirebaseDatabase.instance.ref("users/${u.user!.uid}").set({"name": _name.text.trim(), "email": _email.text.trim()});
//       }
//       Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNavigation()));
//     } catch (e) {
//       ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
//     }
//     setState(() => loading = false);
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Center(
//         child: SingleChildScrollView(
//           padding: const EdgeInsets.all(30),
//           child: GlassBox(
//             child: Column(
//               children: [
//                 Text(isLogin ? "Login" : "Register", style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
//                 const SizedBox(height: 30),
//                 if (!isLogin) ...[_field(_name, "Full Name", Icons.person), const SizedBox(height: 15)],
//                 _field(_email, "Email", Icons.email),
//                 const SizedBox(height: 15),
//                 _field(_pass, "Password", Icons.lock, isPass: true),
//                 const SizedBox(height: 30),
//                 loading ? const CircularProgressIndicator() : Container(
//                   width: double.infinity, height: 55,
//                   decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF6A5AE0), Color(0xFF9086E9)]), borderRadius: BorderRadius.circular(15)),
//                   child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.transparent, shadowColor: Colors.transparent), onPressed: _handleAuth, child: Text(isLogin ? "LOGIN" : "SIGN UP")),
//                 ),
//                 TextButton(onPressed: () => setState(() => isLogin = !isLogin), child: Text(isLogin ? "Create account" : "Back to Login", style: const TextStyle(color: Colors.white70))),
//               ],
//             ),
//           ),
//         ),
//       ),
//     );
//   }
//   Widget _field(TextEditingController c, String h, IconData i, {bool isPass = false}) => TextField(controller: c, obscureText: isPass, decoration: InputDecoration(hintText: h, prefixIcon: Icon(i, color: Colors.white70), filled: true, fillColor: Colors.white10, border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none)));
// }
//
// // ================= 3. NAVIGATION =================
// class MainNavigation extends StatefulWidget {
//   const MainNavigation({super.key});
//   @override
//   State<MainNavigation> createState() => _MainNavigationState();
// }
//
// class _MainNavigationState extends State<MainNavigation> {
//   int _idx = 0;
//   String currentCity = "All";
//   String searchQuery = "";
//   final List<String> cityList = ["All", "Sargodha", "Lahore", "Islamabad", "Karachi", "Faisalabad"];
//
//   late stt.SpeechToText _speech;
//   bool _isListening = false;
//   final TextEditingController _searchController = TextEditingController();
//
//   @override
//   void initState() {
//     super.initState();
//     _speech = stt.SpeechToText();
//   }
//
//   void _listen() async {
//     if (!_isListening) {
//       bool available = await _speech.initialize();
//       if (available) {
//         setState(() => _isListening = true);
//         _speech.listen(onResult: (val) {
//           setState(() {
//             _searchController.text = val.recognizedWords;
//             searchQuery = val.recognizedWords;
//             if (val.finalResult) _isListening = false;
//           });
//         });
//       }
//     } else {
//       setState(() => _isListening = false);
//       _speech.stop();
//     }
//   }
//
//   void _showCityDialog() {
//     showDialog(
//       context: context,
//       builder: (context) => SimpleDialog(
//         title: const Text("Select City"),
//         backgroundColor: const Color(0xFF0D1B2E),
//         children: cityList.map((c) => SimpleDialogOption(
//           onPressed: () {
//             setState(() => currentCity = c);
//             Navigator.pop(context);
//           },
//           child: Text(c, style: TextStyle(color: currentCity == c ? Colors.amber : Colors.white)),
//         )).toList(),
//       ),
//     );
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     final _p = [
//       PropertyList(filterCity: currentCity, query: searchQuery),
//       const AIRedesignScreen(),
//       const PropertyAddScreen(),
//       const MyPropertiesScreen(),
//       const UserProfileScreen()
//     ];
//
//     return Scaffold(
//       extendBody: true,
//       appBar: _idx == 0 ? AppBar(
//         toolbarHeight: 80,
//         backgroundColor: Colors.transparent,
//         elevation: 0,
//         title: GlassBox(
//           padding: 5,
//           child: TextField(
//             controller: _searchController,
//             onChanged: (v) => setState(() => searchQuery = v),
//             decoration: InputDecoration(
//               hintText: _isListening ? "Listening..." : "Search properties...",
//               prefixIcon: const Icon(Icons.search, color: Colors.amber),
//               suffixIcon: IconButton(
//                 icon: Icon(_isListening ? Icons.mic : Icons.mic_none, color: _isListening ? Colors.red : Colors.white70),
//                 onPressed: _listen,
//               ),
//               border: InputBorder.none,
//             ),
//           ),
//         ),
//         actions: [IconButton(icon: const Icon(Icons.location_on, color: Colors.amber), onPressed: _showCityDialog)],
//       ) : null,
//       bottomNavigationBar: ClipRect(
//         child: BackdropFilter(
//           filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
//           child: BottomNavigationBar(
//             currentIndex: _idx, onTap: (i) => setState(() => _idx = i),
//             type: BottomNavigationBarType.fixed, selectedItemColor: const Color(0xFFFFD700),
//             unselectedItemColor: Colors.white54,
//             backgroundColor: const Color(0xFF0D1B2E).withOpacity(0.8),
//             items: const [
//               BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
//               BottomNavigationBarItem(icon: Icon(Icons.auto_awesome), label: "AI Design"),
//               BottomNavigationBarItem(icon: Icon(Icons.add_box), label: "Post"),
//               BottomNavigationBarItem(icon: Icon(Icons.list_alt), label: "Ads"),
//               BottomNavigationBarItem(icon: Icon(Icons.person), label: "Profile"),
//             ],
//           ),
//         ),
//       ),
//       body: _p[_idx],
//     );
//   }
// }
//
// // ================= 4. PROPERTY LIST =================
// class PropertyList extends StatelessWidget {
//   final String filterCity;
//   final String query;
//   const PropertyList({required this.filterCity, required this.query, super.key});
//
//   @override
//   Widget build(BuildContext context) {
//     Query dbQuery = FirebaseDatabase.instance.ref("properties");
//     if (filterCity != "All") dbQuery = dbQuery.orderByChild("location").equalTo(filterCity);
//
//     return AppBackground(
//       child: StreamBuilder(
//         stream: dbQuery.onValue,
//         builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
//           if (!snapshot.hasData || snapshot.data!.snapshot.value == null) return Center(child: Text("No properties in $filterCity"));
//           Map data = snapshot.data!.snapshot.value as Map;
//           List items = data.entries.where((e) => e.value['title'].toString().toLowerCase().contains(query.toLowerCase())).toList();
//
//           if (items.isEmpty) return const Center(child: Text("No matches found"));
//
//           return ListView.builder(
//             padding: const EdgeInsets.all(20),
//             itemCount: items.length,
//             itemBuilder: (context, i) {
//               var p = items[i].value;
//               return GestureDetector(
//                 onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DetailScreen(p))),
//                 child: Container(
//                   margin: const EdgeInsets.only(bottom: 20),
//                   child: GlassBox(padding: 0, child: Column(children: [
//                     ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(25)), child: Image.network(p['image'] ?? "https://via.placeholder.com/150", height: 180, width: double.infinity, fit: BoxFit.cover)),
//                     Padding(padding: const EdgeInsets.all(15), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
//                       Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
//                         Text(p['title'] ?? "No Title", style: const TextStyle(fontWeight: FontWeight.bold)),
//                         Text(p['location'] ?? "No Location", style: const TextStyle(fontSize: 12, color: Colors.white54)),
//                       ]),
//                       Text("Rs. ${p['price'] ?? "0"}", style: const TextStyle(color: Colors.amber)),
//                     ])),
//                   ])),
//                 ),
//               );
//             },
//           );
//         },
//       ),
//     );
//   }
// }
//
// // ================= 5. ADD PROPERTY =================
// class PropertyAddScreen extends StatefulWidget {
//   const PropertyAddScreen({super.key});
//   @override
//   State<PropertyAddScreen> createState() => _PropertyAddScreenState();
// }
//
// class _PropertyAddScreenState extends State<PropertyAddScreen> {
//   final t = TextEditingController(), p = TextEditingController(), l = TextEditingController();
//   List<File> _images = [];
//   List<TextEditingController> _labels = [];
//   bool up = false;
//   LatLng pos = const LatLng(31.5204, 74.3587);
//   GoogleMapController? mapController;
//
//   Future<void> _pickImage(ImageSource source) async {
//     final picker = ImagePicker();
//     if (source == ImageSource.gallery) {
//       final List<XFile> pickedFiles = await picker.pickMultiImage();
//       if (pickedFiles.isNotEmpty) {
//         setState(() {
//           for (var file in pickedFiles) {
//             _images.add(File(file.path));
//             _labels.add(TextEditingController(text: "Room ${_images.length}"));
//           }
//         });
//       }
//     } else {
//       final XFile? pickedFile = await picker.pickImage(source: ImageSource.camera);
//       if (pickedFile != null) {
//         setState(() {
//           _images.add(File(pickedFile.path));
//           _labels.add(TextEditingController(text: "Room ${_images.length}"));
//         });
//       }
//     }
//   }
//
//   Future<void> _getCurrentLocation() async {
//     try {
//       Position position = await Geolocator.getCurrentPosition();
//       setState(() {
//         pos = LatLng(position.latitude, position.longitude);
//         mapController?.animateCamera(CameraUpdate.newLatLng(pos));
//         _updateAddress(pos);
//       });
//     } catch(e) {
//       ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Location Error: $e")));
//     }
//   }
//
//   Future<void> _updateAddress(LatLng p) async {
//     List<Placemark> marks = await placemarkFromCoordinates(p.latitude, p.longitude);
//     if(marks.isNotEmpty) setState(() => l.text = marks[0].locality ?? "");
//   }
//
//   Future<void> _publish() async {
//     if (_images.isEmpty || t.text.isEmpty) return;
//     setState(() => up = true);
//     List<Map<String, String>> uploadedList = [];
//
//     try {
//       for (int i = 0; i < _images.length; i++) {
//         var req = http.MultipartRequest('POST', Uri.parse('https://api.imgbb.com/1/upload?key=a807c4d32a229c8bcaf4318f9ade3aac'));
//         req.files.add(await http.MultipartFile.fromPath('image', _images[i].path));
//         var res = await req.send();
//         var responseString = await res.stream.bytesToString();
//         var decoded = jsonDecode(responseString);
//
//         if(decoded['data'] != null) {
//           var link = decoded['data']['url'];
//           uploadedList.add({"url": link, "label": _labels[i].text});
//         } else {
//           throw "ImgBB Upload Failed: ${decoded['error']['message']}";
//         }
//       }
//
//       await FirebaseDatabase.instance.ref("properties").push().set({
//         "title": t.text, "price": p.text, "location": l.text,
//         "image": uploadedList[0]['url'],
//         "imagesList": uploadedList,
//         "lat": pos.latitude, "lng": pos.longitude,
//         "userId": FirebaseAuth.instance.currentUser!.uid
//       });
//       Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNavigation()));
//     } catch (e) {
//       setState(() => up = false);
//       ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
//     }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: SingleChildScrollView(
//         padding: const EdgeInsets.all(20),
//         child: GlassBox(child: Column(children: [
//           const Text("Select 360° Photos", style: TextStyle(fontWeight: FontWeight.bold)),
//           const SizedBox(height: 10),
//           Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
//             ElevatedButton.icon(onPressed: () => _pickImage(ImageSource.camera), icon: const Icon(Icons.camera_alt), label: const Text("Camera")),
//             ElevatedButton.icon(onPressed: () => _pickImage(ImageSource.gallery), icon: const Icon(Icons.photo_library), label: const Text("Gallery")),
//           ]),
//           const SizedBox(height: 15),
//           if(_images.isNotEmpty) SizedBox(
//             height: 130,
//             child: ListView.builder(
//               scrollDirection: Axis.horizontal,
//               itemCount: _images.length,
//               itemBuilder: (ctx, i) => Padding(
//                 padding: const EdgeInsets.only(right: 10),
//                 child: Column(children: [
//                   ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.file(_images[i], width: 70, height: 70, fit: BoxFit.cover)),
//                   SizedBox(width: 70, child: TextField(controller: _labels[i], style: const TextStyle(fontSize: 10), decoration: const InputDecoration(hintText: "Label")))
//                 ]),
//               ),
//             ),
//           ),
//           TextField(controller: t, decoration: const InputDecoration(hintText: "Title")),
//           TextField(controller: p, decoration: const InputDecoration(hintText: "Price")),
//           TextField(controller: l, decoration: const InputDecoration(hintText: "Location")),
//           const SizedBox(height: 10),
//           ElevatedButton.icon(onPressed: _getCurrentLocation, icon: const Icon(Icons.my_location), label: const Text("Get GPS Location")),
//           const SizedBox(height: 15),
//           SizedBox(height: 150, child: ClipRRect(borderRadius: BorderRadius.circular(15), child: GoogleMap(initialCameraPosition: CameraPosition(target: pos, zoom: 12), onMapCreated: (c) => mapController = c, onTap: (n)=> setState(()=> pos = n), markers: {Marker(markerId: const MarkerId("1"), position: pos)}))),
//           const SizedBox(height: 15),
//           up ? const CircularProgressIndicator() : ElevatedButton(onPressed: _publish, child: const Text("PUBLISH"))
//         ])),
//       ),
//     );
//   }
// }
//
// // ================= 6. DETAIL SCREEN (FIXED) =================
// class DetailScreen extends StatefulWidget {
//   final dynamic p;
//   const DetailScreen(this.p, {super.key});
//   @override
//   State<DetailScreen> createState() => _DetailScreenState();
// }
//
// class _DetailScreenState extends State<DetailScreen> {
//   late String currentUrl;
//   late String currentLabel;
//
//   @override
//   void initState() {
//     super.initState();
//     currentUrl = widget.p['image'] ?? "";
//     currentLabel = "Main View";
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     List tourList = widget.p['imagesList'] ?? [];
//
//     return AppBackground(
//       child: Column(children: [
//         Expanded(
//           child: PanoramaViewer(
//             key: ValueKey(currentUrl), // Image change hone pe view reset hoga
//             zoom: 1.0,
//             minZoom: 0.5,
//             maxZoom: 5.0,
//             sensitivity: 2.0,
//             animSpeed: 0.1,
//             sensorControl: SensorControl.orientation, // Error Fixed: Bari O ko chota o kiya
//             child: Image.network(currentUrl),
//             hotspots: tourList.map((item) {
//               int index = tourList.indexOf(item);
//               if (item['url'] == currentUrl) return Hotspot(latitude: 0, longitude: 0, widget: const SizedBox());
//
//               return Hotspot(
//                 latitude: -15.0,
//                 longitude: index * 60.0,
//                 width: 70,
//                 height: 70,
//                 widget: GestureDetector(
//                   onTap: () {
//                     setState(() {
//                       currentUrl = item['url'];
//                       currentLabel = item['label'];
//                     });
//                   },
//                   child: Column(
//                     mainAxisSize: MainAxisSize.min,
//                     children: [
//                       const Icon(Icons.arrow_circle_right, color: Colors.amber, size: 40),
//                       Container(
//                         padding: const EdgeInsets.all(4),
//                         decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(5)),
//                         child: Text(item['label'] ?? "Go", style: const TextStyle(fontSize: 10, color: Colors.white)),
//                       ),
//                     ],
//                   ),
//                 ),
//               );
//             }).toList(),
//           ),
//         ),
//         Padding(
//           padding: const EdgeInsets.all(20),
//           child: GlassBox(child: Column(children: [
//             Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
//               Text(widget.p['title'] ?? "Property", style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
//               Text("Rs. ${widget.p['price']}", style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
//             ]),
//             const SizedBox(height: 5),
//             Text("Viewing: $currentLabel", style: const TextStyle(color: Colors.white70)),
//             const SizedBox(height: 15),
//             Row(children: [
//               Expanded(child: ElevatedButton.icon(icon: const Icon(Icons.chat), onPressed: () {
//                 String myId = FirebaseAuth.instance.currentUser!.uid;
//                 String ownerId = widget.p['userId'] ?? "";
//                 if(myId == ownerId) return;
//                 List<String> ids = [myId, ownerId]; ids.sort();
//                 Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(chatRoomId: ids.join("_"), receiverName: widget.p['title'])));
//               }, label: const Text("CHAT"))),
//               const SizedBox(width: 10),
//               Expanded(child: ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: Colors.green), icon: const Icon(Icons.directions), onPressed: () async => await launchUrl(Uri.parse("google.navigation:q=${widget.p['lat']},${widget.p['lng']}")), label: const Text("ROUTE"))),
//             ])
//           ])),
//         )
//       ]),
//     );
//   }
// }
//
// // ================= 7. CHAT SCREEN =================
// class ChatScreen extends StatefulWidget {
//   final String chatRoomId;
//   final String receiverName;
//   const ChatScreen({required this.chatRoomId, required this.receiverName, super.key});
//   @override
//   State<ChatScreen> createState() => _ChatScreenState();
// }
// class _ChatScreenState extends State<ChatScreen> {
//   final TextEditingController _msg = TextEditingController();
//   final String myUid = FirebaseAuth.instance.currentUser!.uid;
//   void _send() {
//     if (_msg.text.trim().isEmpty) return;
//     FirebaseDatabase.instance.ref("chats/${widget.chatRoomId}").push().set({"sender": myUid, "text": _msg.text.trim(), "time": ServerValue.timestamp});
//     _msg.clear();
//   }
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Column(children: [
//         AppBar(title: Text(widget.receiverName), backgroundColor: Colors.transparent, elevation: 0),
//         Expanded(child: StreamBuilder(
//           stream: FirebaseDatabase.instance.ref("chats/${widget.chatRoomId}").onValue,
//           builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
//             if (!snapshot.hasData || snapshot.data!.snapshot.value == null) return const Center(child: Text("Start Chatting..."));
//             Map data = snapshot.data!.snapshot.value as Map;
//             var list = data.entries.toList()..sort((a,b) => b.value['time'].compareTo(a.value['time']));
//             return ListView.builder(reverse: true, itemCount: list.length, itemBuilder: (context, i) {
//               bool isMe = list[i].value['sender'] == myUid;
//               return Align(alignment: isMe ? Alignment.centerRight : Alignment.centerLeft, child: Container(padding: const EdgeInsets.all(12), margin: const EdgeInsets.all(8), decoration: BoxDecoration(color: isMe ? const Color(0xFF6A5AE0) : Colors.white10, borderRadius: BorderRadius.circular(15)), child: Text(list[i].value['text'])));
//             });
//           },
//         )),
//         Padding(padding: const EdgeInsets.all(15), child: Row(children: [
//           Expanded(child: GlassBox(padding: 5, child: TextField(controller: _msg, decoration: const InputDecoration(hintText: "Message...", border: InputBorder.none)))),
//           const SizedBox(width: 10),
//           FloatingActionButton(onPressed: _send, backgroundColor: Colors.amber, child: const Icon(Icons.send, color: Colors.black))
//         ]))
//       ]),
//     );
//   }
// }
//
// // ================= 8. AI REDESIGN SCREEN =================
// class AIRedesignScreen extends StatefulWidget {
//   const AIRedesignScreen({super.key});
//   @override
//   State<AIRedesignScreen> createState() => _AIRedesignScreenState();
// }
// class _AIRedesignScreenState extends State<AIRedesignScreen> {
//   File? _selectedImage;
//   String _aiAdvice = "Upload photo and get AI advice!";
//   bool _loading = false;
//   final String _apiKey = "AIzaSyAiR5vxV_od2COOTMT26MWmVIBJ-jLlva4";
//
//   Future<void> _pickImage() async {
//     final pickedFile = await ImagePicker().pickImage(source: ImageSource.gallery);
//     if (pickedFile != null) setState(() => _selectedImage = File(pickedFile.path));
//   }
//
//   void _analyzeDesign() async {
//     if (_selectedImage == null) return;
//     setState(() { _loading = true; _aiAdvice = "AI is thinking..."; });
//     try {
//       final model = GenerativeModel(model: 'gemini-1.5-flash-latest', apiKey: _apiKey);
//       final imageBytes = await _selectedImage!.readAsBytes();
//       final content = [Content.multi([TextPart("Suggest interior design for this room."), DataPart('image/jpeg', imageBytes)])];
//       final response = await model.generateContent(content);
//       setState(() { _aiAdvice = response.text ?? "No suggestions."; _loading = false; });
//     } catch (e) { setState(() { _aiAdvice = "Error: $e"; _loading = false; }); }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: SingleChildScrollView(
//         padding: const EdgeInsets.all(20),
//         child: Column(children: [
//           const Icon(Icons.auto_awesome, size: 60, color: Colors.amber),
//           const SizedBox(height: 10),
//           const Text("AI INTERIOR DESIGNER", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
//           const SizedBox(height: 30),
//           GestureDetector(
//             onTap: _pickImage,
//             child: Container(height: 250, width: double.infinity, decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(20)), child: _selectedImage == null ? const Icon(Icons.add_a_photo, size: 50) : ClipRRect(borderRadius: BorderRadius.circular(20), child: Image.file(_selectedImage!, fit: BoxFit.cover))),
//           ),
//           const SizedBox(height: 20),
//           _loading ? const CircularProgressIndicator() : ElevatedButton(onPressed: _analyzeDesign, child: const Text("ANALYZE")),
//           const SizedBox(height: 20),
//           GlassBox(child: Text(_aiAdvice)),
//         ]),
//       ),
//     );
//   }
// }
//
// // ================= 9. MY ADS & PROFILE =================
// class MyPropertiesScreen extends StatelessWidget {
//   const MyPropertiesScreen({super.key});
//   @override
//   Widget build(BuildContext context) {
//     String uid = FirebaseAuth.instance.currentUser!.uid;
//     return AppBackground(
//       child: StreamBuilder(
//         stream: FirebaseDatabase.instance.ref("properties").orderByChild("userId").equalTo(uid).onValue,
//         builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
//           if (!snapshot.hasData || snapshot.data!.snapshot.value == null) return const Center(child: Text("No ads yet"));
//           Map data = snapshot.data!.snapshot.value as Map;
//           return ListView(padding: const EdgeInsets.all(20), children: data.entries.map((e) => Card(child: ListTile(leading: Image.network(e.value['image'] ?? "", width: 50), title: Text(e.value['title'] ?? "No Title"), trailing: IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => FirebaseDatabase.instance.ref("properties/${e.key}").remove())))).toList());
//         },
//       ),
//     );
//   }
// }
// class UserProfileScreen extends StatelessWidget {
//   const UserProfileScreen({super.key});
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Center(child: ElevatedButton(onPressed: () { FirebaseAuth.instance.signOut(); Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthScreen())); }, child: const Text("Logout"))),
//     );
//   }
// }



// import 'dart:convert';
// import 'dart:io';
// import 'dart:ui';
// import 'package:flutter/material.dart';
// import 'package:image_picker/image_picker.dart';
// import 'package:http/http.dart' as http;
// import 'package:firebase_core/firebase_core.dart';
// import 'package:firebase_database/firebase_database.dart';
// import 'package:firebase_auth/firebase_auth.dart';
// import 'package:panorama_viewer/panorama_viewer.dart';
// import 'package:url_launcher/url_launcher.dart';
// import 'package:google_maps_flutter/google_maps_flutter.dart';
// import 'package:geolocator/geolocator.dart';
// import 'package:geocoding/geocoding.dart';
// import 'package:speech_to_text/speech_to_text.dart' as stt;
// import 'package:google_generative_ai/google_generative_ai.dart';
//
// void main() async {
//   WidgetsFlutterBinding.ensureInitialized();
//   await Firebase.initializeApp();
//   runApp(const MyApp());
// }
//
// class MyApp extends StatelessWidget {
//   const MyApp({super.key});
//   @override
//   Widget build(BuildContext context) {
//     return MaterialApp(
//       debugShowCheckedModeBanner: false,
//       theme: ThemeData(brightness: Brightness.dark, fontFamily: 'sans-serif'),
//       home: const SplashScreen(),
//     );
//   }
// }
//
// // ================= UI HELPERS =================
// class AppBackground extends StatelessWidget {
//   final Widget child;
//   const AppBackground({required this.child, super.key});
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       body: Stack(
//         children: [
//           Container(decoration: const BoxDecoration(image: DecorationImage(image: NetworkImage("https://images.unsplash.com/photo-1582268611958-ebfd161ef9cf?q=80&w=2070"), fit: BoxFit.cover))),
//           Container(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black.withOpacity(0.4), const Color(0xFF0D1B2E).withOpacity(0.96)]))),
//           SafeArea(child: child),
//         ],
//       ),
//     );
//   }
// }
//
// class GlassBox extends StatelessWidget {
//   final Widget child;
//   final double padding;
//   const GlassBox({required this.child, this.padding = 20, super.key});
//   @override
//   Widget build(BuildContext context) {
//     return ClipRRect(
//       borderRadius: BorderRadius.circular(25),
//       child: BackdropFilter(
//         filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
//         child: Container(
//           padding: EdgeInsets.all(padding),
//           decoration: BoxDecoration(color: Colors.white.withOpacity(0.08), borderRadius: BorderRadius.circular(25), border: Border.all(color: Colors.white.withOpacity(0.15))),
//           child: child,
//         ),
//       ),
//     );
//   }
// }
//
// // ================= 1. SPLASH SCREEN =================
// class SplashScreen extends StatefulWidget {
//   const SplashScreen({super.key});
//   @override
//   State<SplashScreen> createState() => _SplashScreenState();
// }
// class _SplashScreenState extends State<SplashScreen> {
//   @override
//   void initState() {
//     super.initState();
//     Future.delayed(const Duration(seconds: 3), () {
//       if (FirebaseAuth.instance.currentUser != null) {
//         Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNavigation()));
//       } else {
//         Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthScreen()));
//       }
//     });
//   }
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Center(
//         child: Column(
//           mainAxisAlignment: MainAxisAlignment.center,
//           children: const [
//             Icon(Icons.home_work_rounded, size: 100, color: Color(0xFFFFD700)),
//             SizedBox(height: 20),
//             Text("Virtual Tour App", style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
//             Text("Explore Properties in 360°", style: TextStyle(color: Colors.white54)),
//           ],
//         ),
//       ),
//     );
//   }
// }
//
// // ================= 2. AUTH SCREEN =================
// class AuthScreen extends StatefulWidget {
//   const AuthScreen({super.key});
//   @override
//   State<AuthScreen> createState() => _AuthScreenState();
// }
// class _AuthScreenState extends State<AuthScreen> {
//   final _email = TextEditingController(), _pass = TextEditingController(), _name = TextEditingController();
//   bool isLogin = true, loading = false;
//
//   Future<void> _handleAuth() async {
//     setState(() => loading = true);
//     try {
//       if (isLogin) {
//         await FirebaseAuth.instance.signInWithEmailAndPassword(email: _email.text.trim(), password: _pass.text.trim());
//       } else {
//         UserCredential u = await FirebaseAuth.instance.createUserWithEmailAndPassword(email: _email.text.trim(), password: _pass.text.trim());
//         await FirebaseDatabase.instance.ref("users/${u.user!.uid}").set({"name": _name.text.trim(), "email": _email.text.trim()});
//       }
//       Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNavigation()));
//     } catch (e) {
//       ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
//     }
//     setState(() => loading = false);
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Center(
//         child: SingleChildScrollView(
//           padding: const EdgeInsets.all(30),
//           child: GlassBox(
//             child: Column(
//               children: [
//                 Text(isLogin ? "Login" : "Register", style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
//                 const SizedBox(height: 30),
//                 if (!isLogin) ...[_field(_name, "Full Name", Icons.person), const SizedBox(height: 15)],
//                 _field(_email, "Email", Icons.email),
//                 const SizedBox(height: 15),
//                 _field(_pass, "Password", Icons.lock, isPass: true),
//                 const SizedBox(height: 30),
//                 loading ? const CircularProgressIndicator() : Container(
//                   width: double.infinity, height: 55,
//                   decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF6A5AE0), Color(0xFF9086E9)]), borderRadius: BorderRadius.circular(15)),
//                   child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.transparent, shadowColor: Colors.transparent), onPressed: _handleAuth, child: Text(isLogin ? "LOGIN" : "SIGN UP")),
//                 ),
//                 TextButton(onPressed: () => setState(() => isLogin = !isLogin), child: Text(isLogin ? "Create account" : "Back to Login", style: const TextStyle(color: Colors.white70))),
//               ],
//             ),
//           ),
//         ),
//       ),
//     );
//   }
//   Widget _field(TextEditingController c, String h, IconData i, {bool isPass = false}) => TextField(controller: c, obscureText: isPass, decoration: InputDecoration(hintText: h, prefixIcon: Icon(i, color: Colors.white70), filled: true, fillColor: Colors.white10, border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none)));
// }
//
// // ================= 3. NAVIGATION (VOICE & AI) =================
// class MainNavigation extends StatefulWidget {
//   const MainNavigation({super.key});
//   @override
//   State<MainNavigation> createState() => _MainNavigationState();
// }
//
// class _MainNavigationState extends State<MainNavigation> {
//   int _idx = 0;
//   String currentCity = "All";
//   String searchQuery = "";
//   final List<String> cityList = ["All", "Sargodha", "Lahore", "Islamabad", "Karachi", "Faisalabad"];
//
//   late stt.SpeechToText _speech;
//   bool _isListening = false;
//   final TextEditingController _searchController = TextEditingController();
//
//   @override
//   void initState() {
//     super.initState();
//     _speech = stt.SpeechToText();
//   }
//
//   void _listen() async {
//     if (!_isListening) {
//       bool available = await _speech.initialize();
//       if (available) {
//         setState(() => _isListening = true);
//         _speech.listen(onResult: (val) {
//           setState(() {
//             _searchController.text = val.recognizedWords;
//             searchQuery = val.recognizedWords;
//             if (val.finalResult) _isListening = false;
//           });
//         });
//       }
//     } else {
//       setState(() => _isListening = false);
//       _speech.stop();
//     }
//   }
//
//   void _showCityDialog() {
//     showDialog(
//       context: context,
//       builder: (context) => SimpleDialog(
//         title: const Text("Select City"),
//         backgroundColor: const Color(0xFF0D1B2E),
//         children: cityList.map((c) => SimpleDialogOption(
//           onPressed: () {
//             setState(() => currentCity = c);
//             Navigator.pop(context);
//           },
//           child: Text(c, style: TextStyle(color: currentCity == c ? Colors.amber : Colors.white)),
//         )).toList(),
//       ),
//     );
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     final _p = [
//       PropertyList(filterCity: currentCity, query: searchQuery),
//       const AIRedesignScreen(), // AI DESIGN TAB ADDED
//       const PropertyAddScreen(),
//       const MyPropertiesScreen(),
//       const UserProfileScreen()
//     ];
//
//     return Scaffold(
//       extendBody: true,
//       appBar: _idx == 0 ? AppBar(
//         toolbarHeight: 80,
//         backgroundColor: Colors.transparent,
//         elevation: 0,
//         title: GlassBox(
//           padding: 5,
//           child: TextField(
//             controller: _searchController,
//             onChanged: (v) => setState(() => searchQuery = v),
//             decoration: InputDecoration(
//               hintText: _isListening ? "Listening..." : "Search properties...",
//               prefixIcon: const Icon(Icons.search, color: Colors.amber),
//               suffixIcon: IconButton(
//                 icon: Icon(_isListening ? Icons.mic : Icons.mic_none, color: _isListening ? Colors.red : Colors.white70),
//                 onPressed: _listen,
//               ),
//               border: InputBorder.none,
//             ),
//           ),
//         ),
//         actions: [IconButton(icon: const Icon(Icons.location_on, color: Colors.amber), onPressed: _showCityDialog)],
//       ) : null,
//       bottomNavigationBar: ClipRect(
//         child: BackdropFilter(
//           filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
//           child: BottomNavigationBar(
//             currentIndex: _idx, onTap: (i) => setState(() => _idx = i),
//             type: BottomNavigationBarType.fixed, selectedItemColor: const Color(0xFFFFD700),
//             unselectedItemColor: Colors.white54,
//             backgroundColor: const Color(0xFF0D1B2E).withOpacity(0.8),
//             items: const [
//               BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
//               BottomNavigationBarItem(icon: Icon(Icons.auto_awesome), label: "AI Design"),
//               BottomNavigationBarItem(icon: Icon(Icons.add_box), label: "Post"),
//               BottomNavigationBarItem(icon: Icon(Icons.list_alt), label: "Ads"),
//               BottomNavigationBarItem(icon: Icon(Icons.person), label: "Profile"),
//             ],
//           ),
//         ),
//       ),
//       body: _p[_idx],
//     );
//   }
// }
//
// // ================= 4. PROPERTY LIST =================
// class PropertyList extends StatelessWidget {
//   final String filterCity;
//   final String query;
//   const PropertyList({required this.filterCity, required this.query, super.key});
//
//   @override
//   Widget build(BuildContext context) {
//     Query dbQuery = FirebaseDatabase.instance.ref("properties");
//     if (filterCity != "All") dbQuery = dbQuery.orderByChild("location").equalTo(filterCity);
//
//     return AppBackground(
//       child: StreamBuilder(
//         stream: dbQuery.onValue,
//         builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
//           if (!snapshot.hasData || snapshot.data!.snapshot.value == null) return Center(child: Text("No properties in $filterCity"));
//           Map data = snapshot.data!.snapshot.value as Map;
//           List items = data.entries.where((e) => e.value['title'].toString().toLowerCase().contains(query.toLowerCase())).toList();
//
//           if (items.isEmpty) return const Center(child: Text("No matches found"));
//
//           return ListView.builder(
//             padding: const EdgeInsets.all(20),
//             itemCount: items.length,
//             itemBuilder: (context, i) {
//               var p = items[i].value;
//               return GestureDetector(
//                 onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DetailScreen(p))),
//                 child: Container(
//                   margin: const EdgeInsets.only(bottom: 20),
//                   child: GlassBox(padding: 0, child: Column(children: [
//                     ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(25)), child: Image.network(p['image'], height: 180, width: double.infinity, fit: BoxFit.cover)),
//                     Padding(padding: const EdgeInsets.all(15), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
//                       Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
//                         Text(p['title'], style: const TextStyle(fontWeight: FontWeight.bold)),
//                         Text(p['location'], style: const TextStyle(fontSize: 12, color: Colors.white54)),
//                       ]),
//                       Text("Rs. ${p['price']}", style: const TextStyle(color: Colors.amber)),
//                     ])),
//                   ])),
//                 ),
//               );
//             },
//           );
//         },
//       ),
//     );
//   }
// }
//
// // ================= 5. ADD PROPERTY =================
// class PropertyAddScreen extends StatefulWidget {
//   const PropertyAddScreen({super.key});
//   @override
//   State<PropertyAddScreen> createState() => _PropertyAddScreenState();
// }
// class _PropertyAddScreenState extends State<PropertyAddScreen> {
//   final t = TextEditingController(), p = TextEditingController(), l = TextEditingController();
//   File? img; bool up = false; LatLng pos = const LatLng(31.5204, 74.3587);
//   GoogleMapController? mapController;
//
//   Future<void> _publish() async {
//     if (img == null || t.text.isEmpty) return;
//     setState(() => up = true);
//     var req = http.MultipartRequest('POST', Uri.parse('https://api.imgbb.com/1/upload?key=a807c4d32a229c8bcaf4318f9ade3aac'));
//     req.files.add(await http.MultipartFile.fromPath('image', img!.path));
//     var res = await req.send();
//     var link = jsonDecode(await res.stream.bytesToString())['data']['url'];
//     await FirebaseDatabase.instance.ref("properties").push().set({
//       "title": t.text, "price": p.text, "location": l.text, "image": link, "lat": pos.latitude, "lng": pos.longitude, "userId": FirebaseAuth.instance.currentUser!.uid
//     });
//     setState(() => up = false);
//     Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNavigation()));
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: SingleChildScrollView(
//         padding: const EdgeInsets.all(20),
//         child: GlassBox(child: Column(children: [
//           GestureDetector(
//             onTap: () async {
//               final f = await ImagePicker().pickImage(source: ImageSource.gallery);
//               if(f!=null) setState(()=> img = File(f.path));
//             },
//             child: Container(height: 150, width: double.infinity, decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(15)), child: img == null ? const Icon(Icons.add_a_photo, size: 50) : ClipRRect(borderRadius: BorderRadius.circular(15), child: Image.file(img!, fit: BoxFit.cover))),
//           ),
//           const SizedBox(height: 15),
//           TextField(controller: t, decoration: const InputDecoration(hintText: "Title")),
//           TextField(controller: p, decoration: const InputDecoration(hintText: "Price")),
//           TextField(controller: l, decoration: const InputDecoration(hintText: "Location")),
//           const SizedBox(height: 15),
//           SizedBox(height: 180, child: ClipRRect(borderRadius: BorderRadius.circular(15), child: GoogleMap(initialCameraPosition: CameraPosition(target: pos, zoom: 12), onMapCreated: (c) => mapController = c, onTap: (n)=> setState(()=> pos = n), markers: {Marker(markerId: const MarkerId("1"), position: pos)}))),
//           const SizedBox(height: 15),
//           up ? const CircularProgressIndicator() : ElevatedButton(onPressed: _publish, child: const Text("PUBLISH PROPERTY"))
//         ])),
//       ),
//     );
//   }
// }
//
// // ================= 6. DETAIL SCREEN =================
// class DetailScreen extends StatelessWidget {
//   final dynamic p;
//   const DetailScreen(this.p, {super.key});
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Padding(
//         padding: const EdgeInsets.all(20),
//         child: Column(children: [
//           ClipRRect(borderRadius: BorderRadius.circular(25), child: Image.network(p['image'], height: 250, width: double.infinity, fit: BoxFit.cover)),
//           const SizedBox(height: 20),
//           GlassBox(child: Column(children: [
//             Text(p['title'], style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
//             Text("Rs. ${p['price']}", style: const TextStyle(color: Colors.amber, fontSize: 18)),
//             const SizedBox(height: 20),
//             Row(children: [
//               Expanded(child: ElevatedButton.icon(
//                   icon: const Icon(Icons.chat),
//                   style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6A5AE0)),
//                   onPressed: () {
//                     String myId = FirebaseAuth.instance.currentUser!.uid;
//                     String ownerId = p['userId'];
//                     if(myId == ownerId) return;
//                     List<String> ids = [myId, ownerId];
//                     ids.sort();
//                     String roomId = ids.join("_");
//                     Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(chatRoomId: roomId, receiverName: p['title'])));
//                   },
//                   label: const Text("CHAT WITH OWNER")
//               )),
//             ]),
//             const SizedBox(height: 10),
//             Row(children: [
//               Expanded(child: ElevatedButton.icon(icon: const Icon(Icons.view_in_ar), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PanoramaViewer(child: Image.network(p['image'])))), label: const Text("360 TOUR"))),
//               const SizedBox(width: 10),
//               Expanded(child: ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: Colors.green.shade700), icon: const Icon(Icons.directions), onPressed: () async => await launchUrl(Uri.parse("google.navigation:q=${p['lat']},${p['lng']}")), label: const Text("ROUTE"))),
//             ])
//           ]))
//         ]),
//       ),
//     );
//   }
// }
//
// // ================= 7. CHAT SCREEN =================
// class ChatScreen extends StatefulWidget {
//   final String chatRoomId;
//   final String receiverName;
//   const ChatScreen({required this.chatRoomId, required this.receiverName, super.key});
//   @override
//   State<ChatScreen> createState() => _ChatScreenState();
// }
// class _ChatScreenState extends State<ChatScreen> {
//   final TextEditingController _msg = TextEditingController();
//   final String myUid = FirebaseAuth.instance.currentUser!.uid;
//   void _send() {
//     if (_msg.text.trim().isEmpty) return;
//     FirebaseDatabase.instance.ref("chats/${widget.chatRoomId}").push().set({
//       "sender": myUid, "text": _msg.text.trim(), "time": ServerValue.timestamp
//     });
//     _msg.clear();
//   }
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Column(children: [
//         AppBar(title: Text(widget.receiverName), backgroundColor: Colors.transparent, elevation: 0),
//         Expanded(child: StreamBuilder(
//           stream: FirebaseDatabase.instance.ref("chats/${widget.chatRoomId}").onValue,
//           builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
//             if (!snapshot.hasData || snapshot.data!.snapshot.value == null) return const Center(child: Text("Start Chatting..."));
//             Map data = snapshot.data!.snapshot.value as Map;
//             var list = data.entries.toList()..sort((a,b) => b.value['time'].compareTo(a.value['time']));
//             return ListView.builder(reverse: true, itemCount: list.length, itemBuilder: (context, i) {
//               bool isMe = list[i].value['sender'] == myUid;
//               return Align(alignment: isMe ? Alignment.centerRight : Alignment.centerLeft, child: Container(padding: const EdgeInsets.all(12), margin: const EdgeInsets.all(8), decoration: BoxDecoration(color: isMe ? const Color(0xFF6A5AE0) : Colors.white10, borderRadius: BorderRadius.circular(15)), child: Text(list[i].value['text'])));
//             });
//           },
//         )),
//         Padding(padding: const EdgeInsets.all(15), child: Row(children: [
//           Expanded(child: GlassBox(padding: 5, child: TextField(controller: _msg, decoration: const InputDecoration(hintText: "Message...", border: InputBorder.none)))),
//           const SizedBox(width: 10),
//           FloatingActionButton(onPressed: _send, backgroundColor: Colors.amber, child: const Icon(Icons.send, color: Colors.black))
//         ]))
//       ]),
//     );
//   }
// }
//
// // ================= 8. AI REDESIGN SCREEN (NEW) =================
// class AIRedesignScreen extends StatefulWidget {
//   const AIRedesignScreen({super.key});
//   @override
//   State<AIRedesignScreen> createState() => _AIRedesignScreenState();
// }
// class _AIRedesignScreenState extends State<AIRedesignScreen> {
//   File? _selectedImage;
//   String _aiAdvice = "Apni khali jagah ya kamray ki photo upload karein aur AI se mashwara lein!";
//   bool _loading = false;
//
//   // YOUR KEY IS PLACED HERE
//   final String _apiKey = "AIzaSyAiR5vxV_od2COOTMT26MWmVIBJ-jLlva4";
//
//   Future<void> _pickImage() async {
//     final picker = ImagePicker();
//     final pickedFile = await picker.pickImage(source: ImageSource.gallery);
//     if (pickedFile != null) setState(() => _selectedImage = File(pickedFile.path));
//   }
//
//   void _analyzeDesign() async {
//     if (_selectedImage == null) {
//       ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Pehle photo select karein!")));
//       return;
//     }
//     setState(() { _loading = true; _aiAdvice = "AI photo ko dekh raha hai..."; });
//     try {
//       final model = GenerativeModel(model: 'gemini-1.5-flash', apiKey: _apiKey);
//       final imageBytes = await _selectedImage!.readAsBytes();
//
//       final prompt = TextPart("Suggest a detailed modern interior design, furniture placement, and color scheme for this space shown in the image.");
//       final imagePart = DataPart('image/jpeg', imageBytes);
//
//       final response = await model.generateContent([Content.multi([prompt, imagePart])]);
//
//       setState(() {
//         _aiAdvice = response.text ?? "AI ne koi suggestion nahi di.";
//         _loading = false;
//       });
//     } catch (e) {
//       setState(() {
//         _aiAdvice = "Error: API Key check karein ya internet ka masla hai.";
//         _loading = false;
//       });
//     }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: SingleChildScrollView(
//         padding: const EdgeInsets.all(20),
//         child: Column(children: [
//           const Icon(Icons.auto_awesome, size: 60, color: Colors.amber),
//           const SizedBox(height: 10),
//           const Text("AI INTERIOR DESIGNER", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
//           const SizedBox(height: 30),
//           GestureDetector(
//             onTap: _pickImage,
//             child: Container(
//               height: 250, width: double.infinity,
//               decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white24)),
//               child: _selectedImage == null
//                   ? const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.add_a_photo, size: 50), Text("Upload Room Photo")])
//                   : ClipRRect(borderRadius: BorderRadius.circular(20), child: Image.file(_selectedImage!, fit: BoxFit.cover)),
//             ),
//           ),
//           const SizedBox(height: 20),
//           _loading ? const CircularProgressIndicator() : ElevatedButton(
//               onPressed: _analyzeDesign,
//               style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6A5AE0)),
//               child: const Text("ANALYZE & REDESIGN")
//           ),
//           const SizedBox(height: 20),
//           if (_aiAdvice.isNotEmpty) GlassBox(child: Text(_aiAdvice, style: const TextStyle(fontSize: 14, height: 1.5))),
//           const SizedBox(height: 100),
//         ]),
//       ),
//     );
//   }
// }
//
// // ================= 9. MY ADS & PROFILE =================
// class MyPropertiesScreen extends StatelessWidget {
//   const MyPropertiesScreen({super.key});
//   @override
//   Widget build(BuildContext context) {
//     String uid = FirebaseAuth.instance.currentUser!.uid;
//     return AppBackground(
//       child: StreamBuilder(
//         stream: FirebaseDatabase.instance.ref("properties").orderByChild("userId").equalTo(uid).onValue,
//         builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
//           if (!snapshot.hasData || snapshot.data!.snapshot.value == null) return const Center(child: Text("No ads yet"));
//           Map data = snapshot.data!.snapshot.value as Map;
//           return ListView(padding: const EdgeInsets.all(20), children: data.entries.map((e) => Card(child: ListTile(leading: Image.network(e.value['image'], width: 50), title: Text(e.value['title']), trailing: IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => FirebaseDatabase.instance.ref("properties/${e.key}").remove())))).toList());
//         },
//       ),
//     );
//   }
// }
// class UserProfileScreen extends StatelessWidget {
//   const UserProfileScreen({super.key});
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Center(child: ElevatedButton(onPressed: () { FirebaseAuth.instance.signOut(); Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthScreen())); }, child: const Text("Logout"))),
//     );
//   }
// }

// importent code
// import 'dart:convert';
// import 'dart:io';
// import 'dart:ui';
// import 'package:flutter/material.dart';
// import 'package:image_picker/image_picker.dart';
// import 'package:http/http.dart' as http;
// import 'package:firebase_core/firebase_core.dart';
// import 'package:firebase_database/firebase_database.dart';
// import 'package:firebase_auth/firebase_auth.dart';
// import 'package:panorama_viewer/panorama_viewer.dart';
// import 'package:url_launcher/url_launcher.dart';
// import 'package:google_maps_flutter/google_maps_flutter.dart';
// import 'package:geolocator/geolocator.dart';
// import 'package:android_intent_plus/android_intent.dart';
// import 'package:geocoding/geocoding.dart';
// import 'package:speech_to_text/speech_to_text.dart' as stt;
//
// void main() async {
//   WidgetsFlutterBinding.ensureInitialized();
//   await Firebase.initializeApp();
//   runApp(const MyApp());
// }
//
// class MyApp extends StatelessWidget {
//   const MyApp({super.key});
//   @override
//   Widget build(BuildContext context) {
//     return MaterialApp(
//       debugShowCheckedModeBanner: false,
//       theme: ThemeData(brightness: Brightness.dark, fontFamily: 'sans-serif'),
//       home: const SplashScreen(),
//     );
//   }
// }
//
// // ================= UI HELPERS =================
// class AppBackground extends StatelessWidget {
//   final Widget child;
//   const AppBackground({required this.child, super.key});
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       body: Stack(
//         children: [
//           Container(decoration: const BoxDecoration(image: DecorationImage(image: NetworkImage("https://images.unsplash.com/photo-1582268611958-ebfd161ef9cf?q=80&w=2070"), fit: BoxFit.cover))),
//           Container(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black.withOpacity(0.4), const Color(0xFF0D1B2E).withOpacity(0.96)]))),
//           SafeArea(child: child),
//         ],
//       ),
//     );
//   }
// }
//
// class GlassBox extends StatelessWidget {
//   final Widget child;
//   final double padding;
//   const GlassBox({required this.child, this.padding = 20, super.key});
//   @override
//   Widget build(BuildContext context) {
//     return ClipRRect(
//       borderRadius: BorderRadius.circular(25),
//       child: BackdropFilter(
//         filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
//         child: Container(
//           padding: EdgeInsets.all(padding),
//           decoration: BoxDecoration(color: Colors.white.withOpacity(0.08), borderRadius: BorderRadius.circular(25), border: Border.all(color: Colors.white.withOpacity(0.15))),
//           child: child,
//         ),
//       ),
//     );
//   }
// }
//
// // ================= 1. SPLASH SCREEN =================
// class SplashScreen extends StatefulWidget {
//   const SplashScreen({super.key});
//   @override
//   State<SplashScreen> createState() => _SplashScreenState();
// }
// class _SplashScreenState extends State<SplashScreen> {
//   @override
//   void initState() {
//     super.initState();
//     Future.delayed(const Duration(seconds: 3), () {
//       if (FirebaseAuth.instance.currentUser != null) {
//         Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNavigation()));
//       } else {
//         Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthScreen()));
//       }
//     });
//   }
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Center(
//         child: Column(
//           mainAxisAlignment: MainAxisAlignment.center,
//           children: const [
//             Icon(Icons.home_work_rounded, size: 100, color: Color(0xFFFFD700)),
//             SizedBox(height: 20),
//             Text("Virtual Tour App", style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
//             Text("Explore Properties in 360°", style: TextStyle(color: Colors.white54)),
//           ],
//         ),
//       ),
//     );
//   }
// }
//
// // ================= 2. AUTH SCREEN =================
// class AuthScreen extends StatefulWidget {
//   const AuthScreen({super.key});
//   @override
//   State<AuthScreen> createState() => _AuthScreenState();
// }
// class _AuthScreenState extends State<AuthScreen> {
//   final _email = TextEditingController(), _pass = TextEditingController(), _name = TextEditingController();
//   bool isLogin = true, loading = false;
//
//   Future<void> _handleAuth() async {
//     setState(() => loading = true);
//     try {
//       if (isLogin) {
//         await FirebaseAuth.instance.signInWithEmailAndPassword(email: _email.text.trim(), password: _pass.text.trim());
//       } else {
//         UserCredential u = await FirebaseAuth.instance.createUserWithEmailAndPassword(email: _email.text.trim(), password: _pass.text.trim());
//         await FirebaseDatabase.instance.ref("users/${u.user!.uid}").set({"name": _name.text.trim(), "email": _email.text.trim()});
//       }
//       Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNavigation()));
//     } catch (e) {
//       ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
//     }
//     setState(() => loading = false);
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Center(
//         child: SingleChildScrollView(
//           padding: const EdgeInsets.all(30),
//           child: GlassBox(
//             child: Column(
//               children: [
//                 Text(isLogin ? "Login" : "Register", style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
//                 const SizedBox(height: 30),
//                 if (!isLogin) ...[_field(_name, "Full Name", Icons.person), const SizedBox(height: 15)],
//                 _field(_email, "Email", Icons.email),
//                 const SizedBox(height: 15),
//                 _field(_pass, "Password", Icons.lock, isPass: true),
//                 const SizedBox(height: 30),
//                 loading ? const CircularProgressIndicator() : Container(
//                   width: double.infinity, height: 55,
//                   decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF6A5AE0), Color(0xFF9086E9)]), borderRadius: BorderRadius.circular(15)),
//                   child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.transparent, shadowColor: Colors.transparent), onPressed: _handleAuth, child: Text(isLogin ? "LOGIN" : "SIGN UP")),
//                 ),
//                 TextButton(onPressed: () => setState(() => isLogin = !isLogin), child: Text(isLogin ? "Create account" : "Back to Login", style: const TextStyle(color: Colors.white70))),
//               ],
//             ),
//           ),
//         ),
//       ),
//     );
//   }
//   Widget _field(TextEditingController c, String h, IconData i, {bool isPass = false}) => TextField(controller: c, obscureText: isPass, decoration: InputDecoration(hintText: h, prefixIcon: Icon(i, color: Colors.white70), filled: true, fillColor: Colors.white10, border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none)));
// }
//
// // ================= 3. NAVIGATION (VOICE & AI) =================
// class MainNavigation extends StatefulWidget {
//   const MainNavigation({super.key});
//   @override
//   State<MainNavigation> createState() => _MainNavigationState();
// }
//
// class _MainNavigationState extends State<MainNavigation> {
//   int _idx = 0;
//   String currentCity = "All";
//   String searchQuery = "";
//   final List<String> cityList = ["All", "Sargodha", "Lahore", "Islamabad", "Karachi", "Faisalabad"];
//
//   late stt.SpeechToText _speech;
//   bool _isListening = false;
//   final TextEditingController _searchController = TextEditingController();
//
//   @override
//   void initState() {
//     super.initState();
//     _speech = stt.SpeechToText();
//     _autoDetectCity();
//   }
//
//   Future<void> _autoDetectCity() async {
//     try {
//       Position pos = await Geolocator.getCurrentPosition();
//       List<Placemark> marks = await placemarkFromCoordinates(pos.latitude, pos.longitude);
//       if (marks.isNotEmpty) {
//         setState(() => currentCity = marks[0].locality ?? "All");
//       }
//     } catch (e) { print("GPS Error: $e"); }
//   }
//
//   void _listen() async {
//     if (!_isListening) {
//       bool available = await _speech.initialize();
//       if (available) {
//         setState(() => _isListening = true);
//         _speech.listen(onResult: (val) {
//           setState(() {
//             _searchController.text = val.recognizedWords;
//             searchQuery = val.recognizedWords;
//             if (val.finalResult) _isListening = false;
//           });
//         });
//       }
//     } else {
//       setState(() => _isListening = false);
//       _speech.stop();
//     }
//   }
//
//   void _showCityDialog() {
//     showDialog(
//       context: context,
//       builder: (context) => SimpleDialog(
//         title: const Text("Select City"),
//         backgroundColor: const Color(0xFF0D1B2E),
//         children: cityList.map((c) => SimpleDialogOption(
//           onPressed: () {
//             setState(() => currentCity = c);
//             Navigator.pop(context);
//           },
//           child: Text(c, style: TextStyle(color: currentCity == c ? Colors.amber : Colors.white)),
//         )).toList(),
//       ),
//     );
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     final _p = [
//       PropertyList(filterCity: currentCity, query: searchQuery),
//       const PropertyAddScreen(),
//       const MyPropertiesScreen(),
//       const UserProfileScreen()
//     ];
//
//     return Scaffold(
//       extendBody: true,
//       appBar: AppBar(
//         toolbarHeight: 80,
//         backgroundColor: Colors.transparent,
//         elevation: 0,
//         title: GlassBox(
//           padding: 5,
//           child: TextField(
//             controller: _searchController,
//             onChanged: (v) => setState(() => searchQuery = v),
//             decoration: InputDecoration(
//               hintText: _isListening ? "Listening..." : "Search properties...",
//               prefixIcon: const Icon(Icons.search, color: Colors.amber),
//               suffixIcon: IconButton(
//                 icon: Icon(_isListening ? Icons.mic : Icons.mic_none, color: _isListening ? Colors.red : Colors.white70),
//                 onPressed: _listen,
//               ),
//               border: InputBorder.none,
//             ),
//           ),
//         ),
//         actions: [IconButton(icon: const Icon(Icons.location_on, color: Colors.amber), onPressed: _showCityDialog)],
//       ),
//       bottomNavigationBar: ClipRect(
//         child: BackdropFilter(
//           filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
//           child: BottomNavigationBar(
//             currentIndex: _idx, onTap: (i) => setState(() => _idx = i),
//             type: BottomNavigationBarType.fixed, selectedItemColor: const Color(0xFFFFD700),
//             backgroundColor: const Color(0xFF0D1B2E).withOpacity(0.8),
//             items: const [
//               BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
//               BottomNavigationBarItem(icon: Icon(Icons.add_box), label: "Post"),
//               BottomNavigationBarItem(icon: Icon(Icons.list_alt), label: "Ads"),
//               BottomNavigationBarItem(icon: Icon(Icons.person), label: "Profile"),
//             ],
//           ),
//         ),
//       ),
//       body: _p[_idx],
//     );
//   }
// }
//
// // ================= 4. PROPERTY LIST =================
// class PropertyList extends StatelessWidget {
//   final String filterCity;
//   final String query;
//   const PropertyList({required this.filterCity, required this.query, super.key});
//
//   @override
//   Widget build(BuildContext context) {
//     Query dbQuery = FirebaseDatabase.instance.ref("properties");
//     if (filterCity != "All") dbQuery = dbQuery.orderByChild("location").equalTo(filterCity);
//
//     return AppBackground(
//       child: StreamBuilder(
//         stream: dbQuery.onValue,
//         builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
//           if (!snapshot.hasData || snapshot.data!.snapshot.value == null) return Center(child: Text("No properties in $filterCity"));
//           Map data = snapshot.data!.snapshot.value as Map;
//           List items = data.entries.where((e) => e.value['title'].toString().toLowerCase().contains(query.toLowerCase())).toList();
//
//           if (items.isEmpty) return const Center(child: Text("No matches found"));
//
//           return ListView.builder(
//             padding: const EdgeInsets.all(20),
//             itemCount: items.length,
//             itemBuilder: (context, i) {
//               var p = items[i].value;
//               return GestureDetector(
//                 onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DetailScreen(p))),
//                 child: Container(
//                   margin: const EdgeInsets.only(bottom: 20),
//                   child: GlassBox(padding: 0, child: Column(children: [
//                     ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(25)), child: Image.network(p['image'], height: 180, width: double.infinity, fit: BoxFit.cover)),
//                     Padding(padding: const EdgeInsets.all(15), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
//                       Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
//                         Text(p['title'], style: const TextStyle(fontWeight: FontWeight.bold)),
//                         Text(p['location'], style: const TextStyle(fontSize: 12, color: Colors.white54)),
//                       ]),
//                       Text("Rs. ${p['price']}", style: const TextStyle(color: Colors.amber)),
//                     ])),
//                   ])),
//                 ),
//               );
//             },
//           );
//         },
//       ),
//     );
//   }
// }
//
// // ================= 5. ADD PROPERTY =================
// class PropertyAddScreen extends StatefulWidget {
//   const PropertyAddScreen({super.key});
//   @override
//   State<PropertyAddScreen> createState() => _PropertyAddScreenState();
// }
// class _PropertyAddScreenState extends State<PropertyAddScreen> {
//   final t = TextEditingController(), p = TextEditingController(), l = TextEditingController();
//   File? img; bool up = false; LatLng pos = const LatLng(31.5204, 74.3587);
//   GoogleMapController? mapController;
//
//   Future<void> _getCurrentLocation() async {
//     Position position = await Geolocator.getCurrentPosition();
//     setState(() {
//       pos = LatLng(position.latitude, position.longitude);
//       mapController?.animateCamera(CameraUpdate.newLatLng(pos));
//       _updateCityFromPos(pos);
//     });
//   }
//
//   Future<void> _updateCityFromPos(LatLng position) async {
//     List<Placemark> marks = await placemarkFromCoordinates(position.latitude, position.longitude);
//     if(marks.isNotEmpty) setState(() => l.text = marks[0].locality ?? "");
//   }
//
//   Future<void> _publish() async {
//     if (img == null || t.text.isEmpty) return;
//     setState(() => up = true);
//     var req = http.MultipartRequest('POST', Uri.parse('https://api.imgbb.com/1/upload?key=a807c4d32a229c8bcaf4318f9ade3aac'));
//     req.files.add(await http.MultipartFile.fromPath('image', img!.path));
//     var res = await req.send();
//     var link = jsonDecode(await res.stream.bytesToString())['data']['url'];
//     await FirebaseDatabase.instance.ref("properties").push().set({
//       "title": t.text, "price": p.text, "location": l.text, "image": link, "lat": pos.latitude, "lng": pos.longitude, "userId": FirebaseAuth.instance.currentUser!.uid
//     });
//     setState(() => up = false);
//     Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNavigation()));
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: SingleChildScrollView(
//         padding: const EdgeInsets.all(20),
//         child: GlassBox(child: Column(children: [
//           GestureDetector(
//             onTap: () async {
//               final f = await ImagePicker().pickImage(source: ImageSource.gallery);
//               if(f!=null) setState(()=> img = File(f.path));
//             },
//             child: Container(height: 150, width: double.infinity, decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(15)), child: img == null ? const Icon(Icons.add_a_photo, size: 50) : ClipRRect(borderRadius: BorderRadius.circular(15), child: Image.file(img!, fit: BoxFit.cover))),
//           ),
//           const SizedBox(height: 15),
//           TextField(controller: t, decoration: const InputDecoration(hintText: "Title")),
//           TextField(controller: p, decoration: const InputDecoration(hintText: "Price")),
//           TextField(controller: l, decoration: const InputDecoration(hintText: "Location")),
//           const SizedBox(height: 15),
//           SizedBox(height: 180, child: ClipRRect(borderRadius: BorderRadius.circular(15), child: GoogleMap(initialCameraPosition: CameraPosition(target: pos, zoom: 12), onMapCreated: (c) => mapController = c, onTap: (n)=> setState(()=> pos = n), markers: {Marker(markerId: const MarkerId("1"), position: pos)}))),
//           const SizedBox(height: 15),
//           up ? const CircularProgressIndicator() : ElevatedButton(onPressed: _publish, child: const Text("PUBLISH PROPERTY"))
//         ])),
//       ),
//     );
//   }
// }
//
// // ================= 6. DETAIL SCREEN (WITH CHAT) =================
// class DetailScreen extends StatelessWidget {
//   final dynamic p;
//   const DetailScreen(this.p, {super.key});
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Padding(
//         padding: const EdgeInsets.all(20),
//         child: Column(children: [
//           ClipRRect(borderRadius: BorderRadius.circular(25), child: Image.network(p['image'], height: 250, width: double.infinity, fit: BoxFit.cover)),
//           const SizedBox(height: 20),
//           GlassBox(child: Column(children: [
//             Text(p['title'], style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
//             Text("Rs. ${p['price']}", style: const TextStyle(color: Colors.amber, fontSize: 18)),
//             const SizedBox(height: 20),
//             Row(children: [
//               Expanded(child: ElevatedButton.icon(
//                   icon: const Icon(Icons.chat),
//                   style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6A5AE0)),
//                   onPressed: () {
//                     String myId = FirebaseAuth.instance.currentUser!.uid;
//                     String ownerId = p['userId'];
//                     if(myId == ownerId) return;
//                     List<String> ids = [myId, ownerId];
//                     ids.sort();
//                     String roomId = ids.join("_");
//                     Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(chatRoomId: roomId, receiverName: p['title'])));
//                   },
//                   label: const Text("CHAT WITH OWNER")
//               )),
//             ]),
//             const SizedBox(height: 10),
//             Row(children: [
//               Expanded(child: ElevatedButton.icon(icon: const Icon(Icons.view_in_ar), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PanoramaViewer(child: Image.network(p['image'])))), label: const Text("360 TOUR"))),
//               const SizedBox(width: 10),
//               Expanded(child: ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: Colors.green.shade700), icon: const Icon(Icons.directions), onPressed: () async => await launchUrl(Uri.parse("google.navigation:q=${p['lat']},${p['lng']}")), label: const Text("ROUTE"))),
//             ])
//           ]))
//         ]),
//       ),
//     );
//   }
// }
//
// // ================= 7. CHAT SCREEN =================
// class ChatScreen extends StatefulWidget {
//   final String chatRoomId;
//   final String receiverName;
//   const ChatScreen({required this.chatRoomId, required this.receiverName, super.key});
//   @override
//   State<ChatScreen> createState() => _ChatScreenState();
// }
//
// class _ChatScreenState extends State<ChatScreen> {
//   final TextEditingController _msg = TextEditingController();
//   final String myUid = FirebaseAuth.instance.currentUser!.uid;
//
//   void _send() {
//     if (_msg.text.trim().isEmpty) return;
//     FirebaseDatabase.instance.ref("chats/${widget.chatRoomId}").push().set({
//       "sender": myUid, "text": _msg.text.trim(), "time": ServerValue.timestamp
//     });
//     _msg.clear();
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Column(children: [
//         AppBar(title: Text(widget.receiverName), backgroundColor: Colors.transparent, elevation: 0),
//         Expanded(child: StreamBuilder(
//           stream: FirebaseDatabase.instance.ref("chats/${widget.chatRoomId}").onValue,
//           builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
//             if (!snapshot.hasData || snapshot.data!.snapshot.value == null) return const Center(child: Text("Start Chatting..."));
//             Map data = snapshot.data!.snapshot.value as Map;
//             var list = data.entries.toList()..sort((a,b) => b.value['time'].compareTo(a.value['time']));
//             return ListView.builder(reverse: true, itemCount: list.length, itemBuilder: (context, i) {
//               bool isMe = list[i].value['sender'] == myUid;
//               return Align(alignment: isMe ? Alignment.centerRight : Alignment.centerLeft, child: Container(padding: const EdgeInsets.all(12), margin: const EdgeInsets.all(8), decoration: BoxDecoration(color: isMe ? const Color(0xFF6A5AE0) : Colors.white10, borderRadius: BorderRadius.circular(15)), child: Text(list[i].value['text'])));
//             });
//           },
//         )),
//         Padding(padding: const EdgeInsets.all(15), child: Row(children: [
//           Expanded(child: GlassBox(padding: 5, child: TextField(controller: _msg, decoration: const InputDecoration(hintText: "Message...", border: InputBorder.none)))),
//           const SizedBox(width: 10),
//           FloatingActionButton(onPressed: _send, backgroundColor: Colors.amber, child: const Icon(Icons.send, color: Colors.black))
//         ]))
//       ]),
//     );
//   }
// }
//
// // ================= 8. MY ADS & PROFILE =================
// class MyPropertiesScreen extends StatelessWidget {
//   const MyPropertiesScreen({super.key});
//   @override
//   Widget build(BuildContext context) {
//     String uid = FirebaseAuth.instance.currentUser!.uid;
//     return AppBackground(
//       child: StreamBuilder(
//         stream: FirebaseDatabase.instance.ref("properties").orderByChild("userId").equalTo(uid).onValue,
//         builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
//           if (!snapshot.hasData || snapshot.data!.snapshot.value == null) return const Center(child: Text("No ads yet"));
//           Map data = snapshot.data!.snapshot.value as Map;
//           return ListView(padding: const EdgeInsets.all(20), children: data.entries.map((e) => Card(child: ListTile(leading: Image.network(e.value['image'], width: 50), title: Text(e.value['title']), trailing: IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => FirebaseDatabase.instance.ref("properties/${e.key}").remove())))).toList());
//         },
//       ),
//     );
//   }
// }
//
// class UserProfileScreen extends StatelessWidget {
//   const UserProfileScreen({super.key});
//   @override
//   Widget build(BuildContext context) {
//     return AppBackground(
//       child: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
//         const CircleAvatar(radius: 50, backgroundImage: NetworkImage("https://i.imgur.com/8Km9tLL.png")),
//         const SizedBox(height: 20),
//         ElevatedButton(onPressed: () { FirebaseAuth.instance.signOut(); Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthScreen())); }, child: const Text("Logout")),
//       ])),
//     );
//   }
// }

// 100% code
// import 'dart:convert';
// import 'dart:io';
// import 'package:flutter/material.dart';
// import 'package:image_picker/image_picker.dart';
// import 'package:http/http.dart' as http;
// import 'package:firebase_core/firebase_core.dart';
// import 'package:firebase_database/firebase_database.dart';
// import 'package:firebase_auth/firebase_auth.dart';
// import 'package:panorama_viewer/panorama_viewer.dart';
// import 'package:url_launcher/url_launcher.dart';
// import 'package:google_maps_flutter/google_maps_flutter.dart';
//
// void main() async {
//   WidgetsFlutterBinding.ensureInitialized();
//   await Firebase.initializeApp();
//   runApp(const MyApp());
// }
//
// class MyApp extends StatelessWidget {
//   const MyApp({super.key});
//   @override
//   Widget build(BuildContext context) {
//     return MaterialApp(
//       title: 'Virtual Tour App',
//       debugShowCheckedModeBanner: false,
//       theme: ThemeData(primarySwatch: Colors.blue, useMaterial3: true, fontFamily: 'sans-serif'),
//       home: const SplashScreen(),
//     );
//   }
// }
//
// // ================= 0. MODERN SPLASH SCREEN =================
// class SplashScreen extends StatefulWidget {
//   const SplashScreen({super.key});
//   @override
//   State<SplashScreen> createState() => _SplashScreenState();
// }
//
// class _SplashScreenState extends State<SplashScreen> {
//   @override
//   void initState() {
//     super.initState();
//     Future.delayed(const Duration(seconds: 3), () {
//       User? user = FirebaseAuth.instance.currentUser;
//       Navigator.pushReplacement(context, MaterialPageRoute(
//           builder: (_) => user != null ? const UserProfileScreen() : const AuthScreen()));
//     });
//   }
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       body: Container(
//         width: double.infinity,
//         decoration: const BoxDecoration(
//           gradient: LinearGradient(
//             begin: Alignment.topCenter,
//             end: Alignment.bottomCenter,
//             colors: [Color(0xFF0066FF), Color(0xFF003399)],
//           ),
//         ),
//         child: const Column(
//           mainAxisAlignment: MainAxisAlignment.center,
//           children: [
//             Icon(Icons.home_work_outlined, size: 100, color: Colors.white),
//             SizedBox(height: 20),
//             Text("Virtual Tour App",
//                 style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
//             SizedBox(height: 10),
//             Text("Explore Properties in 360°",
//                 style: TextStyle(color: Colors.white70, fontSize: 16)),
//           ],
//         ),
//       ),
//     );
//   }
// }
//
// // ================= 1. AUTH SCREEN =================
// class AuthScreen extends StatefulWidget {
//   const AuthScreen({super.key});
//   @override
//   State<AuthScreen> createState() => _AuthScreenState();
// }
//
// class _AuthScreenState extends State<AuthScreen> {
//   final _email = TextEditingController(), _pass = TextEditingController(), _name = TextEditingController();
//   File? _img; bool isLogin = true, loading = false;
//   final String myApiKey = "a807c4d32a229c8bcaf4318f9ade3aac";
//
//   Future<void> _auth() async {
//     if (_email.text.isEmpty || _pass.text.isEmpty) return;
//     setState(() => loading = true);
//     try {
//       if (isLogin) {
//         await FirebaseAuth.instance.signInWithEmailAndPassword(email: _email.text.trim(), password: _pass.text.trim());
//       } else {
//         if(_img == null) throw "Please select profile picture";
//         var req = http.MultipartRequest('POST', Uri.parse('https://api.imgbb.com/1/upload?key=$myApiKey'));
//         req.files.add(await http.MultipartFile.fromPath('image', _img!.path));
//         var res = await req.send();
//         var link = jsonDecode(await res.stream.bytesToString())['data']['url'];
//
//         UserCredential u = await FirebaseAuth.instance.createUserWithEmailAndPassword(email: _email.text.trim(), password: _pass.text.trim());
//         await FirebaseDatabase.instance.ref("users/${u.user!.uid}").set({"name": _name.text, "email": _email.text, "profilePic": link});
//       }
//       Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const UserProfileScreen()));
//     } catch (e) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
//     setState(() => loading = false);
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       appBar: AppBar(title: Text(isLogin ? "Login" : "Register")),
//       body: SingleChildScrollView(padding: const EdgeInsets.all(30), child: Column(children: [
//         if(!isLogin) GestureDetector(onTap: () async {
//           final f = await ImagePicker().pickImage(source: ImageSource.gallery);
//           if(f != null) setState(() => _img = File(f.path));
//         }, child: CircleAvatar(radius: 50, backgroundImage: _img != null ? FileImage(_img!) : null, child: _img == null ? const Icon(Icons.add_a_photo) : null)),
//         const SizedBox(height: 20),
//         if(!isLogin) TextField(controller: _name, decoration: const InputDecoration(labelText: "Full Name", border: OutlineInputBorder())),
//         const SizedBox(height: 10),
//         TextField(controller: _email, decoration: const InputDecoration(labelText: "Email", border: OutlineInputBorder())),
//         const SizedBox(height: 10),
//         TextField(controller: _pass, decoration: const InputDecoration(labelText: "Password", border: OutlineInputBorder()), obscureText: true),
//         const SizedBox(height: 20),
//         loading ? const CircularProgressIndicator() : ElevatedButton(style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50)), onPressed: _auth, child: Text(isLogin ? "Login" : "Register")),
//         TextButton(onPressed: () => setState(() => isLogin = !isLogin), child: Text(isLogin ? "Create Account" : "Back to Login"))
//       ])),
//     );
//   }
// }
//
// // ================= 2. DASHBOARD =================
// class UserProfileScreen extends StatelessWidget {
//   const UserProfileScreen({super.key});
//   @override
//   Widget build(BuildContext context) {
//     String uid = FirebaseAuth.instance.currentUser!.uid;
//     return Scaffold(
//       appBar: AppBar(title: const Text("Virtual Tour App"), actions: [IconButton(icon: const Icon(Icons.logout, color: Colors.red), onPressed: () => FirebaseAuth.instance.signOut().then((value) => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthScreen()))))]),
//       body: StreamBuilder(
//           stream: FirebaseDatabase.instance.ref("users/$uid").onValue,
//           builder: (context, snap) {
//             if (!snap.hasData || snap.data!.snapshot.value == null) return const Center(child: CircularProgressIndicator());
//             Map user = snap.data!.snapshot.value as Map;
//             return Column(children: [
//               const SizedBox(height: 20),
//               CircleAvatar(radius: 50, backgroundImage: NetworkImage(user['profilePic'] ?? "")),
//               const SizedBox(height: 10),
//               Text(user['name'] ?? "User", style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
//               const Divider(height: 40),
//               _menuItem(context, "View Marketplace", Icons.shop, Colors.orange, const PropertyList()),
//               _menuItem(context, "Post New Property", Icons.add_location_alt, Colors.blue, const PropertyAddScreen()),
//               _menuItem(context, "My Listings", Icons.list_alt, Colors.green, const MyPropertiesScreen()),
//             ]);
//           }
//       ),
//     );
//   }
//   Widget _menuItem(context, title, icon, color, screen) => ListTile(
//     leading: CircleAvatar(backgroundColor: color, child: Icon(icon, color: Colors.white)),
//     title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
//     trailing: const Icon(Icons.arrow_forward_ios, size: 16),
//     onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => screen)),
//   );
// }
//
// // ================= 3. PROPERTY ADD =================
// class PropertyAddScreen extends StatefulWidget {
//   const PropertyAddScreen({super.key});
//   @override
//   State<PropertyAddScreen> createState() => _PropertyAddScreenState();
// }
//
// class _PropertyAddScreenState extends State<PropertyAddScreen> {
//   final t = TextEditingController(), p = TextEditingController(), ph = TextEditingController(), d = TextEditingController(), l = TextEditingController();
//   File? img; bool up = false;
//   LatLng selectedPos = const LatLng(31.5204, 74.3587);
//   final String myApiKey = "a807c4d32a229c8bcaf4318f9ade3aac";
//
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       appBar: AppBar(title: const Text("Post Property")),
//       body: SingleChildScrollView(padding: const EdgeInsets.all(20), child: Column(children: [
//         GestureDetector(onTap: () async {
//           final f = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 50);
//           if(f != null) setState(() => img = File(f.path));
//         }, child: Container(height: 150, width: double.infinity, decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(10)), child: img != null ? Image.file(img!, fit: BoxFit.cover) : const Icon(Icons.camera_alt, size: 50))),
//         const SizedBox(height: 10),
//         TextField(controller: t, decoration: const InputDecoration(labelText: "Property Title")),
//         TextField(controller: p, decoration: const InputDecoration(labelText: "Price (Rs.)"), keyboardType: TextInputType.number),
//         TextField(controller: ph, decoration: const InputDecoration(labelText: "Phone")),
//         TextField(controller: l, decoration: const InputDecoration(labelText: "City / Area")),
//         TextField(controller: d, decoration: const InputDecoration(labelText: "Description"), maxLines: 2),
//         const SizedBox(height: 15),
//         SizedBox(height: 150, child: GoogleMap(initialCameraPosition: CameraPosition(target: selectedPos, zoom: 10), onTap: (pos) => setState(() => selectedPos = pos), markers: {Marker(markerId: const MarkerId("1"), position: selectedPos)})),
//         const SizedBox(height: 20),
//         up ? const CircularProgressIndicator() : ElevatedButton(
//             onPressed: () async {
//               if(img == null) return;
//               setState(() => up = true);
//               try {
//                 var req = http.MultipartRequest('POST', Uri.parse('https://api.imgbb.com/1/upload?key=$myApiKey'));
//                 req.files.add(await http.MultipartFile.fromPath('image', img!.path));
//                 var res = await req.send();
//                 var decoded = jsonDecode(await res.stream.bytesToString());
//                 if(decoded['data'] != null) {
//                   var link = decoded['data']['url'];
//                   await FirebaseDatabase.instance.ref("properties").push().set({
//                     "title": t.text, "price": p.text, "phone": ph.text, "description": d.text, "location": l.text.toLowerCase(),
//                     "lat": selectedPos.latitude, "lng": selectedPos.longitude, "image": link,
//                     "userId": FirebaseAuth.instance.currentUser!.uid, "likes": 0
//                   });
//                   Navigator.pop(context);
//                 }
//               } catch (e) { print(e); }
//               setState(() => up = false);
//             }, child: const Text("PUBLISH NOW"))
//       ])),
//     );
//   }
// }
//
// // ================= 4. MARKETPLACE =================
// class PropertyList extends StatefulWidget {
//   const PropertyList({super.key});
//   @override
//   State<PropertyList> createState() => _PropertyListState();
// }
//
// class _PropertyListState extends State<PropertyList> {
//   String searchQuery = "";
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       appBar: AppBar(title: const Text("Marketplace")),
//       body: Column(children: [
//         Padding(padding: const EdgeInsets.all(10), child: TextField(decoration: InputDecoration(hintText: "Search city...", prefixIcon: const Icon(Icons.search), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))), onChanged: (v) => setState(() => searchQuery = v.toLowerCase()))),
//         Expanded(child: StreamBuilder(stream: FirebaseDatabase.instance.ref("properties").onValue, builder: (context, snap) {
//           if(!snap.hasData || snap.data!.snapshot.value == null) return const Center(child: Text("No properties found."));
//           Map data = snap.data!.snapshot.value as Map;
//           var items = data.entries.where((e) => e.value['location'].toString().contains(searchQuery)).toList();
//           return ListView.builder(itemCount: items.length, itemBuilder: (c, i) => Card(margin: const EdgeInsets.all(8), child: ListTile(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DetailScreen(items[i].value, items[i].key))), leading: ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(items[i].value['image'], width: 60, height: 60, fit: BoxFit.cover)), title: Text(items[i].value['title'] ?? "Title"), subtitle: Text("Rs. ${items[i].value['price']}"), trailing: Wrap(children: [const Icon(Icons.favorite, color: Colors.red, size: 16), const SizedBox(width: 4), Text("${items[i].value['likes'] ?? 0}"), const Icon(Icons.arrow_forward_ios, size: 14)]))));
//         },
//         ),
//         ),
//       ]),
//     );
//   }
// }
//
// // ================= 5. DETAIL SCREEN =================
// class DetailScreen extends StatefulWidget {
//   final dynamic p; final dynamic id;
//   const DetailScreen(this.p, this.id, {super.key});
//   @override
//   State<DetailScreen> createState() => _DetailScreenState();
// }
//
// class _DetailScreenState extends State<DetailScreen> {
//   final comm = TextEditingController();
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       appBar: AppBar(title: Text(widget.p['title'])),
//       body: SingleChildScrollView(child: Column(children: [
//         Image.network(widget.p['image'], height: 250, width: double.infinity, fit: BoxFit.cover),
//         Padding(padding: const EdgeInsets.all(15), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
//           Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
//             Text("Rs. ${widget.p['price']}", style: const TextStyle(fontSize: 22, color: Colors.green, fontWeight: FontWeight.bold)),
//             Row(children: [
//               IconButton(icon: const Icon(Icons.favorite, color: Colors.red), onPressed: () => FirebaseDatabase.instance.ref("properties/${widget.id}/likes").set((widget.p['likes'] ?? 0) + 1)),
//               IconButton(icon: const Icon(Icons.call, color: Colors.blue), onPressed: () => launchUrl(Uri.parse("tel:${widget.p['phone']}"))),
//             ]),
//           ]),
//           const Divider(),
//           Text(widget.p['description'] ?? "No description."),
//           const SizedBox(height: 10),
//           ElevatedButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PanoramaScreen(widget.p['image']))), icon: const Icon(Icons.view_in_ar), label: const Text("VIRTUAL 360° TOUR")),
//           const SizedBox(height: 20),
//           const Text("Comments", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
//           StreamBuilder(stream: FirebaseDatabase.instance.ref("properties/${widget.id}/comments").onValue, builder: (context, snap) {
//             if(!snap.hasData || snap.data!.snapshot.value == null) return const Text("No comments yet.");
//             Map c = snap.data!.snapshot.value as Map;
//             return Column(children: c.values.map((v) => ListTile(title: Text(v['text'] ?? ""))).toList());
//           }),
//           TextField(controller: comm, decoration: InputDecoration(hintText: "Add a comment...", suffixIcon: IconButton(icon: const Icon(Icons.send), onPressed: () {
//             if(comm.text.isNotEmpty) { FirebaseDatabase.instance.ref("properties/${widget.id}/comments").push().set({"text": comm.text}); comm.clear(); }
//           }))),
//           const SizedBox(height: 20),
//           SizedBox(height: 200, child: GoogleMap(initialCameraPosition: CameraPosition(target: LatLng(widget.p['lat'], widget.p['lng']), zoom: 14), markers: {Marker(markerId: const MarkerId("1"), position: LatLng(widget.p['lat'], widget.p['lng']))})),
//         ]))
//       ])),
//     );
//   }
// }
//
// // ================= 6. OTHERS =================
// class MyPropertiesScreen extends StatelessWidget {
//   const MyPropertiesScreen({super.key});
//   @override
//   Widget build(BuildContext context) {
//     String uid = FirebaseAuth.instance.currentUser!.uid;
//     return Scaffold(
//       appBar: AppBar(title: const Text("My Listings")),
//       body: StreamBuilder(stream: FirebaseDatabase.instance.ref("properties").orderByChild("userId").equalTo(uid).onValue, builder: (context, snap) {
//         if(!snap.hasData || snap.data!.snapshot.value == null) return const Center(child: Text("No listings yet."));
//         Map data = snap.data!.snapshot.value as Map;
//         return ListView(children: data.entries.map((e) => ListTile(title: Text(e.value['title']), trailing: IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => FirebaseDatabase.instance.ref("properties/${e.key}").remove()))).toList());
//       }),
//     );
//   }
// }
//
// class PanoramaScreen extends StatelessWidget {
//   final String u; const PanoramaScreen(this.u, {super.key});
//   @override
//   Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text("360° Panorama")), body: PanoramaViewer(child: Image.network(u)));
// }
