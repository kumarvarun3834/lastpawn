import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../../core/engine/models/piece.dart';
import '../../../../core/providers/navigation_state_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../bot/bot_screen.dart';
import '../../pvp/local/local_pvp_screen.dart';
import '../../pvp/online/online_pvp_screen.dart';

enum GameModeType { bot, local, online }

enum SideOption { white, random, black }

class GameSetupModal extends StatefulWidget {
  final GameModeType mode;
  final String? initialBotId;
  final bool isEmbedded;
  final VoidCallback? onClose;

  const GameSetupModal({
    super.key,
    required this.mode,
    this.initialBotId,
    this.isEmbedded = false,
    this.onClose,
  });

  static void show(
    BuildContext context,
    GameModeType mode, {
    String? initialBotId,
  }) {
    final bool isWide = MediaQuery.of(context).size.width >= 800;

    if (isWide) {
      showGeneralDialog(
        context: context,
        barrierDismissible: true,
        barrierLabel: 'Dismiss',
        barrierColor: Colors.black26,
        transitionDuration: const Duration(milliseconds: 250),
        pageBuilder: (context, anim1, anim2) {
          return Align(
            alignment: Alignment.centerRight,
            child: Material(
              color: Colors.transparent,
              child: Container(
                width: 380,
                margin: const EdgeInsets.only(right: 20, top: 40, bottom: 40),
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.85,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceDark,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.gold, width: 1.5),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black87,
                      blurRadius: 16,
                      offset: Offset(-4, 4),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: SingleChildScrollView(
                    child: GameSetupModal(
                      mode: mode,
                      initialBotId: initialBotId,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
        transitionBuilder: (context, anim1, anim2, child) {
          return SlideTransition(
            position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero)
                .animate(
                  CurvedAnimation(parent: anim1, curve: Curves.easeOutCubic),
                ),
            child: child,
          );
        },
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) =>
          GameSetupModal(mode: mode, initialBotId: initialBotId),
    );
  }

  @override
  State<GameSetupModal> createState() => _GameSetupModalState();
}

class _GameSetupModalState extends State<GameSetupModal> {
  // Time Control
  int _selectedTimeMinutes = 10;
  bool _isCustomTime = false;

  // Side Selection
  SideOption _selectedSide = SideOption.random;

  // Local PvP Options
  bool _autoFlipBoard = false;

  // Online Options
  bool _isRated = true;

  // Time Control Options (0 means Untimed / No Limit)
  final List<int> _timeOptions = [1, 3, 5, 10, 15, 30, 0];

  String get _title {
    if (widget.initialBotId != null && widget.initialBotId!.isNotEmpty) {
      return 'VS ${widget.initialBotId!.toUpperCase()}';
    }
    switch (widget.mode) {
      case GameModeType.bot:
        return 'Play Computer';
      case GameModeType.local:
        return 'Local Pass & Play';
      case GameModeType.online:
        return 'Play Online PvP';
    }
  }

  String get _backButtonLabel {
    if (widget.initialBotId != null && widget.initialBotId!.isNotEmpty) {
      return 'Select Bot';
    }
    return 'Dashboard Home';
  }

  PieceColor? _resolvePlayerColor() {
    switch (_selectedSide) {
      case SideOption.white:
        return PieceColor.white;
      case SideOption.black:
        return PieceColor.black;
      case SideOption.random:
        return Random().nextBool() ? PieceColor.white : PieceColor.black;
    }
  }

  void _startGame() {
    debugPrint(
      '[DEV CLICK] GameSetupModal: PLAY NOW clicked for mode ${widget.mode} (time: $_selectedTimeMinutes min, side: $_selectedSide)',
    );
    final resolvedColor = _resolvePlayerColor() ?? PieceColor.white;
    final timeSeconds = _selectedTimeMinutes * 60;
    final bool isWide = MediaQuery.of(context).size.width >= 800;

    // Online PvP always launches OnlinePvPScreen (searching -> side roll -> live board)
    // so it never falls through into the dashboard's local Pass & Play board.
    if (widget.mode == GameModeType.online) {
      final navigator = Navigator.of(context);
      if (!widget.isEmbedded && navigator.canPop()) {
        navigator.pop();
      }
      navigator.push(
        MaterialPageRoute(
          builder: (context) => OnlinePvPScreen(
            initialTimeSeconds: timeSeconds,
            preferredColor: _selectedSide == SideOption.random
                ? null
                : resolvedColor,
            isRated: _isRated,
            autoStartSearch: true,
          ),
        ),
      );
      return;
    }

    if (widget.isEmbedded || isWide) {
      NavigationStateProvider().startMatch(
        mode: widget.mode,
        botId: widget.initialBotId,
        timeSeconds: timeSeconds,
        playerColor: resolvedColor,
      );
      if (!widget.isEmbedded) {
        Navigator.pop(context);
      }
      return;
    }

    switch (widget.mode) {
      case GameModeType.bot:
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => BotScreen(
              initialTimeSeconds: timeSeconds,
              botId: widget.initialBotId,
              playerColor: resolvedColor,
            ),
          ),
        );
        break;

      case GameModeType.local:
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => LocalPvPScreen(
              initialTimeSeconds: timeSeconds,
              autoFlipBoard: _autoFlipBoard,
            ),
          ),
        );
        break;

      case GameModeType.online:
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => OnlinePvPScreen(
              initialTimeSeconds: timeSeconds,
              preferredColor: resolvedColor,
              isRated: _isRated,
              autoStartSearch: true,
            ),
          ),
        );
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final innerContent = SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.isEmbedded) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.gold,
                    side: const BorderSide(color: AppColors.gold),
                  ),
                  icon: const Icon(Icons.arrow_back, size: 16),
                  label: Text(
                    _backButtonLabel,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  onPressed: () => widget.onClose?.call(),
                ),
                Text(
                  _title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.gold,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ] else ...[
            // Handle Bar
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.ivoryMuted.withAlpha(100),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Header Title
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _title,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: AppColors.gold,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: AppColors.ivoryMuted),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 20),
          ],

          // 1. Time Control Selection
          _buildSectionHeader('TIME CONTROL'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ..._timeOptions.map((mins) => _buildTimeChip(mins)),
              _buildCustomTimeChip(),
            ],
          ),
          if (_isCustomTime) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Slider(
                    value: _selectedTimeMinutes.toDouble(),
                    min: 1,
                    max: 60,
                    divisions: 59,
                    activeColor: AppColors.gold,
                    inactiveColor: AppColors.surfaceCard,
                    label: '$_selectedTimeMinutes min',
                    onChanged: (val) {
                      setState(() => _selectedTimeMinutes = val.round());
                    },
                  ),
                ),
                Text(
                  '$_selectedTimeMinutes min',
                  style: const TextStyle(
                    color: AppColors.gold,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 24),

          // 2. Side / Piece Selection (White, Random, Black)
          if (widget.mode != GameModeType.local) ...[
            _buildSectionHeader('PLAY AS'),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildSideTile(
                    SideOption.white,
                    'White',
                    '♔',
                    AppColors.ivory,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildSideTile(
                    SideOption.random,
                    'Random',
                    '☯',
                    AppColors.gold,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildSideTile(
                    SideOption.black,
                    'Black',
                    '♚',
                    Colors.grey.shade400,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
          ],

          // 3. Local PvP Options
          if (widget.mode == GameModeType.local) ...[
            _buildSectionHeader('GAME OPTIONS'),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeTrackColor: AppColors.gold,
              title: const Text(
                'Auto-Flip Board',
                style: TextStyle(color: AppColors.ivory),
              ),
              subtitle: const Text(
                'Rotate board automatically after every turn',
                style: TextStyle(color: AppColors.ivoryMuted, fontSize: 12),
              ),
              value: _autoFlipBoard,
              onChanged: (val) => setState(() => _autoFlipBoard = val),
            ),
            const SizedBox(height: 16),
          ],

          // 4. Online Options
          if (widget.mode == GameModeType.online) ...[
            _buildSectionHeader('MATCH RATING'),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeTrackColor: AppColors.gold,
              title: const Text(
                'Rated Match',
                style: TextStyle(color: AppColors.ivory),
              ),
              subtitle: const Text(
                'Updates your official Elo rating upon completion',
                style: TextStyle(color: AppColors.ivoryMuted, fontSize: 12),
              ),
              value: _isRated,
              onChanged: (val) => setState(() => _isRated = val),
            ),
            const SizedBox(height: 16),
          ],

          // 5. Start Game Action Button
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.gold,
              foregroundColor: AppColors.backgroundDark,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: _startGame,
            child: const Text(
              'PLAY NOW',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );

    if (widget.isEmbedded) {
      return Container(
        color: AppColors.backgroundDark,
        padding: const EdgeInsets.all(16),
        child: innerContent,
      );
    }

    return Container(
      padding: EdgeInsets.only(
        top: 24,
        left: 24,
        right: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surfaceDark,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: AppColors.gold, width: 1.5)),
      ),
      child: innerContent,
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: AppColors.gold,
        fontSize: 12,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.2,
      ),
    );
  }

  Widget _buildTimeChip(int mins) {
    final bool isSelected = !_isCustomTime && _selectedTimeMinutes == mins;
    final String label = mins == 0 ? '∞ No Limit' : '$mins min';
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      selectedColor: AppColors.gold,
      backgroundColor: AppColors.surfaceCard,
      labelStyle: TextStyle(
        color: isSelected ? AppColors.backgroundDark : AppColors.ivory,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
      ),
      onSelected: (selected) {
        if (selected) {
          debugPrint('[DEV CLICK] TimeChip selected: $label');
          setState(() {
            _isCustomTime = false;
            _selectedTimeMinutes = mins;
          });
        }
      },
    );
  }

  Widget _buildCustomTimeChip() {
    return ChoiceChip(
      label: const Text('Custom'),
      selected: _isCustomTime,
      selectedColor: AppColors.gold,
      backgroundColor: AppColors.surfaceCard,
      labelStyle: TextStyle(
        color: _isCustomTime ? AppColors.backgroundDark : AppColors.ivory,
        fontWeight: _isCustomTime ? FontWeight.bold : FontWeight.normal,
      ),
      onSelected: (selected) {
        if (selected) {
          debugPrint('[DEV CLICK] Custom TimeChip selected');
          setState(() => _isCustomTime = true);
        }
      },
    );
  }

  Widget _buildSideTile(
    SideOption side,
    String label,
    String pieceSymbol,
    Color pieceColor,
  ) {
    final bool isSelected = _selectedSide == side;
    return InkWell(
      onTap: () {
        debugPrint('[DEV CLICK] SideTile selected: $label');
        setState(() => _selectedSide = side);
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.gold.withAlpha(40)
              : AppColors.surfaceCard,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppColors.gold : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Column(
          children: [
            Text(
              pieceSymbol,
              style: TextStyle(fontSize: 28, color: pieceColor),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? AppColors.gold : AppColors.ivory,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
