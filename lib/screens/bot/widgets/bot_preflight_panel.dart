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
    return Container(
      margin: const EdgeInsets.all(18),
      padding: const EdgeInsets.all(18),
      constraints: const BoxConstraints(maxWidth: 340),
      decoration: BoxDecoration(
        color: AppColors.surfaceDark.withAlpha(245),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: state.hasHardFailure
              ? AppColors.error
              : (state.usingLocalFallback && state.isComplete
                    ? AppColors.warning
                    : AppColors.gold),
          width: 1.6,
        ),
        boxShadow: const [
          BoxShadow(
            color: Colors.black87,
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.gold.withAlpha(28),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.gold.withAlpha(110)),
                ),
                child: const Icon(
                  Icons.smart_toy_rounded,
                  color: AppColors.gold,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'INITIALIZING $botName',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.gold,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      state.statusNote,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.ivoryMuted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: AppColors.surfaceCard),
          const SizedBox(height: 10),
          _buildCheckRow(
            label: 'Board Rules Engine',
            detail: state.boardEngine == BotCheckState.ok
                ? 'Legal moves verified'
                : 'Validating...',
            status: state.boardEngine,
          ),
          const SizedBox(height: 8),
          _buildCheckRow(
            label: 'Server & Stockfish',
            detail: state.serverHealth == BotCheckState.ok
                ? state.shortHostLabel
                : (state.serverHealth == BotCheckState.checking
                      ? 'Pinging hosts...'
                      : (state.activeHost != null && !state.stockfishAvailable
                            ? 'Server up, fallback engine'
                            : 'Offline fallback ready')),
            status: state.serverHealth,
          ),
          const SizedBox(height: 8),
          _buildCheckRow(
            label: 'Bot Warm-Up',
            detail: state.botWarmup == BotCheckState.ok
                ? (state.latencyMs != null
                      ? 'Ready (${state.latencyMs}ms)'
                      : 'Ready')
                : (state.botWarmup == BotCheckState.checking
                      ? 'Generating probe move...'
                      : 'Using local fallback'),
            status: state.botWarmup,
          ),
          const SizedBox(height: 8),
          _buildCheckRow(
            label: 'Match History Sync',
            detail: state.matchSync == BotCheckState.ok
                ? 'Connected'
                : (state.matchSync == BotCheckState.checking
                      ? 'Checking session...'
                      : 'Guest / not synced'),
            status: state.matchSync,
          ),
          if (showManualActions || state.hasHardFailure) ...[
            const SizedBox(height: 14),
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
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.gold,
                        side: const BorderSide(color: AppColors.gold),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: onRetry,
                      icon: const Icon(Icons.refresh_rounded, size: 14),
                      label: const Text(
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
                      child: Text(
                        state.usingLocalFallback ? 'Play Offline' : 'Start',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ] else if (onCancel != null) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.ivoryMuted,
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: onCancel,
                child: const Text('Cancel', style: TextStyle(fontSize: 11)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCheckRow({
    required String label,
    required String detail,
    required BotCheckState status,
  }) {
    final Widget trailing = switch (status) {
      BotCheckState.pending => Icon(
        Icons.circle_outlined,
        size: 16,
        color: AppColors.ivoryMuted.withAlpha(110),
      ),
      BotCheckState.checking => const SizedBox(
        width: 14,
        height: 14,
        child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.gold),
      ),
      BotCheckState.ok => const Icon(
        Icons.check_circle_rounded,
        size: 17,
        color: AppColors.success,
      ),
      BotCheckState.warn => const Icon(
        Icons.warning_amber_rounded,
        size: 17,
        color: AppColors.warning,
      ),
      BotCheckState.failed => const Icon(
        Icons.error_rounded,
        size: 17,
        color: AppColors.error,
      ),
    };

    return Row(
      children: [
        SizedBox(width: 22, child: Center(child: trailing)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.ivory,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Flexible(
          child: Text(
            detail,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: status == BotCheckState.warn
                  ? AppColors.warning
                  : (status == BotCheckState.failed
                        ? AppColors.error
                        : AppColors.ivoryMuted),
              fontSize: 10.5,
            ),
          ),
        ),
      ],
    );
  }
}
