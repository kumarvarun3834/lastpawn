import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/engine/models/piece.dart';
import '../../core/services/firebase_helper.dart';
import '../../core/services/friends_service.dart';
import '../../core/services/presence_heartbeat_service.dart';
import '../../core/services/pvp_socket_service.dart';
import '../../core/theme/app_colors.dart';
import '../auth/widgets/auth_prompt_dialog.dart';
import '../pvp/online/online_pvp_screen.dart';

class FriendsScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;
  final bool isEmbedded;

  const FriendsScreen({super.key, this.onOpenDrawer, this.isEmbedded = false});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen>
    with SingleTickerProviderStateMixin {
  final FriendsService _friendsService = FriendsService();
  final PresenceHeartbeatService _presenceService = PresenceHeartbeatService();
  final TextEditingController _searchController = TextEditingController();

  late TabController _tabController;
  Timer? _debounce;
  Timer? _presencePollTimer;

  List<FriendEntry> _latestFriends = const [];
  Map<String, dynamic> _presenceMap = const {};
  List<PlayerSearchResult> _searchResults = const [];
  bool _isSearching = false;
  bool _hasSearched = false;
  final Set<String> _sentRequestUids = {};

  static const List<String> _inviteTimeControls = [
    '1+0',
    '3+2',
    '5+0',
    '10+0',
    '15+10',
    'Untimed',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    unawaited(_presenceService.prewarmRender());
    _presencePollTimer = Timer.periodic(
      const Duration(seconds: 25),
      (_) => _refreshPresence(),
    );
    _searchController.addListener(_onSearchChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !FirebaseHelper().isAnonymous) {
        _runSearch('');
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _presencePollTimer?.cancel();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _runSearch(_searchController.text);
    });
  }

  Future<void> _runSearch(String query) async {
    if (FirebaseHelper().isAnonymous) return;
    setState(() => _isSearching = true);
    final results = await _friendsService.searchPlayers(query);
    if (!mounted) return;
    setState(() {
      _searchResults = results;
      _isSearching = false;
      _hasSearched = true;
    });
  }

  Future<void> _refreshPresence() async {
    if (_latestFriends.isEmpty || FirebaseHelper().isAnonymous) return;
    final map = await _friendsService.fetchPresenceBatch(
      _latestFriends.map((f) => f.uid).toList(),
    );
    if (mounted) {
      setState(() => _presenceMap = map);
    }
  }

  String _statusFor(String uid) {
    final p = _presenceMap[uid];
    if (p is Map) {
      return (p['status'] as String?) ?? 'offline';
    }
    return 'offline';
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'online':
        return AppColors.success;
      case 'searching':
      case 'in_game':
        return AppColors.gold;
      case 'away':
        return AppColors.warning;
      default:
        return AppColors.ivoryMuted.withAlpha(90);
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'online':
        return 'Online';
      case 'searching':
        return 'Searching';
      case 'in_game':
        return 'In Game';
      case 'away':
        return 'Away';
      default:
        return 'Offline';
    }
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return '';
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '${dt.year}-$m-$d';
  }

  void _showInvitePicker(FriendEntry friend) {
    String selectedTc = '10+0';
    bool isRated = false;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'INVITE ${friend.name.toUpperCase()}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: AppColors.gold,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _inviteTimeControls.map((tc) {
                  final sel = selectedTc == tc;
                  return ChoiceChip(
                    label: Text(tc),
                    selected: sel,
                    selectedColor: AppColors.gold,
                    backgroundColor: AppColors.surfaceDark,
                    labelStyle: TextStyle(
                      color: sel ? Colors.black : Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                    onSelected: (_) => setSheetState(() => selectedTc = tc),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Rated Match',
                  style: TextStyle(color: Colors.white, fontSize: 13),
                ),
                value: isRated,
                activeThumbColor: AppColors.gold,
                onChanged: (v) => setSheetState(() => isRated = v),
              ),
              const SizedBox(height: 8),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.gold,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                icon: const Icon(Icons.sports_esports),
                label: Text(
                  'SEND CHALLENGE ($selectedTc)',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                onPressed: () async {
                  Navigator.pop(ctx);
                  final res = await _friendsService.sendMatchInvite(
                    toUid: friend.uid,
                    timeControl: selectedTc,
                    isRated: isRated,
                    socketId: PvPSocketService().socketId,
                  );
                  if (!mounted) return;
                  if (res['roomId'] is String) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => OnlinePvPScreen(
                          initialRoomId: res['roomId'] as String,
                          initialPlayerToken:
                              (res['playerToken'] as String?) ?? '',
                          initialTimeSeconds: _tcToSeconds(selectedTc),
                          isRated: isRated,
                        ),
                      ),
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          (res['message'] ?? res['error'] ?? 'Failed to invite')
                              .toString(),
                        ),
                        backgroundColor: Colors.redAccent,
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  int _tcToSeconds(String tc) {
    if (tc == 'Untimed') return 0;
    final mins = int.tryParse(tc.split('+').first) ?? 10;
    return mins * 60;
  }

  @override
  Widget build(BuildContext context) {
    final isGuest = FirebaseHelper().isAnonymous;
    final uid = FirebaseHelper().currentUserId ?? '';

    if (isGuest) {
      return Scaffold(
        backgroundColor: AppColors.backgroundDark,
        appBar: widget.isEmbedded
            ? null
            : AppBar(
                title: const Text('FRIENDS'),
                backgroundColor: AppColors.surfaceDark,
                leading: widget.onOpenDrawer != null
                    ? IconButton(
                        icon: const Icon(Icons.menu),
                        onPressed: widget.onOpenDrawer,
                      )
                    : null,
              ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.people_outline,
                  size: 56,
                  color: AppColors.gold,
                ),
                const SizedBox(height: 14),
                const Text(
                  'Sign in to add friends, check live status, and send match invites.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.ivoryMuted),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.gold,
                    foregroundColor: Colors.black,
                  ),
                  onPressed: () =>
                      AuthPromptDialog.show(context, 'Friends & Invites'),
                  child: const Text(
                    'Sign In',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final body = Column(
      children: [
        StreamBuilder<List<FriendRequestEntry>>(
          stream: _friendsService.streamIncomingRequests(uid),
          builder: (context, snap) {
            final pendingCount = snap.data?.length ?? 0;
            return Container(
              color: AppColors.surfaceDark,
              child: TabBar(
                controller: _tabController,
                indicatorColor: AppColors.gold,
                labelColor: AppColors.gold,
                unselectedLabelColor: AppColors.ivoryMuted,
                labelStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
                tabs: [
                  const Tab(text: 'Friends'),
                  Tab(
                    text: pendingCount > 0
                        ? 'Requests ($pendingCount)'
                        : 'Requests',
                  ),
                  const Tab(text: 'Add Friends'),
                ],
              ),
            );
          },
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildFriendsTab(uid),
              _buildRequestsTab(uid),
              _buildAddFriendsTab(uid),
            ],
          ),
        ),
      ],
    );

    if (widget.isEmbedded) {
      return Container(color: AppColors.backgroundDark, child: body);
    }

    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: AppBar(
        toolbarHeight: 46,
        backgroundColor: AppColors.surfaceDark,
        title: const Text(
          'FRIENDS',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: AppColors.gold,
            letterSpacing: 1.4,
          ),
        ),
        leading: widget.onOpenDrawer != null
            ? IconButton(
                icon: const Icon(Icons.menu, color: AppColors.gold),
                onPressed: widget.onOpenDrawer,
              )
            : null,
        actions: [
          IconButton(
            tooltip: 'Refresh online status',
            icon: const Icon(Icons.refresh, color: AppColors.gold, size: 20),
            onPressed: _refreshPresence,
          ),
        ],
      ),
      body: body,
    );
  }

  Widget _buildFriendsTab(String uid) {
    return StreamBuilder<List<FriendEntry>>(
      stream: _friendsService.streamFriends(uid),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting &&
            _latestFriends.isEmpty) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.gold),
          );
        }
        final list = snap.data ?? const [];
        if (list.length != _latestFriends.length ||
            (list.isNotEmpty &&
                (_latestFriends.isEmpty ||
                    list.first.uid != _latestFriends.first.uid))) {
          _latestFriends = list;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _refreshPresence();
          });
        }

        if (list.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.group_add_outlined,
                    size: 48,
                    color: AppColors.gold.withAlpha(150),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'No friends yet',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Search by UUID, Short ID, or Name in the Add Friends tab.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.ivoryMuted, fontSize: 12),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.gold,
                      foregroundColor: Colors.black,
                    ),
                    onPressed: () => _tabController.animateTo(2),
                    child: const Text(
                      'Find Players',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        // Sort online / searching / in_game first
        final sorted = List<FriendEntry>.from(list)
          ..sort((a, b) {
            int rank(String st) {
              if (st == 'online' || st == 'searching') return 0;
              if (st == 'in_game') return 1;
              if (st == 'away') return 2;
              return 3;
            }

            final diff = rank(_statusFor(a.uid))
                .compareTo(rank(_statusFor(b.uid)));
            return diff != 0 ? diff : a.name.compareTo(b.name);
          });

        return RefreshIndicator(
          color: AppColors.gold,
          onRefresh: _refreshPresence,
          child: ListView.separated(
            padding: const EdgeInsets.all(14),
            itemCount: sorted.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, idx) {
              final f = sorted[idx];
              final status = _statusFor(f.uid);
              final addedStr = _formatDate(f.addedAt);
              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: status == 'online'
                        ? AppColors.success.withAlpha(90)
                        : AppColors.ivoryMuted.withAlpha(30),
                  ),
                ),
                child: Row(
                  children: [
                    Stack(
                      children: [
                        const CircleAvatar(
                          radius: 20,
                          backgroundColor: AppColors.surfaceDark,
                          child: Icon(
                            Icons.person,
                            color: AppColors.gold,
                            size: 20,
                          ),
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            width: 11,
                            height: 11,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _statusColor(status),
                              border: Border.all(
                                color: AppColors.surfaceCard,
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            f.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            [
                              _statusLabel(status),
                              f.shortId,
                              if (addedStr.isNotEmpty) 'Added $addedStr',
                            ].join(' • '),
                            style: const TextStyle(
                              color: AppColors.ivoryMuted,
                              fontSize: 10,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Challenge to Match',
                      icon: const Icon(
                        Icons.sports_esports,
                        color: AppColors.gold,
                        size: 20,
                      ),
                      onPressed: () => _showInvitePicker(f),
                    ),
                    PopupMenuButton<String>(
                      color: AppColors.surfaceDark,
                      icon: const Icon(
                        Icons.more_vert,
                        color: AppColors.ivoryMuted,
                        size: 18,
                      ),
                      onSelected: (val) async {
                        if (val == 'copy') {
                          Clipboard.setData(ClipboardData(text: f.uid));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('UUID copied!')),
                          );
                        } else if (val == 'remove') {
                          final ok = await _friendsService.removeFriend(f.uid);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                ok
                                    ? 'Removed ${f.name}.'
                                    : 'Failed to remove friend.',
                              ),
                            ),
                          );
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'copy', child: Text('Copy UUID')),
                        PopupMenuItem(
                          value: 'remove',
                          child: Text(
                            'Remove Friend',
                            style: TextStyle(color: Colors.redAccent),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildRequestsTab(String uid) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        const Text(
          'INCOMING',
          style: TextStyle(
            color: AppColors.gold,
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.4,
          ),
        ),
        const SizedBox(height: 8),
        StreamBuilder<List<FriendRequestEntry>>(
          stream: _friendsService.streamIncomingRequests(uid),
          builder: (context, snap) {
            final reqs = snap.data ?? const [];
            if (reqs.isEmpty) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'No incoming requests.',
                  style: TextStyle(color: AppColors.ivoryMuted, fontSize: 12),
                ),
              );
            }
            return Column(
              children: reqs.map((r) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceCard,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.gold.withAlpha(60)),
                  ),
                  child: Row(
                    children: [
                      const CircleAvatar(
                        radius: 18,
                        backgroundColor: AppColors.surfaceDark,
                        child: Icon(
                          Icons.person_add,
                          color: AppColors.gold,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              r.fromName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              '${r.fromShortId} • via ${r.source}',
                              style: const TextStyle(
                                color: AppColors.ivoryMuted,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Decline',
                        icon: const Icon(
                          Icons.close,
                          color: Colors.redAccent,
                          size: 20,
                        ),
                        onPressed: () => _friendsService.respondFriendRequest(
                          r.requestId,
                          'reject',
                        ),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.gold,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                        ),
                        onPressed: () => _friendsService.respondFriendRequest(
                          r.requestId,
                          'accept',
                        ),
                        child: const Text(
                          'Accept',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            );
          },
        ),
        const SizedBox(height: 18),
        const Text(
          'OUTGOING',
          style: TextStyle(
            color: AppColors.gold,
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.4,
          ),
        ),
        const SizedBox(height: 8),
        StreamBuilder<List<FriendRequestEntry>>(
          stream: _friendsService.streamOutgoingRequests(uid),
          builder: (context, snap) {
            final reqs = snap.data ?? const [];
            if (reqs.isEmpty) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'No pending sent requests.',
                  style: TextStyle(color: AppColors.ivoryMuted, fontSize: 12),
                ),
              );
            }
            return Column(
              children: reqs.map((r) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceCard,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              r.toName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              '${r.toShortId} • Pending',
                              style: const TextStyle(
                                color: AppColors.ivoryMuted,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => _friendsService.respondFriendRequest(
                          r.requestId,
                          'cancel',
                        ),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(color: Colors.redAccent),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildAddFriendsTab(String uid) {
    final myShortId = computeShortId(uid);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Own ID quick-share card
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceCard,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.gold.withAlpha(55)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.badge, color: AppColors.gold, size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Your ID: $myShortId',
                            style: const TextStyle(
                              color: AppColors.gold,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              fontFamily: 'monospace',
                            ),
                          ),
                          Text(
                            uid,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.ivoryMuted,
                              fontSize: 9,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Copy UUID',
                      icon: const Icon(
                        Icons.copy,
                        color: AppColors.gold,
                        size: 18,
                      ),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: uid));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Your UUID copied!')),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _searchController,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Search by name, email, LP-ID, or UUID',
                  hintStyle: TextStyle(
                    color: AppColors.ivoryMuted.withAlpha(120),
                  ),
                  prefixIcon: const Icon(
                    Icons.search,
                    color: AppColors.gold,
                    size: 20,
                  ),
                  suffixIcon: _isSearching
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.gold,
                            ),
                          ),
                        )
                      : (_searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 18),
                                onPressed: () {
                                  _searchController.clear();
                                  _runSearch('');
                                },
                              )
                            : null),
                  filled: true,
                  fillColor: AppColors.surfaceCard,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: AppColors.gold.withAlpha(65)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.gold),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _isSearching && _searchResults.isEmpty
              ? const Center(
                  child: CircularProgressIndicator(color: AppColors.gold),
                )
              : (_searchResults.isEmpty
                    ? Center(
                        child: Text(
                          _hasSearched
                              ? 'No matching players found.'
                              : 'Type a name or UUID to search.',
                          style: const TextStyle(color: AppColors.ivoryMuted),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 4,
                        ),
                        itemCount: _searchResults.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, idx) {
                          final p = _searchResults[idx];
                          final sent =
                              p.requestStatus == 'outgoing' ||
                              _sentRequestUids.contains(p.uid);
                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceCard,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Stack(
                                  children: [
                                    const CircleAvatar(
                                      radius: 18,
                                      backgroundColor: AppColors.surfaceDark,
                                      child: Icon(
                                        Icons.person,
                                        color: AppColors.gold,
                                        size: 18,
                                      ),
                                    ),
                                    Positioned(
                                      right: 0,
                                      bottom: 0,
                                      child: Container(
                                        width: 10,
                                        height: 10,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: _statusColor(p.presenceStatus),
                                          border: Border.all(
                                            color: AppColors.surfaceCard,
                                            width: 1.5,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        p.name,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        [
                                          if (p.username.isNotEmpty)
                                            p.username.contains('@')
                                                ? p.username
                                                : '@${p.username}',
                                          p.shortId,
                                          '${p.elo} Elo',
                                        ].join(' • '),
                                        style: const TextStyle(
                                          color: AppColors.ivoryMuted,
                                          fontSize: 10,
                                          fontFamily: 'monospace',
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                if (p.isFriend)
                                  const Chip(
                                    label: Text(
                                      'Friends',
                                      style: TextStyle(fontSize: 11),
                                    ),
                                    backgroundColor: AppColors.surfaceDark,
                                  )
                                else if (sent)
                                  const Text(
                                    'Requested',
                                    style: TextStyle(
                                      color: AppColors.ivoryMuted,
                                      fontSize: 11,
                                    ),
                                  )
                                else
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.gold,
                                      foregroundColor: Colors.black,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.person_add,
                                      size: 14,
                                    ),
                                    label: const Text(
                                      'Add',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    onPressed: () async {
                                      final res = await _friendsService
                                          .sendFriendRequest(
                                            p.uid,
                                            source: 'search',
                                          );
                                      if (!context.mounted) return;
                                      if (res['status'] == 'PENDING' ||
                                          res['status'] == 'ACCEPTED') {
                                        if (mounted) {
                                          setState(
                                            () => _sentRequestUids.add(p.uid),
                                          );
                                        }
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              res['status'] == 'ACCEPTED'
                                                  ? 'Now friends with ${p.name}!'
                                                  : 'Request sent to ${p.name}.',
                                            ),
                                          ),
                                        );
                                      } else {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  (res['message'] ??
                                                          res['error'] ??
                                                          'Failed')
                                                      .toString(),
                                                ),
                                              ),
                                            );
                                      }
                                    },
                                  ),
                              ],
                            ),
                          );
                        },
                      )),
        ),
      ],
    );
  }
}

/// Helper to launch an accepted match invite straight into Empty Board + unified color roll.
void openAcceptedInviteMatch(
  BuildContext context,
  Map<String, dynamic> acceptResponse,
) {
  final roomId = acceptResponse['roomId'] as String?;
  final token = (acceptResponse['playerToken'] as String?) ?? '';
  if (roomId == null) return;
  final c = acceptResponse['assignedColor'] as String?;
  final color = c == 'W'
      ? PieceColor.white
      : (c == 'B' ? PieceColor.black : null);
  final roll = acceptResponse['roll'] is Map
      ? Map<String, dynamic>.from(acceptResponse['roll'] as Map)
      : null;
  final room = acceptResponse['room'] is Map
      ? Map<String, dynamic>.from(acceptResponse['room'] as Map)
      : null;

  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => OnlinePvPScreen(
        initialRoomId: roomId,
        initialPlayerToken: token,
        initialAssignedColor: color,
        initialRollPayload: roll,
        initialRoomData: room,
      ),
    ),
  );
}
