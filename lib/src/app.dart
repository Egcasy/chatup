import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'services/auth_service.dart';
import 'services/firestore_service.dart';
import 'services/webrtc_service.dart';
import 'features/auth/login_screen.dart';
import 'features/home/home_screen.dart';
import 'features/chat/chat_screen.dart';
import 'models/user_model.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;

class ChatUpApp extends StatelessWidget {
  const ChatUpApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AuthService>(create: (_) => AuthService()),
        Provider<FirestoreService>(create: (_) => FirestoreService()),
        Provider<WebRTCService>(create: (_) => WebRTCService()),
        StreamProvider<firebase_auth.User?>(
          create: (context) => context.read<AuthService>().authStateChanges,
          initialData: null,
        ),
      ],
      child: const AppView(),
    );
  }
}

class AppView extends StatelessWidget {
  const AppView({super.key});

  @override
  Widget build(BuildContext context) {
    final GoRouter router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) {
            // Check auth state
            final user = Provider.of<firebase_auth.User?>(context);
            if (user != null) {
              return const HomeScreen();
            } else {
              return const LoginScreen();
            }
          },
        ),
        GoRoute(
          path: '/chat/:chatId',
          builder: (context, state) {
            final chatId = state.pathParameters['chatId']!;
            final otherUserId = state.uri.queryParameters['otherUserId']!;
            return ChatScreen(chatId: chatId, otherUserId: otherUserId);
          },
        ),
      ],
    );

    return MaterialApp.router(
      title: 'ChatUp',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blueAccent),
        useMaterial3: true,
      ),
      routerConfig: router,
    );
  }
}
