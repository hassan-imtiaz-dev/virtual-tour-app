import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../widgets/glass_box.dart';
import 'property_list.dart';

import 'property_add_screen.dart';
import 'my_properties_screen.dart';
import 'user_profile_screen.dart';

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
    _initSpeech();
  }

  void _initSpeech() async {
    try {
      _speech = stt.SpeechToText();
    } catch (e) {
      debugPrint("Speech init error: $e");
    }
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
        title: const Text("Select City", style: TextStyle(color: Colors.white)),
        backgroundColor: const Color(0xFF0D1B2E),
        children: cityList.map((c) => SimpleDialogOption(
          onPressed: () {
            setState(() => currentCity = c);
            Navigator.pop(context);
          },
          child: Text(c, style: TextStyle(color: currentCity == c ? const Color(0xFF00C2B2) : Colors.white70)),
        )).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> _p = [
      PropertyList(filterCity: currentCity, query: searchQuery),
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
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: _isListening ? "Listening..." : "Search properties...",
              hintStyle: const TextStyle(color: Colors.white54),
              prefixIcon: const Icon(Icons.search, color: Color(0xFF00C2B2)),
              suffixIcon: IconButton(
                icon: Icon(_isListening ? Icons.mic : Icons.mic_none, color: _isListening ? const Color(0xFF00C2B2) : Colors.white70),
                onPressed: _listen,
              ),
              border: InputBorder.none,
            ),
          ),
        ),
        actions: [IconButton(icon: const Icon(Icons.location_on, color: Color(0xFF00C2B2)), onPressed: _showCityDialog)],
      ) : null,
      bottomNavigationBar: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: BottomNavigationBar(
            currentIndex: _idx, onTap: (i) => setState(() => _idx = i),
            type: BottomNavigationBarType.fixed, selectedItemColor: const Color(0xFF00C2B2),
            unselectedItemColor: Colors.white54,
            backgroundColor: const Color(0xFF0D1B2E).withOpacity(0.8),
            items: const [
              BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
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
