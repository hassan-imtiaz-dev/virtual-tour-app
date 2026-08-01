import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import '../widgets/glass_box.dart';

class ChatScreen extends StatefulWidget {
  final String chatRoomId;
  final String receiverName;
  final String adTitle;
  final String adImage;
  final String adKey;
  final String otherUid;
  const ChatScreen({required this.chatRoomId, required this.receiverName, required this.adTitle, required this.adImage, required this.adKey, required this.otherUid, super.key});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}
class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _msg = TextEditingController();
  final String myUid = FirebaseAuth.instance.currentUser?.uid ?? "";

  void _send() async {
    if (_msg.text.trim().isEmpty) return;
    final msgText = _msg.text.trim();
    _msg.clear();
    final timestamp = ServerValue.timestamp;
    
    await FirebaseDatabase.instance.ref("chats/${widget.chatRoomId}").push().set({"sender": myUid, "text": msgText, "time": timestamp});
    
    final myRef = FirebaseDatabase.instance.ref("user_chats/$myUid/${widget.chatRoomId}");
    final otherRef = FirebaseDatabase.instance.ref("user_chats/${widget.otherUid}/${widget.chatRoomId}");
    
    String myName = FirebaseAuth.instance.currentUser?.displayName ?? "User";
    
    Map<String, dynamic> metadataBase = {
      "chatRoomId": widget.chatRoomId,
      "adKey": widget.adKey,
      "adTitle": widget.adTitle,
      "adImage": widget.adImage,
      "lastMessage": msgText,
      "timestamp": timestamp,
    };
    
    Map<String, dynamic> myMetadata = Map.from(metadataBase)..addAll({
      "otherUid": widget.otherUid,
      "otherUserName": widget.receiverName,
    });
    
    Map<String, dynamic> otherMetadata = Map.from(metadataBase)..addAll({
      "otherUid": myUid,
      "otherUserName": myName,
    });
    
    myRef.update(myMetadata);
    otherRef.update(otherMetadata);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        child: Column(children: [
        AppBar(
          title: Text(widget.receiverName, style: const TextStyle(color: Colors.white)),
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white), onPressed: () => Navigator.pop(context)),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
          color: Colors.white.withOpacity(0.05),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  widget.adImage.isNotEmpty ? widget.adImage : "https://via.placeholder.com/50",
                  width: 50, height: 50, fit: BoxFit.cover,
                  errorBuilder: (_,__,___) => Container(width:50, height:50, color: Colors.white10, child: const Icon(Icons.home, color: Color(0xFF00C2B2))),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.adTitle,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        Expanded(child: StreamBuilder(
          stream: FirebaseDatabase.instance.ref("chats/${widget.chatRoomId}").onValue,
          builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
            final rawValue = snapshot.data?.snapshot.value;
            if (rawValue == null) return const Center(child: Text("Start Chatting...", style: TextStyle(color: Colors.white54)));
            Map data = {};
            if (rawValue is List) {
              for (int i = 0; i < rawValue.length; i++) {
                if (rawValue[i] != null) data[i.toString()] = rawValue[i];
              }
            } else if (rawValue is Map) {
              data = rawValue;
            } else {
              return const Center(child: Text("Invalid data format", style: TextStyle(color: Colors.white54)));
            }
            var list = data.entries.toList()..sort((a,b) => (b.value['time'] ?? 0).compareTo(a.value['time'] ?? 0));
            return ListView.builder(reverse: true, itemCount: list.length, itemBuilder: (context, i) {
              bool isMe = list[i].value['sender'] == myUid;
              return Align(
                alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isMe ? const Color(0xFF00C2B2) : Colors.white10,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Text(list[i].value['text'] ?? "", style: const TextStyle(color: Colors.white)),
                ),
              );
            });
          },
        )),
        Padding(padding: const EdgeInsets.all(15), child: Row(children: [
          Expanded(child: GlassBox(padding: 5, child: TextField(controller: _msg, cursorColor: const Color(0xFF00C2B2), style: const TextStyle(color: Colors.white), decoration: const InputDecoration(hintText: "Message...", hintStyle: TextStyle(color: Colors.white54), border: InputBorder.none)))),
          const SizedBox(width: 10),
          FloatingActionButton(onPressed: _send, backgroundColor: const Color(0xFF00C2B2), child: const Icon(Icons.send, color: Colors.white))
        ]))
        ]),
      ),
    );
  }
}
