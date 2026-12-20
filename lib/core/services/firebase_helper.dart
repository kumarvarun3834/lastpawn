import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../config/app_defaults.dart';

/// FirebaseHelper service managing Firebase Authentication and Firestore CRUD operations
/// with strict 2-document isolation:
/// 1. `users/{uid}` -> User-Managed Profile (Editable by User)
/// 2. `stats/{uid}` -> Backend-Managed Stats & Elo (100% Read-Only for Client)
class FirebaseHelper {
  static final FirebaseHelper _instance = FirebaseHelper._internal();

  factory FirebaseHelper() => _instance;

  FirebaseHelper._internal();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Auth getters
  User? get currentUser => _auth.currentUser;
  String? get currentUserId => _auth.currentUser?.uid;
  bool get isSignedIn => _auth.currentUser != null;
  bool get isAnonymous => _auth.currentUser?.isAnonymous ?? true;

  /// Sign in with Email and Password
  Future<String?> signInWithEmail(String email, String password) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      if (credential.user != null) {
        await _initializeProfileAndStatsIfNew(credential.user!.uid);
      }
      return null; // Success
    } on FirebaseAuthException catch (e) {
      return e.message ?? 'Authentication failed';
    } catch (e) {
      return e.toString();
    }
  }

  /// Sign up with Email and Password
  Future<String?> signUpWithEmail(
    String email,
    String password,
    String name,
  ) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user != null) {
        await _initializeProfileAndStatsIfNew(user.uid);
        await updateUserProfile(uid: user.uid, name: name);
      }
      return null; // Success
    } on FirebaseAuthException catch (e) {
      return e.message ?? 'Registration failed';
    } catch (e) {
      return e.toString();
    }
  }

  /// Sign out current user
  Future<void> signOut() async {
    await _auth.signOut();
  }

  /// Sign in with Google Account (supports Web via Popup & Redirect Fallback)
  Future<String?> signInWithGoogle() async {
    try {
      if (kIsWeb) {
        final GoogleAuthProvider googleProvider = GoogleAuthProvider();
        try {
          final userCredential = await _auth.signInWithPopup(googleProvider);
          final user = userCredential.user;
          if (user != null) {
            await _initializeProfileAndStatsIfNew(user.uid);
            if (user.displayName != null && user.displayName!.isNotEmpty) {
              await updateUserProfile(uid: user.uid, name: user.displayName);
            }
          }
          return null; // Success
        } on FirebaseAuthException catch (e) {
          debugPrint(
            '[FirebaseHelper] Web Popup Auth Exception: ${e.code} - ${e.message}',
          );
          if (e.code == 'popup-closed-by-user' ||
              e.code == 'popup-blocked' ||
              e.code == 'unauthorized-domain') {
            try {
              await _auth.signInWithRedirect(googleProvider);
              return null;
            } catch (redErr) {
              debugPrint('[FirebaseHelper] Redirect Auth Error: $redErr');
            }
          }
          return e.message ?? 'Google Sign-In failed';
        }
      }

      final GoogleSignIn googleSignIn = GoogleSignIn();
      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();

      if (googleUser == null) {
        return 'Google sign in cancelled';
      }

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCredential = await _auth.signInWithCredential(credential);
      final user = userCredential.user;
      if (user != null) {
        await _initializeProfileAndStatsIfNew(user.uid);
        if (googleUser.displayName != null &&
            googleUser.displayName!.isNotEmpty) {
          await updateUserProfile(uid: user.uid, name: googleUser.displayName);
        }
      }
      return null; // Success
    } on FirebaseAuthException catch (e) {
      return e.message ?? 'Google Sign-In failed';
    } catch (e) {
      return e.toString();
    }
  }

  /// Ensure user is authenticated (signs in anonymously as guest if not logged in)
  Future<User?> ensureAuthenticated() async {
    try {
      if (_auth.currentUser != null) {
        return _auth.currentUser;
      }
      final userCredential = await _auth.signInAnonymously();
      final user = userCredential.user;
      if (user != null) {
        await _initializeProfileAndStatsIfNew(user.uid);
      }
      debugPrint('[FirebaseHelper] Anonymous Auth Success: ${user?.uid}');
      return user;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'admin-restricted-operation') {
        debugPrint(
          '[FirebaseHelper] Anonymous Auth is disabled in Firebase Console. Enable it under Authentication -> Sign-in method -> Anonymous.',
        );
      } else {
        debugPrint('[FirebaseHelper] Auth Exception: ${e.code} - ${e.message}');
      }
      return null;
    } catch (e) {
      debugPrint('[FirebaseHelper] Auth Error: $e');
      return null;
    }
  }

  /// Initialize user profile in `users/{uid}` and isolated stats in `stats/{uid}` if new
  Future<void> _initializeProfileAndStatsIfNew(String uid) async {
    final userDocRef = _firestore.collection('users').doc(uid);
    final statsDocRef = _firestore.collection('stats').doc(uid);

    final userDoc = await userDocRef.get();

    if (!userDoc.exists) {
      final shortUid = uid.length >= 6 ? uid.substring(0, 6) : uid;

      // 1. User-Managed Profile Document (`users/{uid}`)
      final userData = {
        'uid': uid,
        'name': AppDefaults.playerName,
        'username': 'player_$shortUid',
        'bio': '',
        'avatarUrl': '',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      await userDocRef.set(userData);

      // 2. Isolated Backend-Managed Stats Document (`stats/{uid}`)
      final statsData = {
        'uid': uid,
        'elo': AppDefaults.playerElo,
        'rank': AppDefaults.playerRank,
        'totalMatches': AppDefaults.totalMatches,
        'wins': AppDefaults.totalWins,
        'losses': AppDefaults.totalLosses,
        'winRate': AppDefaults.winRate,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      await statsDocRef.set(statsData);

      debugPrint(
        '[FirebaseHelper] Initialized profile & isolated stats for $uid',
      );
    }
  }

  /// Check if a username is available
  Future<bool> isUsernameAvailable(String username, String currentUid) async {
    try {
      final query = await _firestore
          .collection('users')
          .where('username', isEqualTo: username.toLowerCase().trim())
          .limit(1)
          .get();

      if (query.docs.isEmpty) return true;
      return query.docs.first.id == currentUid;
    } catch (e) {
      debugPrint('[FirebaseHelper] Check Username Error: $e');
      return false;
    }
  }

  /// Update user-managed profile fields in `users/{uid}`
  Future<bool> updateUserProfile({
    required String uid,
    String? name,
    String? username,
    String? bio,
    String? avatarUrl,
  }) async {
    try {
      final updates = <String, dynamic>{
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (name != null && name.trim().isNotEmpty) {
        updates['name'] = name.trim();
      }
      if (username != null && username.trim().isNotEmpty) {
        final cleanUsername = username.trim().toLowerCase();
        final available = await isUsernameAvailable(cleanUsername, uid);
        if (!available) {
          debugPrint(
            '[FirebaseHelper] Username $cleanUsername is already taken',
          );
          return false;
        }
        updates['username'] = cleanUsername;
      }
      if (bio != null) {
        updates['bio'] = bio.trim();
      }
      if (avatarUrl != null) {
        updates['avatarUrl'] = avatarUrl.trim();
      }

      await _firestore.collection('users').doc(uid).update(updates);
      debugPrint('[FirebaseHelper] Updated user profile for $uid');
      return true;
    } catch (e) {
      debugPrint('[FirebaseHelper] Update Profile Error: $e');
      return false;
    }
  }

  /// Stream user profile document (`users/{uid}`)
  Stream<DocumentSnapshot<Map<String, dynamic>>> streamUserProfile(String uid) {
    return _firestore.collection('users').doc(uid).snapshots();
  }

  /// Stream isolated stats document (`stats/{uid}`)
  Stream<DocumentSnapshot<Map<String, dynamic>>> streamUserStats(String uid) {
    return _firestore.collection('stats').doc(uid).snapshots();
  }

  /// Fetch user profile snapshot
  Future<Map<String, dynamic>?> getUserProfile(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      return doc.data();
    } catch (e) {
      debugPrint('[FirebaseHelper] Get Profile Error: $e');
      return null;
    }
  }

  /// Fetch user stats snapshot
  Future<Map<String, dynamic>?> getUserStats(String uid) async {
    try {
      final doc = await _firestore.collection('stats').doc(uid).get();
      return doc.data();
    } catch (e) {
      debugPrint('[FirebaseHelper] Get Stats Error: $e');
      return null;
    }
  }

  /// Update isolated player stats in `stats/{uid}` after a match (Backend/Admin SDK Only)
  Future<void> updatePlayerStatsAfterMatch({
    required String uid,
    required bool isWin,
    required bool isDraw,
    required int eloDelta,
  }) async {
    if (isAnonymous) {
      debugPrint('[FirebaseHelper] Anonymous guest users cannot update stats.');
      return;
    }
    try {
      final statsDocRef = _firestore.collection('stats').doc(uid);
      await _firestore.runTransaction((transaction) async {
        final snapshot = await transaction.get(statsDocRef);
        if (!snapshot.exists) return;

        final data = snapshot.data()!;
        final int currentElo =
            (data['elo'] as num?)?.toInt() ?? AppDefaults.playerElo;
        final int currentMatches = (data['totalMatches'] as num?)?.toInt() ?? 0;
        final int currentWins = (data['wins'] as num?)?.toInt() ?? 0;
        final int currentLosses = (data['losses'] as num?)?.toInt() ?? 0;

        final newElo = (currentElo + eloDelta).clamp(400, 3500);
        final newMatches = currentMatches + 1;
        final newWins = isWin ? currentWins + 1 : currentWins;
        final newLosses = (!isWin && !isDraw)
            ? currentLosses + 1
            : currentLosses;
        final double winRatePercentage = newMatches > 0
            ? (newWins / newMatches) * 100
            : 0.0;
        final String newWinRate = '${winRatePercentage.toStringAsFixed(1)}%';

        String newRank = 'UNRANKED';
        if (newElo >= 2400) {
          newRank = 'GRANDMASTER';
        } else if (newElo >= 2000) {
          newRank = 'MASTER';
        } else if (newElo >= 1600) {
          newRank = 'DIAMOND';
        } else if (newElo >= 1400) {
          newRank = 'GOLD II';
        } else if (newElo >= 1200) {
          newRank = 'SILVER I';
        }

        transaction.update(statsDocRef, {
          'elo': newElo,
          'rank': newRank,
          'totalMatches': newMatches,
          'wins': newWins,
          'losses': newLosses,
          'winRate': newWinRate,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
      debugPrint('[FirebaseHelper] Isolated stats updated for $uid');
    } catch (e) {
      debugPrint('[FirebaseHelper] Update Stats Error: $e');
    }
  }

  /// Save Normalized Match Record:
  /// 1. `matches/{matchId}`: Stores result summary & moves subcollection
  /// 2. `users/{uid}/matches/{matchId}`: Stores ONLY a reference pointer (NO DUPLICATE DATA!)
  Future<void> saveMatchRecord({
    required String whiteUid,
    required String blackUid,
    required String whitePlayerName,
    required String blackPlayerName,
    required String winner, // 'white', 'black', 'draw'
    required String
    reason, // 'checkmate', 'resignation', 'timeout', 'stalemate'
    required String timeControl,
    required String finalFen,
    required String pgn,
    required List<Map<String, dynamic>> moves,
  }) async {
    if (isAnonymous) {
      debugPrint(
        '[FirebaseHelper] Anonymous guest users cannot save match records to storage.',
      );
      return;
    }
    try {
      final matchDocRef = _firestore.collection('matches').doc();
      final String matchId = matchDocRef.id;

      // 1. Store global match summary in matches/{matchId}
      final matchSummary = {
        'matchId': matchId,
        'whiteUid': whiteUid,
        'blackUid': blackUid,
        'whitePlayer': whitePlayerName,
        'blackPlayer': blackPlayerName,
        'winner': winner,
        'reason': reason,
        'timeControl': timeControl,
        'finalFen': finalFen,
        'pgn': pgn,
        'totalMoves': moves.length,
        'timestamp': FieldValue.serverTimestamp(),
      };
      await matchDocRef.set(matchSummary);

      // Store user moves in matches/{matchId}/moves sub-collection
      if (moves.isNotEmpty) {
        final batch = _firestore.batch();
        for (int i = 0; i < moves.length; i++) {
          final moveRef = matchDocRef.collection('moves').doc('${i + 1}');
          batch.set(moveRef, {
            'moveNumber': i + 1,
            ...moves[i],
            'timestamp': FieldValue.serverTimestamp(),
          });
        }
        await batch.commit();
      }

      // 2. Store ONLY a reference pointer in users/{uid}/matches/{matchId} (NO DUPLICATE DATA)
      final refData = {
        'matchId': matchId,
        'matchRef': matchDocRef,
        'timestamp': FieldValue.serverTimestamp(),
      };

      if (whiteUid.isNotEmpty) {
        await _firestore
            .collection('users')
            .doc(whiteUid)
            .collection('matches')
            .doc(matchId)
            .set(refData);
      }

      if (blackUid.isNotEmpty && blackUid != whiteUid) {
        await _firestore
            .collection('users')
            .doc(blackUid)
            .collection('matches')
            .doc(matchId)
            .set(refData);
      }

      debugPrint('[FirebaseHelper] Saved non-duplicate match ref: $matchId');
    } catch (e) {
      debugPrint('[FirebaseHelper] Save Match Error: $e');
    }
  }

  /// Stream user's match reference pointers and resolve summaries
  Stream<QuerySnapshot<Map<String, dynamic>>> streamUserMatchRefs(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('matches')
        .orderBy('timestamp', descending: true)
        .limit(20)
        .snapshots();
  }

  /// Stream global top leaderboard by ordering `stats` collection by `elo`
  Stream<QuerySnapshot<Map<String, dynamic>>> streamLeaderboard({
    int limit = 20,
  }) {
    return _firestore
        .collection('stats')
        .orderBy('elo', descending: true)
        .limit(limit)
        .snapshots();
  }
}
