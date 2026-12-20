import 'package:material_ui/material_ui.dart';

import '../../../core/services/chess_api_service.dart';
import '../../../core/theme/app_colors.dart';

class BotPreflightOverlay extends StatelessWidget {
  final String botName;
  final BotPreflightState state;
  final bool showManualActions;
  final VoidCallback? onStartNow;
  final VoidCallback? onRetry;
  final VoidCallback? onCancel;

  const BotPreflightOverlay({
    super.key,
    required this.botName,
    required this.state,
    this.showManualActions = false,
    this.onStartNow,
    this.onRetry,
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final bool needsAction = showManualActions || state.hasHardFailure;
    final bool isOffline = state.usingLocalFallback && state.isComplete;

    return Container(
      margin: const EdgeInsets.all(20),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      constraints: const BoxConstraints(maxWidth: 300),
      decoration: BoxDecoration(
        color: AppColors.surfaceDark.withAlpha(245),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: state.hasHardFailure
              ? AppColors.error
              : (isOffline ? AppColors.warning : AppColors.gold.withAlpha(140)),
          width: 1.2,
        ),
        boxShadow: const [
          BoxShadow(
            color: Colors.black87,
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (needsAction)
                Icon(
                  state.hasHardFailure
                      ? Icons.error_outline_rounded
                      : Icons.wifi_off_rounded,
                  color: state.hasHardFailure
                      ? AppColors.error
                      : AppColors.warning,
                  size: 20,
                )
              else
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.gold,
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      botName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.ivory,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      state.statusNote,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: state.hasHardFailure
                            ? AppColors.error
                            : (isOffline
                                  ? AppColors.warning
                                  : AppColors.ivoryMuted),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (!needsAction && onCancel != null)
                IconButton(
                  tooltip: 'Cancel',
                  visualDensity: VisualDensity.compact,
                  iconSize: 18,
                  color: AppColors.ivoryMuted,
                  onPressed: onCancel,
                  icon: const Icon(Icons.close_rounded),
                ),
            ],
          ),
          if (needsAction) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                if (onCancel != null)
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.ivoryMuted,
                        side: const BorderSide(color: AppColors.surfaceCard),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: onCancel,
                      child: const Text(
                        'Cancel',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                if (onCancel != null && (onRetry != null || onStartNow != null))
                  const SizedBox(width: 8),
                if (onRetry != null)
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.gold,
                        side: const BorderSide(color: AppColors.gold),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: onRetry,
                      child: const Text(
                        'Retry',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                if (onRetry != null &&
                    onStartNow != null &&
                    !state.hasHardFailure)
                  const SizedBox(width: 8),
                if (onStartNow != null && !state.hasHardFailure)
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.gold,
                        foregroundColor: AppColors.backgroundDark,
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: onStartNow,
                      child: const Text(
                        'Play Offline',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
