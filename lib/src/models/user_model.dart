class UserModel {
  final String uid;
  final String username;
  final String displayName;
  final String? photoURL;
  final String? bio;
  final String onlineStatus; // 'online', 'offline'
  final int? lastSeen; // timestamp
  final List<String> searchIndex; // for prefix search
  final String? publicKey; // for encryption

  UserModel({
    required this.uid,
    required this.username,
    required this.displayName,
    this.photoURL,
    this.bio,
    this.onlineStatus = 'offline',
    this.lastSeen,
    required this.searchIndex,
    this.publicKey,
  });

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'username': username,
      'displayName': displayName,
      'photoURL': photoURL,
      'bio': bio,
      'onlineStatus': onlineStatus,
      'lastSeen': lastSeen,
      'searchIndex': searchIndex,
      'publicKey': publicKey,
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      uid: map['uid'] ?? '',
      username: map['username'] ?? '',
      displayName: map['displayName'] ?? '',
      photoURL: map['photoURL'],
      bio: map['bio'],
      onlineStatus: map['onlineStatus'] ?? 'offline',
      lastSeen: map['lastSeen'],
      searchIndex: List<String>.from(map['searchIndex'] ?? []),
      publicKey: map['publicKey'],
    );
  }
}
