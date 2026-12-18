import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../pvp/local/local_pvp_screen.dart';
import '../auth_screen.dart';

class AuthPromptDialog extends StatelessWidget {
  final String featureName;

  const AuthPromptDialog({super.key, required this.featureName});

  static void show(BuildContext context, String featureName) {
    showDialog(
      context: context,
      builder: (context) => AuthPromptDialog(featureName: featureName),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.gold, width: 1.5),
      ),
      title: Row(
        children: [
          const Icon(Icons.lock_outline, color: AppColors.gold, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '$featureName Restricted',
              style: const TextStyle(
                color: AppColors.gold,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Guests are restricted to 2-Player Pass & Play mode only. Sign in or register a LastPawn account to unlock $featureName, track Elo ratings, and climb global leaderboards!',
            style: const TextStyle(color: AppColors.ivoryMuted, fontSize: 13),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.backgroundDark,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.gold.withAlpha(50)),
            ),
            child: const Row(
              children: [
                Icon(Icons.people_outline, color: AppColors.success, size: 20),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Pass & Play (Local 2-Player) mode is always free & un-restricted.',
                    style: TextStyle(color: AppColors.ivory, fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const LocalPvPScreen()),
            );
          },
          child: const Text(
            'Pass & Play Instead',
            style: TextStyle(color: AppColors.ivoryMuted, fontSize: 12),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.gold,
            foregroundColor: AppColors.backgroundDark,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const AuthScreen()),
            );
          },
          child: const Text(
            'SIGN IN / REGISTER',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
          ),
        ),
      ],
    );
  }
}
