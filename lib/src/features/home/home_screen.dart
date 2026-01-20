import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../models/user_model.dart';
import '../../models/chat_model.dart';
import 'package:intl/intl.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<UserModel> _searchResults = [];
  bool _isSearching = false;

  void _onSearchChanged(String query) async {
    if (query.isEmpty) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
      return;
    }

    setState(() {
      _isSearching = true;
    });

    final firestoreService = context.read<FirestoreService>();
    final results = await firestoreService.searchUsers(query);

    setState(() {
      _searchResults = results;
    });
  }

  Future<void> _startChat(UserModel otherUser) async {
    final firestoreService = context.read<FirestoreService>();
    final authService = context.read<AuthService>();
    final currentUser = authService.currentUser!;

    String chatId = await firestoreService.createChat(
      currentUser.uid,
      otherUser.uid,
    );

    if (mounted) {
      context.push('/chat/$chatId?otherUserId=${otherUser.uid}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final authService = context.read<AuthService>();
    final firestoreService = context.read<FirestoreService>();
    final currentUser = authService.currentUser;

    if (currentUser == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('ChatUp'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => authService.signOut(),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                labelText: 'Search Users',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onChanged: _onSearchChanged,
            ),
          ),
          Expanded(
            child: _isSearching
                ? _buildSearchResults()
                : _buildChatList(firestoreService, currentUser.uid),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchResults() {
    if (_searchResults.isEmpty) {
      return const Center(child: Text('No users found'));
    }
    return ListView.builder(
      itemCount: _searchResults.length,
      itemBuilder: (context, index) {
        final user = _searchResults[index];
        return ListTile(
          leading: CircleAvatar(child: Text(user.username[0].toUpperCase())),
          title: Text(user.displayName),
          subtitle: Text(user.username),
          onTap: () => _startChat(user),
        );
      },
    );
  }

  Widget _buildChatList(
    FirestoreService firestoreService,
    String currentUserId,
  ) {
    return StreamBuilder<List<Chat>>(
      stream: firestoreService.getChatsStream(currentUserId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final chats = snapshot.data!;
        if (chats.isEmpty) {
          return const Center(child: Text('No active chats'));
        }

        return ListView.builder(
          itemCount: chats.length,
          itemBuilder: (context, index) {
            final chat = chats[index];
            // Find other participant ID
            final otherUserId = chat.participants.firstWhere(
              (id) => id != currentUserId,
            );

            return StreamBuilder<UserModel?>(
              stream: firestoreService.getUserStream(otherUserId),
              builder: (context, userSnapshot) {
                if (!userSnapshot.hasData) return const SizedBox.shrink();
                final otherUser = userSnapshot.data!;

                return ListTile(
                  leading: CircleAvatar(
                    child: Text(otherUser.username[0].toUpperCase()),
                  ),
                  title: Text(otherUser.displayName),
                  subtitle: Text(
                    chat.lastMessageType == 'text'
                        ? chat.lastMessage
                        : (chat.lastMessageType == 'image'
                              ? '📷 Image'
                              : '📁 File'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Text(DateFormat.Hm().format(chat.updatedAt)),
                  onTap: () {
                    context.push(
                      '/chat/${chat.chatId}?otherUserId=$otherUserId',
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}
