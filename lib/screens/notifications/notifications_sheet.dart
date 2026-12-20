import 'package:material_ui/material_ui.dart';

import '../../core/services/firebase_helper.dart';
import '../../core/services/friends_service.dart';
import '../../core/services/pvp_socket_service.dart';
import '../../core/theme/app_colors.dart';
import '../friends/friends_screen.dart';

class NotificationsSheet extends StatelessWidget {
  const NotificationsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const FractionallySizedBox(
        heightFactor: 0.72,
        child: NotificationsSheet(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseHelper().currentUserId;
    if (uid == null || FirebaseHelper().isAnonymous) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Sign in to receive friend requests and match invites.',
            style: TextStyle(color: AppColors.ivoryMuted),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final service = FriendsService();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 12, 10),
          child: Row(
            children: [
              const Icon(Icons.notifications, color: AppColors.gold, size: 20),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'NOTIFICATIONS',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.gold,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: AppColors.ivoryMuted),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: AppColors.surfaceCard),
        Expanded(
          child: StreamBuilder<List<AppNotification>>(
            stream: service.streamNotifications(uid),
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: AppColors.gold),
                );
              }
              final items = snap.data ?? const [];
              if (items.isEmpty) {
                return const Center(
                  child: Text(
                    'All caught up — no notifications.',
                    style: TextStyle(color: AppColors.ivoryMuted),
                  ),
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.all(14),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, idx) {
                  final n = items[idx];
                  final isActiveAction = n.actionable && n.status == 'active';
                  final icon = n.type == 'match_invite'
                      ? Icons.sports_esports
                      : (n.type == 'friend_request'
                            ? Icons.person_add
                            : Icons.notifications_none);

                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: n.read
                          ? AppColors.surfaceCard.withAlpha(150)
                          : AppColors.surfaceCard,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: !n.read
                            ? AppColors.gold.withAlpha(110)
                            : Colors.transparent,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(icon, color: AppColors.gold, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                n.title,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            if (!n.read)
                              TextButton(
                                onPressed: () =>
                                    service.markNotificationRead(uid, n.id),
                                child: const Text(
                                  'Mark read',
                                  style: TextStyle(fontSize: 10),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          n.body,
                          style: const TextStyle(
                            color: AppColors.ivoryMuted,
                            fontSize: 12,
                          ),
                        ),
                        if (isActiveAction && n.type == 'friend_request') ...[
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton(
                                onPressed: () => service.respondFriendRequest(
                                  (n.payload['requestId'] as String?) ?? '',
                                  'reject',
                                ),
                                child: const Text(
                                  'Decline',
                                  style: TextStyle(color: Colors.redAccent),
                                ),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.gold,
                                  foregroundColor: Colors.black,
                                ),
                                onPressed: () => service.respondFriendRequest(
                                  (n.payload['requestId'] as String?) ?? '',
                                  'accept',
                                ),
                                child: const Text(
                                  'Accept',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (isActiveAction && n.type == 'match_invite') ...[
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton(
                                onPressed: () => service.respondMatchInvite(
                                  inviteId:
                                      (n.payload['inviteId'] as String?) ?? '',
                                  action: 'decline',
                                ),
                                child: const Text(
                                  'Decline',
                                  style: TextStyle(color: Colors.redAccent),
                                ),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.gold,
                                  foregroundColor: Colors.black,
                                ),
                                onPressed: () async {
                                  final inviteId =
                                      (n.payload['inviteId'] as String?) ?? '';
                                  final res = await service.respondMatchInvite(
                                    inviteId: inviteId,
                                    action: 'accept',
                                    socketId: PvPSocketService().socketId,
                                  );
                                  if (!context.mounted) return;
                                  if (res['status'] == 'ACCEPTED') {
                                    Navigator.pop(context);
                                    openAcceptedInviteMatch(context, res);
                                  } else {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          (res['message'] ??
                                                  res['error'] ??
                                                  'Invite expired')
                                              .toString(),
                                        ),
                                      ),
                                    );
                                  }
                                },
                                child: const Text(
                                  'Accept & Play',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
