import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';
import '../models/chat_model.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // --- Users ---

  Stream<UserModel?> getUserStream(String uid) {
    return _firestore.collection('users').doc(uid).snapshots().map((snapshot) {
      if (snapshot.exists) {
        return UserModel.fromMap(snapshot.data()!);
      }
      return null;
    });
  }

  Future<List<UserModel>> searchUsers(String query) async {
    if (query.isEmpty) return [];

    // Prefix search using the searchIndex array we created
    // Actually, arrays contain precise matches.
    // For "starts with" on a string field, we can use:
    // .where('username', isGreaterThanOrEqualTo: query)
    // .where('username', isLessThan: query + 'z')
    // BUT, since we used an array 'searchIndex' in the model, we can use array-contains.
    // However, array-contains only matches exact elements in the array.
    // So 'dav' in ['d', 'da', 'dav', 'davi', 'david'] works.

    String lowerQuery = query.toLowerCase();

    QuerySnapshot snapshot = await _firestore
        .collection('users')
        .where('searchIndex', arrayContains: lowerQuery)
        .limit(10)
        .get();

    return snapshot.docs
        .map((doc) => UserModel.fromMap(doc.data() as Map<String, dynamic>))
        .toList();
  }

  // --- Chats ---

  Stream<List<Chat>> getChatsStream(String currentUserId) {
    return _firestore
        .collection('chats')
        .where('participants', arrayContains: currentUserId)
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) => Chat.fromMap(doc.data())).toList();
        });
  }

  Stream<List<Message>> getMessagesStream(String chatId) {
    return _firestore
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) => Message.fromMap(doc.data()))
              .toList();
        });
  }

  Future<String> createChat(String currentUserId, String otherUserId) async {
    // Check if chat already exists
    // Note: This is a simplified check. Ideally, you store a composite key or query for size=2 participants.
    // For MVP, we'll just create a new one or try to find one. (Finding by array equality is hard in Firestore).

    // Better approach: Generate a deterministic ID if it's 1-on-1: sort(uid1, uid2).join('_')
    List<String> ids = [currentUserId, otherUserId]..sort();
    String chatId = ids.join('_');

    DocumentSnapshot doc = await _firestore
        .collection('chats')
        .doc(chatId)
        .get();

    if (!doc.exists) {
      Chat newChat = Chat(
        chatId: chatId,
        participants: ids,
        lastMessage: '',
        lastMessageType: 'text',
        updatedAt: DateTime.now(),
      );
      await _firestore.collection('chats').doc(chatId).set(newChat.toMap());
    }

    return chatId;
  }

  Future<void> sendMessage(String chatId, Message message) async {
    await _firestore
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .doc(message.messageId)
        .set(message.toMap());

    // Update last message in Chat
    await _firestore.collection('chats').doc(chatId).update({
      'lastMessage': message.type == 'text' ? message.content : '📷 Image',
      'lastMessageType': message.type,
      'updatedAt': Timestamp.fromDate(message.timestamp),
    });
  }
}
