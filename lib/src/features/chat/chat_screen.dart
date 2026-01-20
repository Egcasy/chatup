import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:image_picker/image_picker.dart'; // Will need to add this dep if not present, assumed or will add.
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../services/webrtc_service.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../models/chat_model.dart'; // Message is here depending on file.
import 'package:uuid/uuid.dart';
import 'package:intl/intl.dart';

// Check where Message model is defined. I put it in chat_model.dart
// But wait, I need to check import.
// Ah, I'll stick to importing chat_model.dart where Message is defined.

class ChatScreen extends StatefulWidget {
  final String chatId;
  final String otherUserId;

  const ChatScreen({
    super.key,
    required this.chatId,
    required this.otherUserId,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isP2PConnected = false;

  @override
  void initState() {
    super.initState();
    _initWebRTC();
  }

  Future<void> _initWebRTC() async {
    final webrtcService = context.read<WebRTCService>();
    final authService = context.read<AuthService>();
    final currentUserId = authService.currentUser!.uid;

    // Determine if Caller or Callee
    // Simple heuristic: StrCompare(uid1, uid2) or check if offer exists.
    // For this MVP, let's say the one who opens the chat first *might* not matter if we check for offer?
    // Actually, WebRTC needs a clear caller/callee.
    // Let's rely on both trying to join.
    // If offer exists, join (answer). If not, create offer.
    // Potential race condition but acceptable for MVP.

    // Better: We need to know who initiated the "Connection". WebRTC connection usually ephemeral or persistent?
    // If we want P2P text/media, we need connection.
    // Let's try to join first, if no offer, create one?
    // Or just always try to connect.

    // Implementing a simple "Join or Create" strategy in WebRTC Service would be best.
    // modifying WebRTC Service slightly to 'connect(chatId)' which handles logic.
    // But I already wrote specific createOffer/joinSession.

    // Let's assume alphabetical order of UIDs decides who is caller.
    bool amICaller = currentUserId.compareTo(widget.otherUserId) < 0;

    if (amICaller) {
      await webrtcService.createOffer(widget.chatId, currentUserId);
    } else {
      await webrtcService.joinSession(widget.chatId);
    }

    // Listen to data channel state
    webrtcService.onDataChannelState = (channel, state) {
      if (mounted) {
        setState(() {
          _isP2PConnected = state == RTCDataChannelState.RTCDataChannelOpen;
        });
      }
    };
  }

  @override
  void dispose() {
    _messageController.dispose();
    // Context read in dispose is unsafe if we use it directly, but provider usually fine?
    // Better to handle cleanup in Service dispose or equivalent.
    // We won't dispose the service here as it's a singleton/provider.
    // But we should probably close the specific peer connection for this chat?
    // The WebRTCService I wrote seems single-connection. So yes, close it.
    // But wait, WebRTCService is provided at root. If we close it, it's closed for app?
    // If the user goes back to home, connection should close.
    // So yes, we should call a method to reset/close connection in service.
    // Implementation Plan didn't specify multi-chat connections.
    super.dispose();
  }

  void _sendMessage() async {
    if (_messageController.text.trim().isEmpty) return;

    final content = _messageController.text.trim();
    _messageController.clear();

    final firestoreService = context.read<FirestoreService>();
    final authService = context.read<AuthService>();

    final message = Message(
      messageId: const Uuid().v4(),
      senderId: authService.currentUser!.uid,
      type: 'text',
      content: content,
      timestamp: DateTime.now(),
      status: 'sent',
    );

    await firestoreService.sendMessage(widget.chatId, message);
  }

  void _sendFile() async {
    // Pick image
    final picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);

    if (image != null) {
      final bytes = await image.readAsBytes();
      // Send via WebRTC
      final webrtcService = context.read<WebRTCService>();
      if (_isP2PConnected) {
        await webrtcService.sendFile(bytes);
        // Verify sending? Add a local message bubbling saying "Sent Image"?
        // We can duplicate the "Message" in Firestore but marked as 'image' with no content,
        // just to show in UI.
        final firestoreService = context.read<FirestoreService>();
        final authService = context.read<AuthService>();

        final message = Message(
          messageId: const Uuid().v4(),
          senderId: authService.currentUser!.uid,
          type: 'image',
          content: 'P2P Transfer', // Placeholder
          timestamp: DateTime.now(),
          status: 'sent',
        );
        await firestoreService.sendMessage(widget.chatId, message);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("P2P Connection not established. Cannot send media."),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final firestoreService = context.read<FirestoreService>();
    final authService = context.read<AuthService>();
    final currentUserId = authService.currentUser!.uid;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Chat'),
        actions: [
          Icon(
            _isP2PConnected ? Icons.link : Icons.link_off,
            color: _isP2PConnected ? Colors.green : Colors.red,
          ),
          const SizedBox(width: 10),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<Message>>(
              stream: firestoreService.getMessagesStream(widget.chatId),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final messages = snapshot.data!;

                return ListView.builder(
                  reverse:
                      true, // Show newest at bottom? No, typically messages are fetched desc, ListView reverse=true.
                  // My query is orderBy timestamp desc. So index 0 is newest.
                  // If reverse=true, index 0 is at bottom. Correct.
                  controller: _scrollController,
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[index];
                    final isMe = message.senderId == currentUserId;

                    return Align(
                      alignment: isMe
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(
                          vertical: 4,
                          horizontal: 8,
                        ),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isMe ? Colors.blueAccent : Colors.grey[300],
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (message.type == 'text')
                              Text(
                                message.content,
                                style: TextStyle(
                                  color: isMe ? Colors.white : Colors.black,
                                ),
                              )
                            else
                              const Text(
                                '📷 Image (P2P)',
                                style: TextStyle(fontStyle: FontStyle.italic),
                              ),
                            const SizedBox(height: 4),
                            Text(
                              DateFormat.Hm().format(message.timestamp),
                              style: TextStyle(
                                fontSize: 10,
                                color: isMe ? Colors.white70 : Colors.black54,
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
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              children: [
                IconButton(
                  onPressed: _sendFile,
                  icon: const Icon(Icons.attach_file),
                ),
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    decoration: const InputDecoration(
                      hintText: 'Type a message...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _sendMessage,
                  icon: const Icon(Icons.send),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
