import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../config/app_defaults.dart';

/// Canonical permission keys stored under `admin/{uid}.permissions`.
class AdminPermissions {
  AdminPermissions._();

  static const String allAccess = '*';
  static const String panelView = 'panel.view';
  static const String adminsRead = 'admins.read';
  static const String adminsWrite = 'admins.write';
  static const String adminsToggle = 'admins.toggle';
  static const String adminsDelete = 'admins.delete';
  static const String permissionsManage = 'permissions.manage';
  static const String backendsRead = 'backends.read';
  static const String usersRead = 'users.read';
  static const String matchesRead = 'matches.read';

  /// Ordered list of all Phase 1 permission keys enforced in rules & UI.
  static const List<String> all = [
    allAccess,
    panelView,
    adminsRead,
    adminsWrite,
    adminsToggle,
    adminsDelete,
    permissionsManage,
    backendsRead,
    usersRead,
    matchesRead,
  ];

  static const Map<String, String> labels = {
    allAccess: 'Full Access (*)',
    panelView: 'Open Admin Panel',
    adminsRead: 'View Admin Registry',
    adminsWrite: 'Register & Rename Admins',
    adminsToggle: 'Toggle Active Status',
    adminsDelete: 'Remove Admins',
    permissionsManage: 'Manage Permissions',
    backendsRead: 'View Backend Health',
    usersRead: 'View Users List',
    matchesRead: 'View Recent Matches',
  };

  static const Map<String, List<String>> presets = {
    'Full Access': [allAccess],
    'Admin Manager': [
      panelView,
      adminsRead,
      adminsWrite,
      adminsToggle,
      adminsDelete,
      backendsRead,
    ],
    'Ops': [panelView, backendsRead],
    'Moderator': [panelView, usersRead, matchesRead],
    'Viewer': [panelView, adminsRead, backendsRead, usersRead, matchesRead],
  };
}

enum EmailAuthStatus { success, emailVerificationRequired, error }

class EmailAuthResult {
  final EmailAuthStatus status;
  final String? message;
  final bool emailSent;

  const EmailAuthResult._({
    required this.status,
    this.message,
    this.emailSent = false,
  });

  const EmailAuthResult.success() : this._(status: EmailAuthStatus.success);

  const EmailAuthResult.verificationRequired({
    bool emailSent = false,
    String? message,
  }) : this._(
         status: EmailAuthStatus.emailVerificationRequired,
         emailSent: emailSent,
         message: message,
       );

  const EmailAuthResult.error(String message)
    : this._(status: EmailAuthStatus.error, message: message);
}

class EmailVerificationResult {
  final bool isVerified;
  final String? errorMessage;

  const EmailVerificationResult({required this.isVerified, this.errorMessage});
}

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
  bool get isEmailVerified => _auth.currentUser?.emailVerified ?? false;
  bool get requiresEmailVerification {
    final user = _auth.currentUser;
    if (user == null || user.isAnonymous) return false;
    final usesPasswordProvider = user.providerData.any(
      (provider) => provider.providerId == 'password',
    );
    return usesPasswordProvider && !user.emailVerified;
  }

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Maximum number of recent matches kept per user with full move details.
  /// Older matches are auto-cleaned by the backend (summary kept in `matches/{id}`).
  static const int maxRecentMatches = 10;

  String _friendlyAuthError(FirebaseAuthException e, String fallback) {
    switch (e.code) {
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password.';
      case 'email-already-in-use':
        return 'An account already exists with this email. Try signing in.';
      case 'weak-password':
        return 'Password is too weak. Use at least 6 characters.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'network-request-failed':
        return 'Network error. Check your internet connection and try again.';
      case 'operation-not-allowed':
        return 'Email/password sign-in is not enabled in Firebase Console.';
      default:
        return e.message ?? fallback;
    }
  }

  /// Returns a fresh Firebase ID token for signed-in, verified users, or null.
  Future<String?> getIdToken() async {
    final user = _auth.currentUser;
    if (user == null || user.isAnonymous || requiresEmailVerification) {
      return null;
    }
    try {
      return await user.getIdToken();
    } catch (e) {
      debugPrint('[FirebaseHelper] Get ID Token Error: $e');
      return null;
    }
  }

  /// Sign in with Email and Password (requires verified email before entering app)
  Future<EmailAuthResult> signInWithEmail(String email, String password) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        return const EmailAuthResult.error('Authentication failed.');
      }
      if (requiresEmailVerification) {
        return const EmailAuthResult.verificationRequired(emailSent: false);
      }
      await completeVerifiedEmailSignIn();
      return const EmailAuthResult.success();
    } on FirebaseAuthException catch (e) {
      return EmailAuthResult.error(
        _friendlyAuthError(e, 'Authentication failed.'),
      );
    } catch (e) {
      return EmailAuthResult.error(e.toString());
    }
  }

  /// Sign up with Email and Password and send verification email.
  /// Profile/stats docs in Firestore are initialized after email verification completes.
  Future<EmailAuthResult> signUpWithEmail(
    String email,
    String password,
    String name,
  ) async {
    final cleanName = name.trim();
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        return const EmailAuthResult.error('Registration failed.');
      }

      if (cleanName.isNotEmpty) {
        try {
          await user.updateDisplayName(cleanName);
        } catch (e) {
          debugPrint('[FirebaseHelper] Update Display Name Error: $e');
        }
      }

      final sendError = await sendEmailVerification();
      if (sendError != null) {
        return EmailAuthResult.verificationRequired(
          emailSent: false,
          message:
              'Account created, but we could not send the verification email yet: $sendError',
        );
      }
      return const EmailAuthResult.verificationRequired(emailSent: true);
    } on FirebaseAuthException catch (e) {
      return EmailAuthResult.error(
        _friendlyAuthError(e, 'Registration failed.'),
      );
    } catch (e) {
      return EmailAuthResult.error(e.toString());
    }
  }

  /// Send (or resend) the Firebase verification email to the current user.
  Future<String?> sendEmailVerification() async {
    final user = _auth.currentUser;
    if (user == null || user.isAnonymous) {
      return 'No account is currently signed in.';
    }
    if (user.emailVerified) {
      return null;
    }
    try {
      await user.sendEmailVerification();
      return null;
    } on FirebaseAuthException catch (e) {
      return _friendlyAuthError(e, 'Could not send verification email.');
    } catch (e) {
      return e.toString();
    }
  }

  /// Reloads the current user from Firebase and checks whether email is verified.
  /// When verified, refreshes the ID token and ensures Firestore profile/stats exist.
  Future<EmailVerificationResult> checkEmailVerification() async {
    final user = _auth.currentUser;
    if (user == null || user.isAnonymous) {
      return const EmailVerificationResult(
        isVerified: false,
        errorMessage: 'No account is currently signed in.',
      );
    }
    try {
      await user.reload();
      final refreshedUser = _auth.currentUser;
      if (refreshedUser == null) {
        return const EmailVerificationResult(
          isVerified: false,
          errorMessage: 'Session expired. Please sign in again.',
        );
      }
      if (refreshedUser.emailVerified) {
        await completeVerifiedEmailSignIn();
        return const EmailVerificationResult(isVerified: true);
      }
      return const EmailVerificationResult(isVerified: false);
    } on FirebaseAuthException catch (e) {
      return EmailVerificationResult(
        isVerified: false,
        errorMessage: _friendlyAuthError(
          e,
          'Could not check verification status.',
        ),
      );
    } catch (e) {
      return EmailVerificationResult(
        isVerified: false,
        errorMessage: e.toString(),
      );
    }
  }

  /// Force-refreshes the ID token (so `email_verified` claim updates immediately)
  /// and initializes Firestore profile & stats if the user is new.
  Future<void> completeVerifiedEmailSignIn() async {
    final user = _auth.currentUser;
    if (user == null || user.isAnonymous || requiresEmailVerification) return;
    try {
      await user.getIdToken(true);
    } catch (e) {
      debugPrint('[FirebaseHelper] Refresh ID Token Error: $e');
    }
    await _initializeProfileAndStatsIfNew(
      user.uid,
      displayName: user.displayName,
    );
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
  Future<void> _initializeProfileAndStatsIfNew(
    String uid, {
    String? displayName,
  }) async {
    final userDocRef = _firestore.collection('users').doc(uid);
    final statsDocRef = _firestore.collection('stats').doc(uid);

    final userDoc = await userDocRef.get();

    if (!userDoc.exists) {
      final shortUid = uid.length >= 6 ? uid.substring(0, 6) : uid;
      final authEmail = _auth.currentUser?.email?.trim().toLowerCase() ?? '';
      final immutableUsername = authEmail.isNotEmpty
          ? authEmail
          : 'player_$shortUid'.toLowerCase();
      final trimmedName = displayName?.trim() ?? '';
      final resolvedName = trimmedName.isNotEmpty
          ? trimmedName
          : AppDefaults.playerName;

      // 1. User-Managed Profile Document (`users/{uid}`)
      // `username` is locked to the account email and cannot be changed by the user.
      final userData = {
        'uid': uid,
        'name': resolvedName,
        'username': immutableUsername,
        'nameLower': resolvedName.toLowerCase(),
        'usernameLower': immutableUsername,
        'shortId': _computeShortId(uid),
        'searchPrefixes': _buildSearchPrefixes(
          name: resolvedName,
          username: immutableUsername,
          uid: uid,
        ),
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

  /// Update user-managed profile fields in `users/{uid}` (username/email is immutable).
  Future<bool> updateUserProfile({
    required String uid,
    String? name,
    String? bio,
    String? avatarUrl,
  }) async {
    try {
      final updates = <String, dynamic>{
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (name != null && name.trim().isNotEmpty) {
        final cleanName = name.trim();
        updates['name'] = cleanName;
        updates['nameLower'] = cleanName.toLowerCase();
      }
      if (bio != null) {
        updates['bio'] = bio.trim();
      }
      if (avatarUrl != null) {
        updates['avatarUrl'] = avatarUrl.trim();
      }

      if (updates.containsKey('name')) {
        final existing = await _firestore.collection('users').doc(uid).get();
        final d = existing.data() ?? const {};
        final resolvedName =
            (updates['name'] as String?) ?? (d['name'] as String?) ?? '';
        final resolvedUsername =
            (d['username'] as String?) ??
            _auth.currentUser?.email?.trim().toLowerCase() ??
            '';
        updates['shortId'] = _computeShortId(uid);
        updates['searchPrefixes'] = _buildSearchPrefixes(
          name: resolvedName,
          username: resolvedUsername,
          uid: uid,
        );
      }

      await _firestore.collection('users').doc(uid).update(updates);
      debugPrint('[FirebaseHelper] Updated user profile for $uid');
      return true;
    } catch (e) {
      debugPrint('[FirebaseHelper] Update Profile Error: $e');
      return false;
    }
  }

  static String _computeShortId(String uid) {
    final clean = uid.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toUpperCase();
    if (clean.isEmpty) return '';
    return 'LP-${clean.length >= 8 ? clean.substring(0, 8) : clean}';
  }

  static List<String> _buildSearchPrefixes({
    required String name,
    required String username,
    required String uid,
  }) {
    final out = <String>[];
    final seen = <String>{};
    void addToken(String raw) {
      final t = raw.trim().toLowerCase();
      final maxLen = t.length < 12 ? t.length : 12;
      for (var i = 1; i <= maxLen; i++) {
        final p = t.substring(0, i);
        if (p.isNotEmpty && seen.add(p)) {
          out.add(p);
        }
      }
    }

    for (final word in name.split(RegExp(r'\s+'))) {
      addToken(word);
    }
    addToken(username);
    final shortId = _computeShortId(uid).toLowerCase();
    if (shortId.isNotEmpty) {
      addToken(shortId);
      addToken(shortId.replaceFirst('lp-', ''));
    }
    return out.length > 36 ? out.sublist(0, 36) : out;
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

        final newElo = (currentElo + eloDelta).clamp(0, 3500);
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

  /// Stream user's most recent match reference pointers (capped at [limit], default 10)
  Stream<QuerySnapshot<Map<String, dynamic>>> streamUserMatchRefs(
    String uid, {
    int limit = maxRecentMatches,
  }) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('matches')
        .orderBy('timestamp', descending: true)
        .limit(limit)
        .snapshots();
  }

  /// Fetch a single match summary document from `matches/{matchId}`
  Future<Map<String, dynamic>?> fetchMatchSummary(String matchId) async {
    try {
      final doc = await _firestore.collection('matches').doc(matchId).get();
      if (!doc.exists) return null;
      final data = doc.data();
      if (data == null) return null;
      return {'matchId': doc.id, ...data};
    } catch (e) {
      debugPrint('[FirebaseHelper] Fetch Match Summary Error ($matchId): $e');
      return null;
    }
  }

  /// Resolve a list of `users/{uid}/matches/{matchId}` reference snapshots into
  /// ordered `matches/{matchId}` summary maps (capped at [limit]).
  Future<List<Map<String, dynamic>>> fetchMatchSummariesFromRefs(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> refs, {
    int limit = maxRecentMatches,
  }) async {
    final capped = refs.take(limit).toList();
    if (capped.isEmpty) return const [];

    final futures = capped.map((refDoc) async {
      final refData = refDoc.data();
      final matchId = (refData['matchId'] as String?) ?? refDoc.id;
      final rawRef = refData['matchRef'];
      try {
        final DocumentSnapshot<Map<String, dynamic>> snap;
        if (rawRef is DocumentReference<Map<String, dynamic>>) {
          snap = await rawRef.get();
        } else {
          snap = await _firestore.collection('matches').doc(matchId).get();
        }
        if (!snap.exists || snap.data() == null) return null;
        final data = Map<String, dynamic>.from(snap.data()!);
        data.putIfAbsent('matchId', () => snap.id);
        data['timestamp'] ??= refData['timestamp'];
        return data;
      } catch (e) {
        debugPrint('[FirebaseHelper] Resolve Match Ref Error ($matchId): $e');
        return null;
      }
    });

    final results = await Future.wait(futures);
    return results.whereType<Map<String, dynamic>>().toList();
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

  // ===============================================================
  // Admin Registry (`admin/{uid}`) & Admin Panel Queries
  // ===============================================================

  /// Stream a single admin registry document (`admin/{uid}`)
  Stream<DocumentSnapshot<Map<String, dynamic>>> streamAdminDoc(String uid) {
    return _firestore.collection('admin').doc(uid).snapshots();
  }

  /// Stream whether [uid] is an **active** admin in `admin/{uid}`
  Stream<bool> streamIsActiveAdmin(String uid) {
    return streamAdminDoc(uid).map((doc) {
      if (!doc.exists) return false;
      final data = doc.data();
      return (data?['active'] as bool?) ?? true;
    });
  }

  /// Stream whether [uid] is an active admin (alias for [streamIsActiveAdmin])
  Stream<bool> streamIsAdmin(String uid) => streamIsActiveAdmin(uid);

  /// Parse the `permissions` array safely from an `admin/{uid}` document
  static List<String> extractAdminPermissions(Map<String, dynamic>? data) {
    final raw = data?['permissions'];
    if (raw is List) {
      return raw.whereType<String>().toList();
    }
    return const [];
  }

  /// Check whether an `admin/{uid}` document grants [permission] (requires active == true)
  static bool hasAdminPermission(
    Map<String, dynamic>? data,
    String permission,
  ) {
    if (data == null) return false;
    final isActive = (data['active'] as bool?) ?? true;
    if (!isActive) return false;
    final perms = extractAdminPermissions(data);
    return perms.contains(AdminPermissions.allAccess) ||
        perms.contains(permission);
  }

  /// Stream all registered admins under `admin/{uid}` (no orderBy so empty docs are included)
  Stream<QuerySnapshot<Map<String, dynamic>>> streamAdmins() {
    return _firestore.collection('admin').snapshots();
  }

  /// Register a new admin under `admin/{uid}` with `name`, `active`, and `permissions`
  Future<String?> registerAdmin({
    required String uid,
    required String name,
    bool active = true,
    List<String> permissions = const [],
  }) async {
    final actorUid = currentUserId;
    if (actorUid == null || isAnonymous) {
      return 'Sign in with an admin account first.';
    }
    final cleanUid = uid.trim();
    final cleanName = name.trim();
    if (cleanUid.isEmpty || cleanUid.length > 128) {
      return 'Admin UID must be between 1 and 128 characters.';
    }
    if (cleanName.isNotEmpty && cleanName.length > 80) {
      return 'Admin name must be 80 characters or fewer.';
    }
    if (permissions.length > 30) {
      return 'Maximum 30 permissions allowed.';
    }

    try {
      final docRef = _firestore.collection('admin').doc(cleanUid);
      final existing = await docRef.get();
      if (existing.exists) {
        return 'This UID is already registered as an admin.';
      }
      final payload = <String, dynamic>{
        'active': active,
        'permissions': permissions.toSet().toList(),
      };
      if (cleanName.isNotEmpty) {
        payload['name'] = cleanName;
      }
      await docRef.set(payload);
      return null;
    } on FirebaseException catch (e) {
      return e.message ?? 'Permission denied (${e.code}).';
    } catch (e) {
      return e.toString();
    }
  }

  /// Update only the provided fields on `admin/{uid}` (avoids triggering unintended rule checks)
  Future<String?> updateAdmin({
    required String uid,
    String? name,
    bool? active,
    List<String>? permissions,
  }) async {
    final cleanUid = uid.trim();
    if (cleanUid.isEmpty) {
      return 'Admin UID is required.';
    }
    final updates = <String, dynamic>{};

    if (name != null) {
      final cleanName = name.trim();
      if (cleanName.isEmpty || cleanName.length > 80) {
        return 'Admin name must be between 1 and 80 characters.';
      }
      updates['name'] = cleanName;
    }
    if (active != null) {
      if (!active && cleanUid == currentUserId) {
        return 'You cannot deactivate your own admin account.';
      }
      updates['active'] = active;
    }
    if (permissions != null) {
      if (permissions.length > 30) {
        return 'Maximum 30 permissions allowed.';
      }
      updates['permissions'] = permissions.toSet().toList();
    }

    if (updates.isEmpty) {
      return null;
    }

    try {
      await _firestore.collection('admin').doc(cleanUid).update(updates);
      return null;
    } on FirebaseException catch (e) {
      return e.message ?? 'Permission denied (${e.code}).';
    } catch (e) {
      return e.toString();
    }
  }

  /// Toggle active admin status under `admin/{uid}` (prevents self-deactivation)
  Future<String?> setAdminActive({required String uid, required bool active}) {
    return updateAdmin(uid: uid, active: active);
  }

  /// Remove an admin document from `admin/{uid}` (cannot remove self)
  Future<String?> removeAdmin(String uid) async {
    final cleanUid = uid.trim();
    if (cleanUid == currentUserId) {
      return 'You cannot remove your own admin account.';
    }
    try {
      await _firestore.collection('admin').doc(cleanUid).delete();
      return null;
    } on FirebaseException catch (e) {
      return e.message ?? 'Permission denied (${e.code}).';
    } catch (e) {
      return e.toString();
    }
  }

  /// Stream registered player profiles for the Admin Panel
  Stream<QuerySnapshot<Map<String, dynamic>>> streamAllUsers({int limit = 50}) {
    return _firestore
        .collection('users')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots();
  }

  /// Stream recent matches for the Admin Panel
  Stream<QuerySnapshot<Map<String, dynamic>>> streamRecentMatches({
    int limit = 30,
  }) {
    return _firestore
        .collection('matches')
        .orderBy('timestamp', descending: true)
        .limit(limit)
        .snapshots();
  }
}
