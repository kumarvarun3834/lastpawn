import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/engine/chess_board.dart';
import '../../../../core/engine/models/board_square.dart';
import '../../../../core/engine/models/chess_move.dart';
import '../../../../core/engine/models/game_status.dart';
import '../../../../core/engine/models/piece.dart';
import '../../../../core/services/firebase_helper.dart';
import '../../../../core/services/friends_service.dart';
import '../../../../core/services/presence_heartbeat_service.dart';
import '../../../../core/services/pvp_socket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/game_view_template_widget.dart';
import '../../auth/widgets/auth_prompt_dialog.dart';
import '../../bot/bot_roster_screen.dart';
import '../../bot/bot_screen.dart';
import '../local/widgets/pawn_promotion_dialog.dart';
import 'widgets/unified_side_roll_overlay.dart';

class OnlinePvPScreen extends StatefulWidget {
  final int initialTimeSeconds;
  final PieceColor? preferredColor;
  final bool isRated;
  final bool autoStartSearch;

  // Pre-matched entry params (used when accepting a friend invite or resuming)
  final String? initialRoomId;
  final String? initialPlayerToken;
  final PieceColor? initialAssignedColor;
  final Map<String, dynamic>? initialRollPayload;
  final Map<String, dynamic>? initialRoomData;

  const OnlinePvPScreen({
    super.key,
    this.initialTimeSeconds = 600,
    this.preferredColor,
    this.isRated = true,
    this.autoStartSearch = false,
    this.initialRoomId,
    this.initialPlayerToken,
    this.initialAssignedColor,
    this.initialRollPayload,
    this.initialRoomData,
  });

  @override
  State<OnlinePvPScreen> createState() => _OnlinePvPScreenState();
}

class _OnlinePvPScreenState extends State<OnlinePvPScreen> {
  static const List<(String, int)> _timePresets = [
    ('1+0', 60),
    ('3+2', 180),
    ('5+0', 300),
    ('10+0', 600),
    ('15+10', 900),
    ('Untimed', 0),
  ];

  final PvPSocketService _socketService = PvPSocketService();
  final FriendsService _friendsService = FriendsService();
  final PresenceHeartbeatService _presenceService = PresenceHeartbeatService();
  final TextEditingController _joinCodeController = TextEditingController();
  final TextEditingController _nameController = TextEditingController(
    text: 'Player',
  );

  late ChessBoard board;
  BoardSquare? selectedSquare;
  List<ChessMove> legalMovesForSelected = [];

  // Premove queue (executed automatically on player's turn with 0s clock cost)
  BoardSquare? _premoveFrom;
  BoardSquare? _premoveTo;
  PieceType? _premovePromotion;

  // Identity
  String _myUid = '';
  String _myShortId = '';
  String _myUsername = '';
  int _myElo = 1200;

  // Loadout State
  late String _selectedTimeControl;
  late bool _isRated;
  bool _isWakingServer = false;
  bool _isSearchingRandom = false;
  int _searchElapsedSeconds = 0;
  Timer? _searchPingTimer;
  Timer? _searchClockTimer;

  // QR Lobby State
  bool _isCreatingQr = false;
  String? _qrJoinUrl;
  int? _qrExpiresAtMs;
  Timer? _qrCountdownTimer;

  // Room & Match State
  String? roomId;
  String? _playerToken;
  PieceColor? myColor;
  String opponentName = 'Opponent';
  String opponentUid = '';
  bool isInLobby = true;
  bool isWaitingForOpponent = false;
  bool _isRollingSide = false;
  Map<String, dynamic>? _activeRollPayload;
  bool _friendRequestSentForMatch = false;
  bool _drawOfferPending = false;
  bool _rematchOfferPending = false;
  bool _rematchRequestedByMe = false;

  // Timers
  late int whiteTimeSeconds;
  late int blackTimeSeconds;
  bool _isUntimed = false;
  Timer? gameTimer;
  bool isGameActive = false;
  String? _serverEndMessage;
  int _viewingMoveIndex = -1;
  bool _hideGameOverOverlay = false;

  // Online friends strip
  List<FriendEntry> _friends = const [];
  Map<String, dynamic> _friendsPresence = const {};
  StreamSubscription? _friendsSub;
  Timer? _friendsPresenceTimer;

  final List<StreamSubscription> _subscriptions = [];

  @override
  void initState() {
    super.initState();
    board = ChessBoard();
    _isRated = widget.isRated;
    _selectedTimeControl = _presetForSeconds(widget.initialTimeSeconds);
    _isUntimed = widget.initialTimeSeconds <= 0;
    whiteTimeSeconds = widget.initialTimeSeconds;
    blackTimeSeconds = widget.initialTimeSeconds;

    _loadIdentityAndPrewarm();
    _socketService.connect();
    _listenToEvents();

    // If opened straight from an accepted invite / match found payload
    if (widget.initialRoomId != null && widget.initialPlayerToken != null) {
      _enterMatchedRoom(
        roomId: widget.initialRoomId!,
        playerToken: widget.initialPlayerToken!,
        assignedColor: widget.initialAssignedColor,
        rollPayload: widget.initialRollPayload,
        roomData: widget.initialRoomData,
      );
      _socketService.attachRoom(
        roomId: widget.initialRoomId!,
        playerToken: widget.initialPlayerToken!,
      );
    } else if (widget.autoStartSearch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && isInLobby && !_isSearchingRandom) {
          _startRandomSearch();
        }
      });
    }
  }

  String _presetForSeconds(int secs) {
    if (secs <= 0) return 'Untimed';
    if (secs <= 60) return '1+0';
    if (secs <= 180) return '3+2';
    if (secs <= 300) return '5+0';
    if (secs <= 600) return '10+0';
    return '15+10';
  }

  Future<void> _loadIdentityAndPrewarm() async {
    final uid = FirebaseHelper().currentUserId ?? '';
    setState(() {
      _myUid = uid;
      _myShortId = computeShortId(uid);
      _isWakingServer = !_presenceService.isServerAwake;
    });

    if (uid.isNotEmpty && !FirebaseHelper().isAnonymous) {
      final profile = await FirebaseHelper().getUserProfile(uid);
      if (mounted && profile != null) {
        setState(() {
          _nameController.text =
              (profile['name'] as String?)?.trim().isNotEmpty == true
              ? profile['name'] as String
              : 'Player';
          _myUsername = (profile['username'] as String?) ?? '';
          final elo = (profile['elo'] as num?)?.toInt();
          if (elo != null && elo > 0) _myElo = elo;
        });
      }
      _friendsSub = _friendsService.streamFriends(uid).listen((list) {
        if (!mounted) return;
        setState(() => _friends = list);
        _refreshFriendsPresence();
      });
      _friendsPresenceTimer = Timer.periodic(
        const Duration(seconds: 25),
        (_) => _refreshFriendsPresence(),
      );
    }

    if (!_presenceService.isServerAwake) {
      await _presenceService.prewarmRender();
      if (mounted) {
        setState(() => _isWakingServer = false);
      }
    }
  }

  Future<void> _refreshFriendsPresence() async {
    if (_friends.isEmpty) return;
    final map = await _friendsService.fetchPresenceBatch(
      _friends.map((f) => f.uid).toList(),
    );
    if (mounted) {
      setState(() => _friendsPresence = map);
    }
  }

  void _listenToEvents() {
    _subscriptions.add(
      _socketService.onRoomCreated.listen((data) {
        if (!mounted) return;
        setState(() {
          roomId = data['roomId'] as String?;
          _playerToken = data['playerToken'] as String?;
          _qrJoinUrl = data['joinUrl'] as String?;
          final r = data['room'];
          if (r is Map) {
            _qrExpiresAtMs = (r['qrExpiresAtMs'] as num?)?.toInt();
          }
          isWaitingForOpponent = true;
        });
        _startQrCountdown();
      }),
    );

    _subscriptions.add(
      _socketService.onPlayerToken.listen((data) {
        if (!mounted) return;
        final rid = data['roomId'] as String?;
        if (roomId == null || rid == roomId) {
          _playerToken = data['playerToken'] as String? ?? _playerToken;
          final c = data['assignedColor'] as String?;
          if (c == 'W') myColor = PieceColor.white;
          if (c == 'B') myColor = PieceColor.black;
        }
      }),
    );

    _subscriptions.add(
      _socketService.onRoomJoined.listen((data) {
        if (!mounted) return;
        final c = data['assignedColor'] as String?;
        setState(() {
          roomId = data['roomId'] as String?;
          _playerToken = data['playerToken'] as String? ?? _playerToken;
          if (c == 'W') myColor = PieceColor.white;
          if (c == 'B') myColor = PieceColor.black;
          opponentName = (data['opponentName'] as String?) ?? 'Opponent';
        });
      }),
    );

    _subscriptions.add(
      _socketService.onRoomAttached.listen((data) {
        if (!mounted) return;
        final c = data['assignedColor'] as String?;
        final r = data['room'];
        setState(() {
          if (c == 'W') myColor = PieceColor.white;
          if (c == 'B') myColor = PieceColor.black;
          if (r is Map) {
            _applyRoomMetadata(Map<String, dynamic>.from(r));
          }
        });
      }),
    );

    _subscriptions.add(
      _socketService.onMatchFound.listen((data) {
        if (!mounted) return;
        final rid = data['roomId'] as String?;
        if (rid == null) return;
        if (!isInLobby && roomId == rid) return;
        // Only auto-enter if we are waiting in lobby, searching, or it's our room
        if (!isInLobby && !_isSearchingRandom && !isWaitingForOpponent) return;

        final cStr = data['assignedColor'] as String?;
        PieceColor? color;
        if (cStr == 'W') {
          color = PieceColor.white;
        } else if (cStr == 'B') {
          color = PieceColor.black;
        }
        final roomMap = data['room'] is Map
            ? Map<String, dynamic>.from(data['room'] as Map)
            : null;
        final rollMap = roomMap?['roll'] is Map
            ? Map<String, dynamic>.from(roomMap!['roll'] as Map)
            : (data['roll'] is Map
                  ? Map<String, dynamic>.from(data['roll'] as Map)
                  : null);

        _stopRandomSearch(cancelServer: false);
        _enterMatchedRoom(
          roomId: rid,
          playerToken: (data['playerToken'] as String?) ?? _playerToken ?? '',
          assignedColor: color,
          rollPayload: rollMap,
          roomData: roomMap,
        );
      }),
    );

    _subscriptions.add(
      _socketService.onSideRoll.listen((data) {
        if (!mounted) return;
        final rid = data['roomId'] as String?;
        if (roomId != null && rid != null && rid != roomId) return;
        _triggerSideRoll(data);
      }),
    );

    _subscriptions.add(
      _socketService.onMatchStarted.listen((data) {
        if (!mounted) return;
        final rid = data['roomId'] as String?;
        if (rid != null) roomId = rid;
        _stopRandomSearch(cancelServer: false);

        final wUid = (data['whiteUid'] as String?) ?? '';
        final bUid = (data['blackUid'] as String?) ?? '';
        if (_myUid.isNotEmpty) {
          if (wUid == _myUid) {
            myColor = PieceColor.white;
          } else if (bUid == _myUid) {
            myColor = PieceColor.black;
          }
        }
        myColor ??= PieceColor.white;

        setState(() {
          isInLobby = false;
          isWaitingForOpponent = false;
          _serverEndMessage = null;
          _friendRequestSentForMatch = false;
          _rematchOfferPending = false;
          _rematchRequestedByMe = false;
          _drawOfferPending = false;
          _hideGameOverOverlay = false;
          _viewingMoveIndex = -1;
          _isUntimed = data['isUntimed'] == true;
          final wMs = (data['whiteTimeMs'] as num?)?.toInt();
          final bMs = (data['blackTimeMs'] as num?)?.toInt();
          if (wMs != null) whiteTimeSeconds = (wMs / 1000).ceil();
          if (bMs != null) blackTimeSeconds = (bMs / 1000).ceil();
          if (myColor == PieceColor.white) {
            opponentName = (data['blackPlayer'] as String?) ?? 'Black Player';
            opponentUid = bUid;
          } else {
            opponentName = (data['whitePlayer'] as String?) ?? 'White Player';
            opponentUid = wUid;
          }
          final roll = data['roll'];
          if (roll is Map && !_isRollingSide && !isGameActive) {
            _activeRollPayload = Map<String, dynamic>.from(roll);
            _isRollingSide = true;
          }
          if (board.moveHistory.isEmpty) {
            board = ChessBoard();
          }
          selectedSquare = null;
          legalMovesForSelected = [];
          _clearPremove();
          isGameActive = !_isRollingSide;
        });
        _presenceService.setStatus('in_game', roomId: roomId);
        if (!_isRollingSide) _startTimer();
      }),
    );

    _subscriptions.add(
      _socketService.onMoveRelayed.listen((data) {
        if (!mounted) return;
        final fen = data['fen'];
        final uci = data['uci'];
        final san = data['san'];
        final wMs = (data['whiteTimeMs'] as num?)?.toInt();
        final bMs = (data['blackTimeMs'] as num?)?.toInt();

        setState(() {
          if (wMs != null) whiteTimeSeconds = (wMs / 1000).ceil();
          if (bMs != null) blackTimeSeconds = (bMs / 1000).ceil();
          _drawOfferPending = false;
        });

        if (fen is String) {
          final currentKey = board.toFen().trim().split(' ').take(2).join(' ');
          final incomingKey = fen.trim().split(' ').take(2).join(' ');
          if (currentKey == incomingKey) return;
          setState(() {
            final applied =
                uci is String &&
                board.makeMoveFromUci(
                  uci,
                  sanOverride: san is String ? san : null,
                );
            if (!applied) {
              board.loadFen(fen);
            }
            selectedSquare = null;
            legalMovesForSelected = [];
          });
          _tryExecutePremove();
        }
      }),
    );

    _subscriptions.add(
      _socketService.onInvalidMove.listen((data) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(data['message'] ?? 'Invalid move rejected by server'),
            backgroundColor: Colors.redAccent,
          ),
        );
        if (roomId != null) _socketService.resyncState(roomId: roomId!);
      }),
    );

    _subscriptions.add(
      _socketService.onStateResynced.listen((data) {
        if (!mounted) return;
        final fen = data['fen'];
        setState(() {
          if (fen is String) board.loadFen(fen);
          _applyRoomMetadata(data);
        });
        _tryExecutePremove();
      }),
    );

    _subscriptions.add(
      _socketService.onDrawOffered.listen((_) {
        if (!mounted) return;
        setState(() => _drawOfferPending = true);
        _showDrawOfferDialog();
      }),
    );

    _subscriptions.add(
      _socketService.onDrawDeclined.listen((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Draw offer declined.')));
      }),
    );

    _subscriptions.add(
      _socketService.onRematchOffered.listen((_) {
        if (!mounted) return;
        setState(() => _rematchOfferPending = true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Opponent offered a rematch!'),
            backgroundColor: AppColors.gold,
          ),
        );
      }),
    );

    _subscriptions.add(
      _socketService.onMatchEnded.listen((data) {
        if (!mounted) return;
        gameTimer?.cancel();
        final finalFen = data['finalFen'];
        if (finalFen is String) {
          final currentKey = board.toFen().trim().split(' ').take(2).join(' ');
          final incomingKey = finalFen.trim().split(' ').take(2).join(' ');
          if (currentKey != incomingKey) {
            board.loadFen(finalFen);
          }
        }
        final winner = data['winner'];
        final reason = (data['reason'] as String?) ?? '';
        final myCode = myColor == PieceColor.white ? 'W' : 'B';
        final suffix = switch (reason) {
          'resignation' => ' (Resignation)',
          'timeout' => ' (Time Out)',
          'abandonment' => ' (Disconnected)',
          'draw_agreement' => ' (Agreed Draw)',
          _ => '',
        };
        final message = winner == myCode
            ? 'Victory! You Won$suffix'
            : (winner == null ? 'Draw$suffix' : 'Defeat$suffix');

        setState(() {
          isGameActive = false;
          _serverEndMessage = message;
          _hideGameOverOverlay = false;
          selectedSquare = null;
          legalMovesForSelected = [];
          _clearPremove();
        });
        _presenceService.setStatus('online');
      }),
    );

    _subscriptions.add(
      _socketService.onOpponentDisconnected.listen((data) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Opponent disconnected — 30s grace period...'),
            backgroundColor: AppColors.warning,
          ),
        );
      }),
    );

    _subscriptions.add(
      _socketService.onOpponentReconnected.listen((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Opponent reconnected!'),
            backgroundColor: AppColors.success,
          ),
        );
      }),
    );

    _subscriptions.add(
      _socketService.onError.listen((data) {
        if (!mounted) return;
        final code = data['code'] as String?;
        if (code == 'CONNECT_ERROR') return; // Handled silently by retry status
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(data['message'] ?? 'An error occurred'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }),
    );
  }

  void _applyRoomMetadata(Map<String, dynamic> r) {
    final wUid = (r['whiteUid'] as String?) ?? '';
    final bUid = (r['blackUid'] as String?) ?? '';
    if (_myUid.isNotEmpty) {
      if (wUid == _myUid) {
        myColor = PieceColor.white;
      } else if (bUid == _myUid) {
        myColor = PieceColor.black;
      }
    }
    if (myColor == PieceColor.white) {
      opponentName = (r['blackName'] as String?) ?? opponentName;
      opponentUid = bUid;
    } else if (myColor == PieceColor.black) {
      opponentName = (r['whiteName'] as String?) ?? opponentName;
      opponentUid = wUid;
    }
    _isUntimed = r['isUntimed'] == true;
    final wMs = (r['whiteTimeMs'] as num?)?.toInt();
    final bMs = (r['blackTimeMs'] as num?)?.toInt();
    if (wMs != null) whiteTimeSeconds = (wMs / 1000).ceil();
    if (bMs != null) blackTimeSeconds = (bMs / 1000).ceil();
  }

  void _enterMatchedRoom({
    required String roomId,
    required String playerToken,
    PieceColor? assignedColor,
    Map<String, dynamic>? rollPayload,
    Map<String, dynamic>? roomData,
  }) {
    _qrCountdownTimer?.cancel();
    setState(() {
      this.roomId = roomId;
      _playerToken = playerToken.isNotEmpty ? playerToken : _playerToken;
      if (assignedColor != null) myColor = assignedColor;
      if (roomData != null) _applyRoomMetadata(roomData);
      board = ChessBoard();
      selectedSquare = null;
      legalMovesForSelected = [];
      _clearPremove();
      isInLobby = false;
      isWaitingForOpponent = false;
      _serverEndMessage = null;
      _hideGameOverOverlay = false;
      _friendRequestSentForMatch = false;
      _rematchOfferPending = false;
      _rematchRequestedByMe = false;
      final bool awaitingRoll =
          rollPayload != null || roomData?['status'] == 'SIDE_ROLL';
      if (awaitingRoll) {
        _activeRollPayload = rollPayload;
        _isRollingSide = true;
        isGameActive = false;
      } else {
        isGameActive = true;
      }
    });
    _presenceService.setStatus('in_game', roomId: roomId);
    if (_playerToken != null && _playerToken!.isNotEmpty) {
      _socketService.attachRoom(roomId: roomId, playerToken: _playerToken!);
    }
    if (!_isRollingSide) _startTimer();
  }

  void _triggerSideRoll(Map<String, dynamic> rollData) {
    final wUid = (rollData['whiteUid'] as String?) ?? '';
    final bUid = (rollData['blackUid'] as String?) ?? '';
    if (_myUid.isNotEmpty) {
      if (wUid == _myUid) {
        myColor = PieceColor.white;
      } else if (bUid == _myUid) {
        myColor = PieceColor.black;
      }
    }
    myColor ??= PieceColor.white;

    setState(() {
      isInLobby = false;
      isWaitingForOpponent = false;
      board = ChessBoard();
      selectedSquare = null;
      legalMovesForSelected = [];
      _clearPremove();
      _activeRollPayload = rollData;
      _isRollingSide = true;
      isGameActive = false;
      _serverEndMessage = null;
      opponentName = myColor == PieceColor.white
          ? ((rollData['blackName'] as String?) ?? 'Black')
          : ((rollData['whiteName'] as String?) ?? 'White');
      opponentUid = myColor == PieceColor.white ? bUid : wUid;
    });
  }

  void _onSideRollComplete() {
    if (!mounted) return;
    setState(() {
      _isRollingSide = false;
      _activeRollPayload = null;
      isGameActive = true;
    });
    _startTimer();
  }

  void _startTimer() {
    gameTimer?.cancel();
    if (_isUntimed) return;

    gameTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!isGameActive || _isRollingSide) return;
      // Don't tick until White completes the opening move
      if (board.moveHistory.isEmpty) return;
      setState(() {
        if (board.currentTurn == PieceColor.white) {
          if (whiteTimeSeconds > 0) whiteTimeSeconds--;
          if (whiteTimeSeconds == 0 && roomId != null) {
            _socketService.claimTimeout(roomId: roomId!);
          }
        } else {
          if (blackTimeSeconds > 0) blackTimeSeconds--;
          if (blackTimeSeconds == 0 && roomId != null) {
            _socketService.claimTimeout(roomId: roomId!);
          }
        }
      });
    });
  }

  void _startQrCountdown() {
    _qrCountdownTimer?.cancel();
    _qrCountdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_qrExpiresAtMs != null &&
          DateTime.now().millisecondsSinceEpoch >= _qrExpiresAtMs!) {
        _qrCountdownTimer?.cancel();
        _socketService.clearActiveRoom();
        setState(() {
          isWaitingForOpponent = false;
          _qrJoinUrl = null;
          roomId = null;
        });
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('QR lobby expired.')));
      } else {
        setState(() {});
      }
    });
  }

  Future<void> _startRandomSearch() async {
    if (FirebaseHelper().isAnonymous) {
      AuthPromptDialog.show(context, 'Online Random Matchmaking');
      return;
    }
    setState(() {
      _isSearchingRandom = true;
      _searchElapsedSeconds = 0;
    });
    _presenceService.setStatus('searching');

    _searchClockTimer?.cancel();
    _searchClockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _isSearchingRandom) {
        setState(() => _searchElapsedSeconds++);
      }
    });

    await _sendSearchPing();
    _searchPingTimer?.cancel();
    _searchPingTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (_isSearchingRandom) unawaited(_sendSearchPing());
    });
  }

  Future<void> _sendSearchPing() async {
    final res = await _friendsService.pingMatchmaking(
      timeControl: _selectedTimeControl,
      isRated: _isRated,
      displayName: _nameController.text.trim(),
      socketId: _socketService.socketId,
    );
    if (!mounted || !_isSearchingRandom) return;
    if (res['status'] == 'MATCH_FOUND' && res['roomId'] is String) {
      final c = res['assignedColor'] as String?;
      final roomMap = res['room'] is Map
          ? Map<String, dynamic>.from(res['room'] as Map)
          : null;
      final rollMap = res['roll'] is Map
          ? Map<String, dynamic>.from(res['roll'] as Map)
          : null;
      _stopRandomSearch(cancelServer: false);
      _enterMatchedRoom(
        roomId: res['roomId'] as String,
        playerToken: (res['playerToken'] as String?) ?? '',
        assignedColor: c == 'W'
            ? PieceColor.white
            : (c == 'B' ? PieceColor.black : null),
        rollPayload: rollMap,
        roomData: roomMap,
      );
    } else if (res['error'] != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['error'].toString()),
          backgroundColor: Colors.redAccent,
        ),
      );
      _stopRandomSearch(cancelServer: false);
    }
  }

  void _stopRandomSearch({bool cancelServer = true}) {
    _searchPingTimer?.cancel();
    _searchClockTimer?.cancel();
    if (_isSearchingRandom && cancelServer) {
      unawaited(_friendsService.cancelMatchmaking());
      _presenceService.setStatus('online');
    }
    if (mounted) {
      setState(() {
        _isSearchingRandom = false;
        _searchElapsedSeconds = 0;
      });
    }
  }

  Future<void> _createQrLobby() async {
    if (FirebaseHelper().isAnonymous) {
      AuthPromptDialog.show(context, 'QR Match Lobby');
      return;
    }
    setState(() => _isCreatingQr = true);
    final res = await _friendsService.createQrRoom(
      timeControl: _selectedTimeControl,
      displayName: _nameController.text.trim(),
      isRated: _isRated,
      socketId: _socketService.socketId,
    );
    if (!mounted) return;
    setState(() => _isCreatingQr = false);
    if (res['roomId'] is String) {
      setState(() {
        roomId = res['roomId'] as String;
        _playerToken = res['playerToken'] as String?;
        _qrJoinUrl = res['joinUrl'] as String?;
        _qrExpiresAtMs = (res['expiresAtMs'] as num?)?.toInt();
        isWaitingForOpponent = true;
      });
      _startQrCountdown();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            (res['message'] ?? res['error'] ?? 'Could not create QR room')
                .toString(),
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _joinByCodeOrQrLink(String rawInput) async {
    final text = rawInput.trim();
    if (text.isEmpty) return;
    final idToken = await FirebaseHelper().getIdToken();

    // Parse full QR challenge URL: https://lastpawn.web.app/join/PAWN-123456?t=TOKEN
    final uri = Uri.tryParse(text);
    if (uri != null && uri.pathSegments.length >= 2) {
      if (uri.pathSegments[0] == 'join') {
        final code = uri.pathSegments[1].toUpperCase();
        final joinToken = uri.queryParameters['t'];
        _socketService.joinRoom(
          roomCode: code,
          displayName: _nameController.text.trim(),
          idToken: idToken,
          joinToken: joinToken,
        );
        return;
      }
      if (uri.pathSegments[0] == 'u') {
        final targetUid = uri.pathSegments[1];
        await _sendInviteToFriend(targetUid, 'Player');
        return;
      }
    }

    // Fallback raw room code (PAWN-123456)
    _socketService.joinRoom(
      roomCode: text.toUpperCase(),
      displayName: _nameController.text.trim(),
      idToken: idToken,
    );
  }

  Future<void> _sendInviteToFriend(String uid, String name) async {
    if (FirebaseHelper().isAnonymous) {
      AuthPromptDialog.show(context, 'Challenge Friends');
      return;
    }
    final res = await _friendsService.sendMatchInvite(
      toUid: uid,
      timeControl: _selectedTimeControl,
      isRated: _isRated,
      socketId: _socketService.socketId,
    );
    if (!mounted) return;
    if (res['roomId'] is String) {
      setState(() {
        roomId = res['roomId'] as String;
        _playerToken = res['playerToken'] as String?;
        isWaitingForOpponent = true;
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Match invite sent to $name!')));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            (res['message'] ?? res['error'] ?? 'Could not send invite')
                .toString(),
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _addOpponentAsFriend() async {
    if (opponentUid.isEmpty || _friendRequestSentForMatch) return;
    if (FirebaseHelper().isAnonymous) {
      AuthPromptDialog.show(context, 'Add Friends');
      return;
    }
    final res = await _friendsService.sendFriendRequest(
      opponentUid,
      source: 'match',
    );
    if (!mounted) return;
    if (res['status'] == 'PENDING' || res['status'] == 'ACCEPTED') {
      setState(() => _friendRequestSentForMatch = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res['status'] == 'ACCEPTED'
                ? 'You are now friends with $opponentName!'
                : 'Friend request sent to $opponentName!',
          ),
          backgroundColor: AppColors.success,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            (res['message'] ?? res['error'] ?? 'Failed').toString(),
          ),
        ),
      );
    }
  }

  void _confirmResign() {
    if (roomId == null || !isGameActive) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceCard,
        title: const Text(
          'Resign Match?',
          style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'Your opponent will be awarded the win.',
          style: TextStyle(color: AppColors.ivoryMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () {
              Navigator.pop(ctx);
              _socketService.resignRoom(roomId: roomId!);
            },
            child: const Text('Resign', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showDrawOfferDialog() {
    if (!mounted || !_drawOfferPending || roomId == null) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceCard,
        title: const Text(
          'Draw Offer',
          style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.bold),
        ),
        content: Text(
          '$opponentName offered a draw.',
          style: const TextStyle(color: AppColors.ivoryMuted),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              setState(() => _drawOfferPending = false);
              _socketService.respondDraw(roomId: roomId!, accepted: false);
            },
            child: const Text('Decline'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.gold,
              foregroundColor: Colors.black,
            ),
            onPressed: () {
              Navigator.pop(ctx);
              setState(() => _drawOfferPending = false);
              _socketService.respondDraw(roomId: roomId!, accepted: true);
            },
            child: const Text('Accept Draw'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _stopRandomSearch(cancelServer: true);
    _socketService.clearActiveRoom();
    _qrCountdownTimer?.cancel();
    _friendsPresenceTimer?.cancel();
    _friendsSub?.cancel();
    gameTimer?.cancel();
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _joinCodeController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _onStepBack() {
    if (board.moveHistory.isEmpty) return;
    setState(() {
      if (_viewingMoveIndex == -1) {
        _viewingMoveIndex = board.moveHistory.length - 2;
      } else if (_viewingMoveIndex > 0) {
        _viewingMoveIndex--;
      }
      selectedSquare = null;
      legalMovesForSelected = [];
    });
  }

  void _onStepForward() {
    if (_viewingMoveIndex == -1) return;
    setState(() {
      if (_viewingMoveIndex < board.moveHistory.length - 1) {
        _viewingMoveIndex++;
      } else {
        _viewingMoveIndex = -1;
      }
      selectedSquare = null;
      legalMovesForSelected = [];
    });
  }

  void _onJumpToLive() {
    setState(() {
      _viewingMoveIndex = -1;
      selectedSquare = null;
      legalMovesForSelected = [];
    });
  }

  void _onSelectMoveIndex(int index) {
    setState(() {
      _viewingMoveIndex = index >= board.moveHistory.length - 1 ? -1 : index;
      selectedSquare = null;
      legalMovesForSelected = [];
    });
  }

  void _clearPremove() {
    _premoveFrom = null;
    _premoveTo = null;
    _premovePromotion = null;
  }

  bool _isPseudoPremoveTarget(Piece piece, BoardSquare from, BoardSquare to) {
    if (from == to) return false;
    final dr = to.rank - from.rank;
    final df = (to.file - from.file).abs();
    final adr = dr.abs();

    switch (piece.type) {
      case PieceType.pawn:
        final dir = piece.color == PieceColor.white ? -1 : 1;
        final startRank = piece.color == PieceColor.white ? 6 : 1;
        if (df == 0 && dr == dir) return true;
        if (df == 0 && from.rank == startRank && dr == dir * 2) return true;
        if (df == 1 && dr == dir) return true;
        return false;
      case PieceType.knight:
        return (adr == 2 && df == 1) || (adr == 1 && df == 2);
      case PieceType.bishop:
        return adr == df;
      case PieceType.rook:
        return dr == 0 || df == 0;
      case PieceType.queen:
        return dr == 0 || df == 0 || adr == df;
      case PieceType.king:
        return (adr <= 1 && df <= 1) || (dr == 0 && df == 2);
    }
  }

  void _tryExecutePremove() {
    if (!mounted ||
        !isGameActive ||
        _isRollingSide ||
        myColor == null ||
        board.currentTurn != myColor ||
        _premoveFrom == null ||
        _premoveTo == null) {
      return;
    }

    final from = _premoveFrom!;
    final to = _premoveTo!;
    final promo = _premovePromotion;
    _clearPremove();

    final legalMoves = board
        .getLegalMoves(from)
        .where((m) => m.to == to)
        .toList();
    if (legalMoves.isEmpty) {
      setState(() {});
      return;
    }

    final ChessMove move = promo != null
        ? legalMoves.firstWhere(
            (m) => m.promotion == promo,
            orElse: () => legalMoves.first,
          )
        : legalMoves.first;

    final san = move.san;
    board.makeMove(move);

    if (roomId != null) {
      _socketService.sendMove(
        roomId: roomId!,
        san: san,
        uci: move.toUci(),
        fen: board.toFen(),
        isPremove: true,
      );
    }

    setState(() {
      selectedSquare = null;
      legalMovesForSelected = [];
      _viewingMoveIndex = -1;
    });
  }

  void _onSquareTapped(BoardSquare square) async {
    if (!isGameActive || _isRollingSide || myColor == null) return;
    if (_viewingMoveIndex != -1) return;

    final pieceAtSquare = board.getPiece(square);

    // During opponent's turn, allow storing/clearing a premove
    if (board.currentTurn != myColor) {
      if (selectedSquare != null) {
        final selectedPiece = board.getPiece(selectedSquare!);
        if (square == selectedSquare) {
          setState(() {
            selectedSquare = null;
            legalMovesForSelected = [];
            _clearPremove();
          });
          return;
        }
        if (selectedPiece != null &&
            selectedPiece.color == myColor &&
            _isPseudoPremoveTarget(selectedPiece, selectedSquare!, square)) {
          PieceType? promo;
          final bool isPromoRank =
              selectedPiece.type == PieceType.pawn &&
              ((myColor == PieceColor.white && square.rank == 0) ||
                  (myColor == PieceColor.black && square.rank == 7));
          if (isPromoRank) {
            promo = await PawnPromotionDialog.show(context, myColor!);
            if (!mounted || promo == null) return;
          }
          setState(() {
            _premoveFrom = selectedSquare;
            _premoveTo = square;
            _premovePromotion = promo;
            selectedSquare = null;
            legalMovesForSelected = [];
          });
          return;
        }
      }

      if (pieceAtSquare != null && pieceAtSquare.color == myColor) {
        setState(() {
          selectedSquare = square;
          legalMovesForSelected = [];
        });
      } else {
        setState(() {
          selectedSquare = null;
          legalMovesForSelected = [];
          _clearPremove();
        });
      }
      return;
    }

    if (selectedSquare != null) {
      final matchingMoves = legalMovesForSelected
          .where((m) => m.to == square)
          .toList();

      if (matchingMoves.isNotEmpty) {
        ChessMove move = matchingMoves.first;
        if (matchingMoves.length > 1 || move.promotion != null) {
          final selectedType = await PawnPromotionDialog.show(
            context,
            myColor ?? PieceColor.white,
          );
          if (selectedType == null) return;
          move = matchingMoves.firstWhere(
            (m) => m.promotion == selectedType,
            orElse: () => matchingMoves.first,
          );
        }

        final san = move.san;
        board.makeMove(move);

        if (roomId != null) {
          _socketService.sendMove(
            roomId: roomId!,
            san: san,
            uci: move.toUci(),
            fen: board.toFen(),
          );
        }

        setState(() {
          selectedSquare = null;
          legalMovesForSelected = [];
          _clearPremove();
        });
        return;
      }
    }

    if (pieceAtSquare != null && pieceAtSquare.color == myColor) {
      setState(() {
        selectedSquare = square;
        legalMovesForSelected = board.getLegalMoves(square);
      });
    } else {
      setState(() {
        selectedSquare = null;
        legalMovesForSelected = [];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isInLobby) {
      return _buildLobby(context);
    }

    final bool isFlipped = myColor == PieceColor.black;
    final GameStatus status = board.getGameStatus();
    final bool isGameOver =
        !_isRollingSide && (!isGameActive || status != GameStatus.active);
    final bool opponentWon =
        status == GameStatus.checkmate && board.currentTurn == myColor;
    final bool playerWon =
        status == GameStatus.checkmate && board.currentTurn != myColor;

    // During SIDE_ROLL, display an empty board behind the unified roll overlay!
    final ChessBoard displayBoard = _isRollingSide ? ChessBoard.empty() : board;
    final activeBoard = _viewingMoveIndex == -1
        ? displayBoard
        : displayBoard.getBoardAtMoveIndex(_viewingMoveIndex);

    final String myLabel = myColor == PieceColor.white
        ? '${_nameController.text.trim().isEmpty ? 'You' : _nameController.text.trim()} (White)'
        : '${_nameController.text.trim().isEmpty ? 'You' : _nameController.text.trim()} (Black)';
    final String oppShort = computeShortId(opponentUid);
    final String oppLabel = oppShort.isNotEmpty
        ? '$opponentName • $oppShort'
        : opponentName;

    final gameTemplate = GameViewTemplateWidget(
      board: displayBoard,
      selectedSquare: selectedSquare,
      legalMovesForSelected: legalMovesForSelected,
      isFlipped: isFlipped,
      activeMoveIndex: _viewingMoveIndex,
      premoveFromSquare: _premoveFrom,
      premoveToSquare: _premoveTo,
      draggableColor: myColor,
      playerColor: myColor,
      allowPremove: isGameActive && !_isRollingSide && myColor != null,
      topPlayerName: oppLabel,
      bottomPlayerName: _myShortId.isNotEmpty
          ? '$myLabel • $_myShortId'
          : myLabel,
      topTimeSeconds: isFlipped ? whiteTimeSeconds : blackTimeSeconds,
      bottomTimeSeconds: isFlipped ? blackTimeSeconds : whiteTimeSeconds,
      isUntimed: _isUntimed,
      topIsActive:
          !_isRollingSide &&
          activeBoard.currentTurn ==
              (isFlipped ? PieceColor.white : PieceColor.black),
      bottomIsActive:
          !_isRollingSide &&
          activeBoard.currentTurn ==
              (isFlipped ? PieceColor.black : PieceColor.white),
      topCapturedPieces: isFlipped
          ? activeBoard.capturedWhitePieces
          : activeBoard.capturedBlackPieces,
      bottomCapturedPieces: isFlipped
          ? activeBoard.capturedBlackPieces
          : activeBoard.capturedWhitePieces,
      topIsWinner: opponentWon,
      topIsLoser: playerWon,
      bottomIsWinner: playerWon,
      bottomIsLoser: opponentWon,
      isGameOver: isGameOver,
      gameOverTitle:
          _serverEndMessage ??
          (playerWon
              ? 'Victory! You Won'
              : (opponentWon ? 'Defeat! Opponent Won' : 'Draw')),
      hideGameOverOverlay: _hideGameOverOverlay,
      onSquareTapped: _onSquareTapped,
      onSelectMove: _onSelectMoveIndex,
      onStepBack: _onStepBack,
      onStepForward: _onStepForward,
      onJumpToLive: _onJumpToLive,
      onResetBoard: () {
        if (roomId != null) {
          if (_rematchOfferPending) {
            _socketService.acceptRematch(roomId: roomId!);
          } else {
            _socketService.offerRematch(roomId: roomId!);
            setState(() => _rematchRequestedByMe = true);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Rematch offer sent!')),
            );
          }
        } else {
          Navigator.pop(context);
        }
      },
      onToggleGameOverOverlay: () {
        setState(() => _hideGameOverOverlay = !_hideGameOverOverlay);
      },
      onBackToHome: () => Navigator.of(context).popUntil((r) => r.isFirst),
    );

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 46,
        title: Text(
          roomId != null ? 'PVP • $roomId' : 'ONLINE PVP',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: AppColors.gold,
            letterSpacing: 1.2,
          ),
        ),
        backgroundColor: AppColors.surfaceDark,
        iconTheme: const IconThemeData(color: AppColors.gold, size: 20),
        actions: [
          if (opponentUid.isNotEmpty && !_friendRequestSentForMatch)
            IconButton(
              iconSize: 20,
              icon: const Icon(Icons.person_add_alt_1, color: AppColors.gold),
              tooltip: 'Add Opponent as Friend',
              onPressed: _addOpponentAsFriend,
            ),
          if (isGameActive && !_isRollingSide) ...[
            IconButton(
              iconSize: 19,
              icon: const Icon(Icons.handshake_outlined, color: AppColors.gold),
              tooltip: 'Offer Draw',
              onPressed: () {
                if (roomId != null) {
                  _socketService.offerDraw(roomId: roomId!);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Draw offer sent.')),
                  );
                }
              },
            ),
            IconButton(
              iconSize: 20,
              icon: const Icon(Icons.flag, color: Colors.redAccent),
              tooltip: 'Resign Match',
              onPressed: _confirmResign,
            ),
          ],
        ],
      ),
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                if (isGameOver) _buildPostMatchBar(),
                Expanded(child: gameTemplate),
              ],
            ),
            if (_isRollingSide && _activeRollPayload != null && myColor != null)
              Positioned.fill(
                child: UnifiedSideRollOverlay(
                  rollPayload: _activeRollPayload!,
                  myColor: myColor!,
                  onComplete: _onSideRollComplete,
                ),
              )
            else if (_isRollingSide)
              Positioned.fill(
                child: Container(
                  color: Colors.black.withAlpha(185),
                  alignment: Alignment.center,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 22,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceDark,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.gold, width: 1.5),
                    ),
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 34,
                          height: 34,
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            color: AppColors.gold,
                          ),
                        ),
                        SizedBox(height: 14),
                        Text(
                          'ROLLING FOR SIDES...',
                          style: TextStyle(
                            color: AppColors.gold,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPostMatchBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: AppColors.surfaceDark,
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        alignment: WrapAlignment.center,
        children: [
          if (opponentUid.isNotEmpty)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: _friendRequestSentForMatch
                    ? AppColors.success
                    : AppColors.gold,
                side: BorderSide(
                  color: _friendRequestSentForMatch
                      ? AppColors.success
                      : AppColors.gold,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
              ),
              icon: Icon(
                _friendRequestSentForMatch
                    ? Icons.check
                    : Icons.person_add_alt_1,
                size: 16,
              ),
              label: Text(
                _friendRequestSentForMatch ? 'Request Sent' : 'Add Friend',
                style: const TextStyle(fontSize: 12),
              ),
              onPressed: _friendRequestSentForMatch
                  ? null
                  : _addOpponentAsFriend,
            ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.gold,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            ),
            icon: const Icon(Icons.replay, size: 16),
            label: Text(
              _rematchOfferPending
                  ? 'Accept Rematch'
                  : (_rematchRequestedByMe ? 'Waiting...' : 'Rematch'),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
            onPressed: _rematchRequestedByMe
                ? null
                : () {
                    if (roomId == null) return;
                    if (_rematchOfferPending) {
                      _socketService.acceptRematch(roomId: roomId!);
                    } else {
                      _socketService.offerRematch(roomId: roomId!);
                      setState(() => _rematchRequestedByMe = true);
                    }
                  },
          ),
        ],
      ),
    );
  }

  Widget _buildLobby(BuildContext context) {
    final qrRemainingSec = _qrExpiresAtMs != null
        ? ((_qrExpiresAtMs! - DateTime.now().millisecondsSinceEpoch) / 1000)
              .ceil()
              .clamp(0, 120)
        : 0;

    final onlineFriends = _friends.where((f) {
      final p = _friendsPresence[f.uid];
      final st = p is Map ? (p['status'] as String?) : null;
      return st == 'online' || st == 'searching';
    }).toList();

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 46,
        title: const Text(
          'ONLINE PVP',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: AppColors.gold,
            letterSpacing: 1.4,
          ),
        ),
        backgroundColor: AppColors.surfaceDark,
        iconTheme: const IconThemeData(color: AppColors.gold, size: 20),
        actions: [
          ListenableBuilder(
            listenable: _presenceService,
            builder: (context, _) => Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceCard,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.gold.withAlpha(70)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _isWakingServer
                              ? AppColors.warning
                              : AppColors.success,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _isWakingServer
                            ? 'Waking server...'
                            : '${_presenceService.onlineUsers} online • ${_presenceService.searchingUsers} searching',
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppColors.ivoryMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: _isSearchingRandom
                ? _buildSearchingPanel(context)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Identity Header Card
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceCard,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppColors.gold.withAlpha(55),
                          ),
                        ),
                        child: Row(
                          children: [
                            const CircleAvatar(
                              radius: 22,
                              backgroundColor: AppColors.surfaceDark,
                              child: Icon(Icons.person, color: AppColors.gold),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _nameController.text.trim().isEmpty
                                        ? 'Player'
                                        : _nameController.text.trim(),
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                  Text(
                                    [
                                      if (_myUsername.isNotEmpty)
                                        _myUsername.contains('@')
                                            ? _myUsername
                                            : '@$_myUsername',
                                      if (_myShortId.isNotEmpty) _myShortId,
                                    ].join(' • '),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.ivoryMuted,
                                      fontFamily: 'monospace',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (_myUid.isNotEmpty)
                              IconButton(
                                tooltip: 'Copy UUID',
                                icon: const Icon(
                                  Icons.copy,
                                  size: 18,
                                  color: AppColors.gold,
                                ),
                                onPressed: () {
                                  Clipboard.setData(
                                    ClipboardData(text: _myUid),
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('UUID copied!'),
                                    ),
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Time Control Loadout
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceCard,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppColors.gold.withAlpha(45),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Text(
                                  'LOADOUT',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.gold,
                                    letterSpacing: 1.4,
                                  ),
                                ),
                                const Spacer(),
                                const Text(
                                  'Rated',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.ivoryMuted,
                                  ),
                                ),
                                Switch(
                                  value: _isRated,
                                  activeThumbColor: AppColors.gold,
                                  onChanged: _isSearchingRandom
                                      ? null
                                      : (v) => setState(() => _isRated = v),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _timePresets.map((preset) {
                                final selected =
                                    _selectedTimeControl == preset.$1;
                                return ChoiceChip(
                                  label: Text(preset.$1),
                                  selected: selected,
                                  selectedColor: AppColors.gold,
                                  backgroundColor: AppColors.surfaceDark,
                                  labelStyle: TextStyle(
                                    color: selected
                                        ? Colors.black
                                        : Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                  onSelected: _isSearchingRandom
                                      ? null
                                      : (_) => setState(() {
                                          _selectedTimeControl = preset.$1;
                                          _isUntimed = preset.$2 <= 0;
                                          whiteTimeSeconds = preset.$2;
                                          blackTimeSeconds = preset.$2;
                                        }),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'Sides are assigned randomly by the server with a unified coin roll. White always moves first.',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.ivoryMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Active QR / Waiting Room Card
                      if (isWaitingForOpponent && roomId != null) ...[
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceCard,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: AppColors.gold,
                              width: 1.5,
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(
                                _qrJoinUrl != null
                                    ? 'SCAN TO JOIN (${qrRemainingSec}s)'
                                    : 'WAITING FOR OPPONENT',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.gold,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              const SizedBox(height: 12),
                              if (_qrJoinUrl != null)
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: QrImageView(
                                    data: _qrJoinUrl!,
                                    version: QrVersions.auto,
                                    size: 180,
                                  ),
                                ),
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SelectableText(
                                    roomId!,
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.gold,
                                      letterSpacing: 2,
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.copy,
                                      color: AppColors.gold,
                                      size: 18,
                                    ),
                                    onPressed: () {
                                      Clipboard.setData(
                                        ClipboardData(
                                          text: _qrJoinUrl ?? roomId!,
                                        ),
                                      );
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text('Room link copied!'),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              TextButton.icon(
                                icon: const Icon(Icons.close, size: 16),
                                label: const Text('Cancel Lobby'),
                                onPressed: () {
                                  _qrCountdownTimer?.cancel();
                                  _socketService.clearActiveRoom();
                                  setState(() {
                                    isWaitingForOpponent = false;
                                    _qrJoinUrl = null;
                                    roomId = null;
                                  });
                                },
                              ),
                            ],
                          ),
                        ),
                      ] else if (_isSearchingRandom) ...[
                        _buildSearchingPanel(context),
                      ] else ...[
                        // Primary Action: Play Random Active Player
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _isSearchingRandom
                                ? AppColors.surfaceCard
                                : AppColors.gold,
                            foregroundColor: _isSearchingRandom
                                ? AppColors.gold
                                : Colors.black,
                            side: _isSearchingRandom
                                ? const BorderSide(color: AppColors.gold)
                                : BorderSide.none,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: _isSearchingRandom
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.gold,
                                  ),
                                )
                              : const Icon(Icons.shuffle),
                          label: Text(
                            _isSearchingRandom
                                ? 'SEARCHING (${_searchElapsedSeconds}s) • TAP TO CANCEL'
                                : 'PLAY RANDOM ($_selectedTimeControl)',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          onPressed: _isSearchingRandom
                              ? () => _stopRandomSearch(cancelServer: true)
                              : _startRandomSearch,
                        ),
                        const SizedBox(height: 12),

                        // Secondary Actions: QR Match & Classic Room Code
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.gold,
                                  side: const BorderSide(color: AppColors.gold),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                icon: _isCreatingQr
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppColors.gold,
                                        ),
                                      )
                                    : const Icon(Icons.qr_code_2),
                                label: const Text(
                                  'HOST QR MATCH',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                                onPressed: _isCreatingQr
                                    ? null
                                    : _createQrLobby,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.ivoryMuted,
                                  side: BorderSide(
                                    color: AppColors.ivoryMuted.withAlpha(90),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                icon: const Icon(Icons.add_box_outlined),
                                label: const Text(
                                  'ROOM CODE',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                                onPressed: () async {
                                  final idToken = await FirebaseHelper()
                                      .getIdToken();
                                  _socketService.createRoom(
                                    displayName: _nameController.text.trim(),
                                    timeControl: _selectedTimeControl,
                                    isRated: _isRated,
                                    idToken: idToken,
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),

                        // Join by QR link or Room Code
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _joinCodeController,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'PAWN-123456 or QR link',
                                  hintStyle: TextStyle(
                                    color: AppColors.ivoryMuted.withAlpha(110),
                                  ),
                                  prefixIcon: const Icon(
                                    Icons.qr_code_scanner,
                                    color: AppColors.gold,
                                    size: 20,
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 12,
                                  ),
                                  filled: true,
                                  fillColor: AppColors.surfaceCard,
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(
                                      color: AppColors.gold.withAlpha(65),
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(
                                      color: AppColors.gold,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.gold,
                                foregroundColor: Colors.black,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: () =>
                                  _joinByCodeOrQrLink(_joinCodeController.text),
                              child: const Text(
                                'JOIN',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),

                        // Online Friends quick challenge strip
                        if (onlineFriends.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          const Text(
                            'ONLINE FRIENDS',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: AppColors.gold,
                              letterSpacing: 1.4,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 62,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: onlineFriends.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (context, idx) {
                                final f = onlineFriends[idx];
                                return ActionChip(
                                  backgroundColor: AppColors.surfaceCard,
                                  side: BorderSide(
                                    color: AppColors.success.withAlpha(110),
                                  ),
                                  avatar: const Icon(
                                    Icons.circle,
                                    color: AppColors.success,
                                    size: 10,
                                  ),
                                  label: Text(
                                    '${f.name} • Challenge',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                    ),
                                  ),
                                  onPressed: () =>
                                      _sendInviteToFriend(f.uid, f.name),
                                );
                              },
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  void _playSuggestedBot(Map<String, dynamic> bot) {
    final botId = bot['id'] as String?;
    final secs = whiteTimeSeconds > 0 ? whiteTimeSeconds : 600;
    _stopRandomSearch(cancelServer: true);
    _socketService.clearActiveRoom();
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => BotScreen(
          initialTimeSeconds: secs,
          botId: botId,
          playerColor: widget.preferredColor ?? PieceColor.white,
        ),
      ),
    );
  }

  Widget _buildSearchingPanel(BuildContext context) {
    final String statusText;
    if (_isWakingServer) {
      statusText = 'Waking game server...';
    } else if (_searchElapsedSeconds >= 25) {
      statusText = 'Expanding search to any rating...';
    } else if (_searchElapsedSeconds >= 10) {
      statusText = 'Widening Elo range (±400)...';
    } else {
      statusText = 'Matching near your rating (±150)...';
    }

    final suggestedBots = BotRosterScreen.suggestBotsNearElo(_myElo, count: 3);
    final showBotSuggestions = _searchElapsedSeconds >= 10;
    const roleLabels = ['Warm-up', 'Matched', 'Challenge'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: AppColors.surfaceCard,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.gold, width: 1.4),
          ),
          child: Column(
            children: [
              const SizedBox(
                width: 44,
                height: 44,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  color: AppColors.gold,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'FINDING OPPONENT',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppColors.gold,
                  letterSpacing: 1.6,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '$_selectedTimeControl • ${_isRated ? 'Rated' : 'Unrated'} • ${_searchElapsedSeconds}s',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                statusText,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.ivoryMuted,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Match starts automatically once an opponent joins.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: AppColors.ivoryMuted),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.gold,
                  side: const BorderSide(color: AppColors.gold),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => _stopRandomSearch(cancelServer: true),
                icon: const Icon(Icons.close, size: 16),
                label: const Text(
                  'Cancel Search',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
        if (showBotSuggestions && suggestedBots.isNotEmpty) ...[
          const SizedBox(height: 18),
          const Text(
            'TAKING A WHILE? PLAY A BOT INSTEAD',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: AppColors.gold,
              letterSpacing: 1.3,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Pick one below — matchmaking keeps running until you tap a bot.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: AppColors.ivoryMuted),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (int i = 0; i < suggestedBots.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _playSuggestedBot(suggestedBots[i]),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceCard,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: i == 1
                              ? AppColors.gold.withAlpha(180)
                              : AppColors.gold.withAlpha(65),
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(
                            roleLabels[i < roleLabels.length ? i : 1],
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                              color: i == 1
                                  ? AppColors.gold
                                  : AppColors.ivoryMuted,
                              letterSpacing: 0.6,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const CircleAvatar(
                            radius: 18,
                            backgroundColor: AppColors.surfaceDark,
                            child: Icon(
                              Icons.smart_toy_outlined,
                              size: 18,
                              color: AppColors.gold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            (suggestedBots[i]['name'] as String?) ?? 'Bot',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${suggestedBots[i]['elo'] ?? 1200} Elo',
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: AppColors.ivoryMuted,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.gold.withAlpha(28),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppColors.gold.withAlpha(110),
                              ),
                            ),
                            child: const Text(
                              'Play',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                                color: AppColors.gold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}
