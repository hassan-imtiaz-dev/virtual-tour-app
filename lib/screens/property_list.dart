import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import '../widgets/glass_box.dart';
import 'detail_screen.dart';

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
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: Color(0xFF00C2B2)));
          }
          if (snapshot.hasError) {
             return Center(child: Text("Error: ${snapshot.error}", style: const TextStyle(color: Colors.redAccent)));
          }
          
          final rawValue = snapshot.data?.snapshot.value;
          if (rawValue == null) {
            return Center(child: Text("No properties in $filterCity", style: const TextStyle(color: Colors.white70)));
          }

          Map<dynamic, dynamic> data = {};
          if (rawValue is List) {
            for (int i = 0; i < rawValue.length; i++) {
              if (rawValue[i] != null) {
                data[i.toString()] = rawValue[i];
              }
            }
          } else if (rawValue is Map) {
            data = rawValue;
          } else {
            return const Center(child: Text("Invalid data format from server", style: TextStyle(color: Colors.white70)));
          }

          // Filter by search query
          List items = data.entries.where((e) {
            final val = e.value;
            if (val is! Map) return false;
            String title = (val['title'] ?? "").toString().toLowerCase();
            return title.contains(query.toLowerCase());
          }).toList();

          if (items.isEmpty) return const Center(child: Text("No matches found", style: TextStyle(color: Colors.white70)));

          // ---- Rank by likes for posts in the last 7 days ----
          final now = DateTime.now().millisecondsSinceEpoch;
          final sevenDaysAgo = now - (7 * 24 * 60 * 60 * 1000);
          items.sort((a, b) {
            final aPosted = (a.value['postedAt'] ?? 0).toInt();
            final bPosted = (b.value['postedAt'] ?? 0).toInt();
            
            final aIsRecent = aPosted >= sevenDaysAgo;
            final bIsRecent = bPosted >= sevenDaysAgo;
            
            if (aIsRecent && !bIsRecent) return -1;
            if (!aIsRecent && bIsRecent) return 1;
            
            final aLikes = (a.value['likes'] ?? 0).toInt();
            final bLikes = (b.value['likes'] ?? 0).toInt();
            
            if (aLikes != bLikes) {
               return bLikes.compareTo(aLikes);
            }
            return bPosted.compareTo(aPosted);
          });

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 100),
            itemCount: items.length,
            itemBuilder: (context, i) {
              final key  = items[i].key as String;
              final prop = items[i].value;
              return PropertyCard(propKey: key, prop: prop);
            },
          );
        },
      ),
    );
  }
}

class PropertyCard extends StatefulWidget {
  final String propKey;
  final dynamic prop;
  const PropertyCard({required this.propKey, required this.prop, super.key});
  @override
  State<PropertyCard> createState() => _PropertyCardState();
}

class _PropertyCardState extends State<PropertyCard> {
  int _imgIndex = 0;
  bool _liked = false;

  @override
  void initState() {
    super.initState();
    final uid = FirebaseAuth.instance.currentUser?.uid ?? "";
    FirebaseDatabase.instance
        .ref("properties/${widget.propKey}/likedBy/$uid")
        .get()
        .then((snap) {
      if (snap.exists && mounted) setState(() => _liked = true);
    });
  }

  List<String> get _imageUrls {
    final imgs = widget.prop['imagesList'];
    if (imgs != null && imgs is List && imgs.isNotEmpty) {
      return imgs.map<String>((e) => e['url']?.toString() ?? "").where((u) => u.isNotEmpty).toList();
    }
    if (imgs != null && imgs is Map && imgs.isNotEmpty) {
      return imgs.values.map<String>((e) => e['url']?.toString() ?? "").where((u) => u.isNotEmpty).toList();
    }
    final single = widget.prop['image']?.toString() ?? "";
    return single.isNotEmpty ? [single] : [];
  }

  void _toggleLike() {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? "";
    if (uid.isEmpty) return;
    final ref = FirebaseDatabase.instance.ref("properties/${widget.propKey}");
    final currentLikes = (widget.prop['likes'] ?? 0).toInt();

    if (_liked) {
      ref.update({"likes": currentLikes - 1});
      ref.child("likedBy/$uid").remove();
    } else {
      ref.update({"likes": currentLikes + 1});
      ref.child("likedBy/$uid").set(true);
    }
    setState(() => _liked = !_liked);
  }

  @override
  Widget build(BuildContext context) {
    final urls = _imageUrls;
    final totalImgs = urls.length;
    final likes = (widget.prop['likes'] ?? 0).toInt();

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => DetailScreen(widget.prop, propKey: widget.propKey)),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 20),
        child: GlassBox(
          padding: 0,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(25)),
                child: Stack(
                  children: [
                    SizedBox(
                      height: 200,
                      width: double.infinity,
                      child: totalImgs > 0
                          ? Image.network(
                              urls[_imgIndex],
                              height: 200,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                height: 200,
                                color: Colors.white10,
                                child: const Icon(Icons.home, size: 60, color: Color(0xFF00C2B2)),
                              ),
                            )
                          : Container(height: 200, color: Colors.white10,
                              child: const Icon(Icons.home, size: 60, color: Color(0xFF00C2B2))),
                    ),
                    if (totalImgs > 1)
                      Positioned(
                        left: 8,
                        top: 0, bottom: 0,
                        child: Center(
                          child: GestureDetector(
                            onTap: () => setState(() => _imgIndex = (_imgIndex - 1 + totalImgs) % totalImgs),
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: const BoxDecoration(color: Colors.black45, shape: BoxShape.circle),
                              child: const Icon(Icons.chevron_left, color: Colors.white, size: 22),
                            ),
                          ),
                        ),
                      ),
                    if (totalImgs > 1)
                      Positioned(
                        right: 8,
                        top: 0, bottom: 0,
                        child: Center(
                          child: GestureDetector(
                            onTap: () => setState(() => _imgIndex = (_imgIndex + 1) % totalImgs),
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: const BoxDecoration(color: Colors.black45, shape: BoxShape.circle),
                              child: const Icon(Icons.chevron_right, color: Colors.white, size: 22),
                            ),
                          ),
                        ),
                      ),
                    if (totalImgs > 1)
                      Positioned(
                        top: 10,
                        right: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
                          child: Text(
                            "${_imgIndex + 1} / $totalImgs",
                            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    if (totalImgs > 1)
                      Positioned(
                        bottom: 8,
                        left: 0, right: 0,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(totalImgs, (d) => Container(
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            width: d == _imgIndex ? 16 : 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: d == _imgIndex ? const Color(0xFF00C2B2) : Colors.white54,
                              borderRadius: BorderRadius.circular(10),
                            ),
                          )),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(15, 12, 15, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.prop['title'] ?? "No Title",
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.white),
                          ),
                          const SizedBox(height: 4),
                          Row(children: [
                            const Icon(Icons.location_on, size: 13, color: Colors.white54),
                            const SizedBox(width: 3),
                            Text(widget.prop['location'] ?? "No Location",
                                style: const TextStyle(fontSize: 12, color: Colors.white54)),
                          ]),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          "Rs. ${widget.prop['price'] ?? '0'}",
                          style: const TextStyle(color: Color(0xFF00C2B2), fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                        const SizedBox(height: 6),
                        GestureDetector(
                          onTap: _toggleLike,
                          child: Row(
                            children: [
                              Icon(
                                _liked ? Icons.favorite : Icons.favorite_border,
                                color: _liked ? Colors.redAccent : Colors.white54,
                                size: 20,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                "$likes",
                                style: TextStyle(
                                  color: _liked ? Colors.redAccent : Colors.white54,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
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
      ),
    );
  }
}
