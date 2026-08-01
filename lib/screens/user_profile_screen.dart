import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import '../widgets/glass_box.dart';
import 'auth_screen.dart';
import 'chat_screen.dart';

class UserProfileScreen extends StatelessWidget {
  const UserProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final String uid = user?.uid ?? "";

    return AppBackground(
      child: StreamBuilder(
        stream: FirebaseDatabase.instance.ref("users/$uid").onValue,
        builder: (context, AsyncSnapshot<DatabaseEvent> userSnap) {
          Map userData = {};
          if (userSnap.hasData && userSnap.data!.snapshot.value != null) {
            final val = userSnap.data!.snapshot.value;
            if (val is Map) userData = val;
          }
          final String name = userData['name'] ?? user?.displayName ?? "User";
          final String email = userData['email'] ?? user?.email ?? "";

          return StreamBuilder(
            stream: FirebaseDatabase.instance.ref("user_chats/$uid").onValue,
            builder: (context, AsyncSnapshot<DatabaseEvent> chatsSnap) {
              int chatsCount = 0;
              List chatsList = [];
              if (chatsSnap.hasData && chatsSnap.data!.snapshot.value != null) {
                final rawChats = chatsSnap.data!.snapshot.value;
                Map chatsData = {};
                if (rawChats is Map) chatsData = rawChats;
                else if (rawChats is List) {
                  for (int i = 0; i < rawChats.length; i++) {
                    if (rawChats[i] != null) chatsData[i.toString()] = rawChats[i];
                  }
                }
                chatsList = chatsData.values.toList()..sort((a, b) => (b['timestamp'] ?? 0).compareTo(a['timestamp'] ?? 0));
                chatsCount = chatsList.length;
              }

              return SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const SizedBox(height: 20),
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: 110,
                          height: 110,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              colors: [Color(0xFF00C2B2), Color(0xFF00998D)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF00C2B2).withOpacity(0.4),
                                blurRadius: 25,
                                spreadRadius: 5,
                              )
                            ],
                          ),
                          child: const Icon(Icons.person, size: 60, color: Colors.white),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    GlassBox(
                      child: Column(
                        children: [
                          Text(
                            name,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.email_outlined, color: Color(0xFF00C2B2), size: 16),
                              const SizedBox(width: 6),
                              Text(
                                email,
                                style: const TextStyle(color: Colors.white70, fontSize: 14),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    GlassBox(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                "Messages",
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF00C2B2),
                                  letterSpacing: 1,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF00C2B2).withOpacity(0.18),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: const Color(0xFF00C2B2).withOpacity(0.5)),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.chat_bubble_outline, color: Color(0xFF00C2B2), size: 16),
                                    const SizedBox(width: 5),
                                    Text(
                                      "$chatsCount Chats",
                                      style: const TextStyle(
                                        color: Color(0xFF00C2B2),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 15),
                          if (chatsList.isEmpty)
                            const Center(
                              child: Padding(
                                padding: EdgeInsets.symmetric(vertical: 10),
                                child: Text(
                                  "Koi messages nahi hain abhi.",
                                  style: TextStyle(color: Colors.white54, fontSize: 13),
                                ),
                              ),
                            )
                          else
                            ...chatsList.map((chat) {
                              return GestureDetector(
                                onTap: () {
                                  Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(
                                    chatRoomId: chat['chatRoomId'],
                                    receiverName: chat['otherUserName'] ?? "User",
                                    adTitle: chat['adTitle'] ?? "",
                                    adImage: chat['adImage'] ?? "",
                                    adKey: chat['adKey'] ?? "",
                                    otherUid: chat['otherUid'] ?? "",
                                  )));
                                },
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.06),
                                    borderRadius: BorderRadius.circular(15),
                                    border: Border.all(color: Colors.white.withOpacity(0.1)),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 50, height: 50,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: const Color(0xFF00C2B2).withOpacity(0.2),
                                          border: Border.all(color: const Color(0xFF00C2B2), width: 1.5),
                                        ),
                                        child: Center(
                                          child: Text(
                                            (chat['otherUserName']?.toString().isNotEmpty == true) ? chat['otherUserName'].toString()[0].toUpperCase() : "U",
                                            style: const TextStyle(color: Color(0xFF00C2B2), fontWeight: FontWeight.bold, fontSize: 20),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              chat['otherUserName'] ?? "User",
                                              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 16),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              chat['lastMessage'] ?? "",
                                              style: const TextStyle(color: Colors.white70, fontSize: 13),
                                              maxLines: 1, overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ),
                                      ),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: Image.network(
                                          chat['adImage'] ?? "https://via.placeholder.com/50",
                                          width: 40, height: 40, fit: BoxFit.cover,
                                          errorBuilder: (_,__,___) => Container(width:40, height:40, color: Colors.white10, child: const Icon(Icons.image, size: 16, color: Colors.white54)),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                        ],
                      ),
                    ),
                    const SizedBox(height: 25),
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.redAccent.withValues(alpha: 0.85),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                          elevation: 0,
                        ),
                        onPressed: () {
                          FirebaseAuth.instance.signOut();
                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(builder: (_) => const AuthScreen()),
                          );
                        },
                        icon: const Icon(Icons.logout_rounded),
                        label: const Text(
                          "Log Out",
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
