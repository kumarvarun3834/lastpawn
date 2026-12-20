import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../../core/engine/models/piece.dart';
import '../../../../core/services/friends_service.dart';
import '../../../../core/services/pvp_socket_service.dart';
import '../../../../core/theme/app_colors.dart';

/// Synchronized server-seeded side-roll overlay rendered over the Empty Board.
///
/// Both players receive the same `rollPayload` (`rollSeed`, `flipsCount`,
/// `whiteUid`, `blackUid`, `revealAtServerMs`, `matchStartsAtServerMs`) from
/// the Render backend and lock onto the exact same color at the same moment.
class UnifiedSideRollOverlay extends StatefulWidget {
  final Map<String, dynamic> rollPayload;
  final PieceColor myColor;
  final VoidCallback onComplete;

  const UnifiedSideRollOverlay({
    super.key,
    required this.rollPayload,
    required this.myColor,
    required this.onComplete,
  });

  @override
  State<UnifiedSideRollOverlay> createState() => _UnifiedSideRollOverlayState();
}

class _UnifiedSideRollOverlayState extends State<UnifiedSideRollOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  Timer? _revealTimer;
  Timer? _completeTimer;
  bool _isRevealed = false;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    final serverNow = PvPSocketService().estimatedServerNowMs;
    final revealAt = (widget.rollPayload['revealAtServerMs'] as num?)?.toInt();
    final startsAt = (widget.rollPayload['matchStartsAtServerMs'] as num?)
        ?.toInt();

    final revealDelayMs = revealAt != null
        ? (revealAt - serverNow).clamp(2000, 3000)
        : 2500;
    final postRevealMs = (startsAt != null && revealAt != null)
        ? (startsAt - revealAt).clamp(600, 1200)
        : 850;

    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: revealDelayMs),
    )..forward();

    _revealTimer = Timer(Duration(milliseconds: revealDelayMs), () {
      if (!mounted) return;
      setState(() => _isRevealed = true);
      _completeTimer = Timer(Duration(milliseconds: postRevealMs), () {
        if (!mounted || _completed) return;
        _completed = true;
        widget.onComplete();
      });
    });
  }

  @override
  void dispose() {
    _revealTimer?.cancel();
    _completeTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final whiteName = (widget.rollPayload['whiteName'] as String?) ?? 'White';
    final blackName = (widget.rollPayload['blackName'] as String?) ?? 'Black';
    final whiteUid = (widget.rollPayload['whiteUid'] as String?) ?? '';
    final blackUid = (widget.rollPayload['blackUid'] as String?) ?? '';
    final flipsCount = (widget.rollPayload['flipsCount'] as num?)?.toInt() ?? 6;
    final seed = (widget.rollPayload['rollSeed'] as num?)?.toInt() ?? 1;
    final myIsWhite = widget.myColor == PieceColor.white;

    return Container(
      color: Colors.black.withAlpha(185),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: AppColors.surfaceDark,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.gold, width: 1.8),
            boxShadow: [
              BoxShadow(
                color: AppColors.gold.withAlpha(45),
                blurRadius: 28,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _isRevealed ? 'SIDES ASSIGNED' : 'ASSIGNING SIDES',
                style: const TextStyle(
                  color: AppColors.gold,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.8,
                ),
              ),
              const SizedBox(height: 18),
              AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final eased = Curves.easeOutCubic.transform(
                    _controller.value,
                  );
                  final angle = _isRevealed
                      ? 0.0
                      : (eased * pi * flipsCount + (seed % 2 == 0 ? 0.0 : pi));
                  final showWhiteFace = _isRevealed
                      ? myIsWhite
                      : cos(angle) >= 0;

                  return Transform(
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.0018)
                      ..rotateY(angle),
                    alignment: Alignment.center,
                    child: Container(
                      width: 92,
                      height: 92,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: showWhiteFace
                            ? const Color(0xFFF5F0E1)
                            : const Color(0xFF1F1F24),
                        border: Border.all(color: AppColors.gold, width: 2.5),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.gold.withAlpha(
                              _isRevealed ? 110 : 60,
                            ),
                            blurRadius: _isRevealed ? 24 : 12,
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(
                          showWhiteFace ? '♔' : '♚',
                          style: TextStyle(
                            fontSize: 48,
                            color: showWhiteFace
                                ? const Color(0xFF1A1A1D)
                                : AppColors.gold,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
              Text(
                _isRevealed
                    ? (myIsWhite
                          ? 'You play White • Move First'
                          : 'You play Black')
                    : 'Rolling server token...',
                style: TextStyle(
                  color: _isRevealed ? AppColors.gold : AppColors.ivoryMuted,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              if (_isRevealed) ...[
                _sideBadge(
                  icon: '♔',
                  label: 'WHITE • STARTS',
                  name: whiteName,
                  shortId: computeShortId(whiteUid),
                  highlight: myIsWhite,
                ),
                const SizedBox(height: 8),
                _sideBadge(
                  icon: '♚',
                  label: 'BLACK',
                  name: blackName,
                  shortId: computeShortId(blackUid),
                  highlight: !myIsWhite,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _sideBadge({
    required String icon,
    required String label,
    required String name,
    required String shortId,
    required bool highlight,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: highlight ? AppColors.gold.withAlpha(28) : AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: highlight
              ? AppColors.gold
              : AppColors.ivoryMuted.withAlpha(40),
        ),
      ),
      child: Row(
        children: [
          Text(
            icon,
            style: const TextStyle(fontSize: 20, color: AppColors.gold),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: AppColors.gold,
                    letterSpacing: 0.8,
                  ),
                ),
                Text(
                  name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          if (shortId.isNotEmpty)
            Text(
              shortId,
              style: const TextStyle(
                fontSize: 10,
                fontFamily: 'monospace',
                color: AppColors.ivoryMuted,
              ),
            ),
        ],
      ),
    );
  }
}
