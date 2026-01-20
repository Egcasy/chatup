import 'dart:convert';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

typedef OnDataChannelMessage =
    void Function(RTCDataChannel channel, RTCDataChannelMessage message);
typedef OnDataChannelState =
    void Function(RTCDataChannel channel, RTCDataChannelState state);

class WebRTCService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  RTCPeerConnection? _peerConnection;
  RTCDataChannel? _dataChannel;

  OnDataChannelMessage? onDataChannelMessage;
  OnDataChannelState? onDataChannelState;

  final Map<String, dynamic> _configuration = {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
    ],
  };

  // Initialize Peer Connection
  Future<void> initConnection() async {
    _peerConnection = await createPeerConnection(_configuration);

    _peerConnection!.onIceCandidate = (RTCIceCandidate candidate) {
      // Handle ICE candidate (we need to know who we are talking to to send this)
      // For this architecture, we will handle this inside the signaling methods
    };

    _peerConnection!.onDataChannel = (RTCDataChannel channel) {
      _setupDataChannel(channel);
    };
  }

  void _setupDataChannel(RTCDataChannel channel) {
    _dataChannel = channel;
    _dataChannel!.onMessage = (RTCDataChannelMessage message) {
      if (onDataChannelMessage != null) {
        onDataChannelMessage!(channel, message);
      }
    };
    _dataChannel!.onDataChannelState = (RTCDataChannelState state) {
      if (onDataChannelState != null) {
        onDataChannelState!(channel, state);
      }
    };
  }

  // Determine chat room ID for signaling
  String _getSignalingId(String chatId) => chatId; // Simple mapping

  // Start Call (Offer)
  Future<void> createOffer(String chatId, String currentUserId) async {
    if (_peerConnection == null) await initConnection();

    // Create Data Channel (Caller must create it)
    RTCDataChannelInit dataChannelDict = RTCDataChannelInit()
      ..id = 1
      ..ordered = true;
    RTCDataChannel channel = await _peerConnection!.createDataChannel(
      'chatup_media',
      dataChannelDict,
    );
    _setupDataChannel(channel);

    RTCSessionDescription description = await _peerConnection!.createOffer();
    await _peerConnection!.setLocalDescription(description);

    // Save Offer to Firestore
    Map<String, dynamic> roomWithOffer = {
      'offer': {'sdp': description.sdp, 'type': description.type},
      'callerId': currentUserId,
    };

    await _firestore
        .collection('chats')
        .doc(chatId)
        .collection('signaling')
        .doc('room')
        .set(roomWithOffer);

    // Listen for Answer
    _firestore
        .collection('chats')
        .doc(chatId)
        .collection('signaling')
        .doc('room')
        .snapshots()
        .listen((snapshot) async {
          if (snapshot.exists) {
            Map<String, dynamic> data = snapshot.data() as Map<String, dynamic>;
            if (data.containsKey('answer') &&
                _peerConnection!.signalingState !=
                    RTCSignalingState.RTCSignalingStateStable) {
              var answer = RTCSessionDescription(
                data['answer']['sdp'],
                data['answer']['type'],
              );
              await _peerConnection!.setRemoteDescription(answer);
            }
          }
        });

    // Send ICE Candidates
    _peerConnection!.onIceCandidate = (RTCIceCandidate candidate) {
      _firestore
          .collection('chats')
          .doc(chatId)
          .collection('signaling')
          .doc('room')
          .collection('callerCandidates')
          .add({
            'candidate': candidate.candidate,
            'sdpMid': candidate.sdpMid,
            'sdpMLineIndex': candidate.sdpMLineIndex,
          });
    };

    // Listen for Callee Candidates
    _firestore
        .collection('chats')
        .doc(chatId)
        .collection('signaling')
        .doc('room')
        .collection('calleeCandidates')
        .snapshots()
        .listen((snapshot) {
          snapshot.docChanges.forEach((change) {
            if (change.type == DocumentChangeType.added) {
              Map<String, dynamic> data =
                  change.doc.data() as Map<String, dynamic>;
              _peerConnection!.addCandidate(
                RTCIceCandidate(
                  data['candidate'],
                  data['sdpMid'],
                  data['sdpMLineIndex'],
                ),
              );
            }
          });
        });
  }

  // Answer Call
  Future<void> joinSession(String chatId) async {
    if (_peerConnection == null) await initConnection();

    DocumentSnapshot roomSnapshot = await _firestore
        .collection('chats')
        .doc(chatId)
        .collection('signaling')
        .doc('room')
        .get();

    if (roomSnapshot.exists) {
      Map<String, dynamic> data = roomSnapshot.data() as Map<String, dynamic>;
      if (data.containsKey('offer')) {
        var offer = RTCSessionDescription(
          data['offer']['sdp'],
          data['offer']['type'],
        );
        await _peerConnection!.setRemoteDescription(offer);

        var answer = await _peerConnection!.createAnswer();
        await _peerConnection!.setLocalDescription(answer);

        await _firestore
            .collection('chats')
            .doc(chatId)
            .collection('signaling')
            .doc('room')
            .update({
              'answer': {'type': answer.type, 'sdp': answer.sdp},
            });

        // Send ICE Candidates
        _peerConnection!.onIceCandidate = (RTCIceCandidate candidate) {
          _firestore
              .collection('chats')
              .doc(chatId)
              .collection('signaling')
              .doc('room')
              .collection('calleeCandidates')
              .add({
                'candidate': candidate.candidate,
                'sdpMid': candidate.sdpMid,
                'sdpMLineIndex': candidate.sdpMLineIndex,
              });
        };

        // Listen for Caller Candidates
        _firestore
            .collection('chats')
            .doc(chatId)
            .collection('signaling')
            .doc('room')
            .collection('callerCandidates')
            .snapshots()
            .listen((snapshot) {
              snapshot.docChanges.forEach((change) {
                if (change.type == DocumentChangeType.added) {
                  Map<String, dynamic> data =
                      change.doc.data() as Map<String, dynamic>;
                  _peerConnection!.addCandidate(
                    RTCIceCandidate(
                      data['candidate'],
                      data['sdpMid'],
                      data['sdpMLineIndex'],
                    ),
                  );
                }
              });
            });
      }
    }
  }

  Future<void> sendFile(List<int> bytes) async {
    // Splitting large files would be necessary here for reliable transfer
    // For MVP, sending as one chunk if small, or look into chunking.
    // Max message size is 16KB for safe transfer, up to 256KB depending on browser/implementation.
    // We will assume small images for now.

    if (_dataChannel != null &&
        _dataChannel!.state == RTCDataChannelState.RTCDataChannelOpen) {
      // Ideally send metadata first then binary
      _dataChannel!.send(
        RTCDataChannelMessage.fromBinary(base64Encode(bytes) as dynamic),
      ); // Actually binary
      // _dataChannel!.send(RTCDataChannelMessage.fromBinary(Uint8List.fromList(bytes)));
    }
  }

  void dispose() {
    _dataChannel?.close();
    _peerConnection?.close();
  }
}
