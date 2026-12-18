import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../../core/engine/models/piece.dart';
import '../../../../core/theme/app_colors.dart';
import '../../bot/bot_screen.dart';
import '../../pvp/local/local_pvp_screen.dart';
import '../../pvp/online/online_pvp_screen.dart';

enum GameModeType { bot, local, online }

enum SideOption { white, random, black }

class GameSetupModal extends StatefulWidget {
  final GameModeType mode;

  const GameSetupModal({super.key, required this.mode});

  static void show(BuildContext context, GameModeType mode) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => GameSetupModal(mode: mode),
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

  // Bot Difficulty
  String _botDifficulty = 'medium';

  // Local PvP Options
  bool _autoFlipBoard = false;

  // Online Options
  bool _isRated = true;

  final List<int> _timeOptions = [1, 3, 5, 10, 15, 30];

  String get _title {
    switch (widget.mode) {
      case GameModeType.bot:
        return 'Play vs Computer';
      case GameModeType.local:
        return 'Pass & Play (Local)';
      case GameModeType.online:
        return 'Play Online';
    }
  }

  PieceColor _resolvePlayerColor() {
    if (_selectedSide == SideOption.white) {
      return PieceColor.white;
    } else if (_selectedSide == SideOption.black) {
      return PieceColor.black;
    } else {
      return Random().nextBool() ? PieceColor.white : PieceColor.black;
    }
  }

  void _startGame() {
    debugPrint(
      '[DEV CLICK] GameSetupModal: PLAY NOW clicked for mode ${widget.mode} (time: $_selectedTimeMinutes min, side: $_selectedSide)',
    );
    Navigator.pop(context); // Close modal
    final resolvedColor = _resolvePlayerColor();
    final timeSeconds = _selectedTimeMinutes * 60;

    switch (widget.mode) {
      case GameModeType.bot:
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => BotScreen(
              initialTimeSeconds: timeSeconds,
              difficulty: _botDifficulty,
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
            ),
          ),
        );
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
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
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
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
                  onPressed: () {
                    debugPrint(
                      '[DEV CLICK] GameSetupModal: Close button clicked',
                    );
                    Navigator.pop(context);
                  },
                ),
              ],
            ),
            const Divider(color: AppColors.surfaceCard, height: 24),

            // 1. Time Control Settings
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

            // 3. Difficulty Selector (Bot Mode Only)
            if (widget.mode == GameModeType.bot) ...[
              _buildSectionHeader('BOT DIFFICULTY'),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceCard,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.gold.withAlpha(50)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _botDifficulty,
                    dropdownColor: AppColors.surfaceCard,
                    isExpanded: true,
                    icon: const Icon(Icons.tune, color: AppColors.gold),
                    items: const [
                      DropdownMenuItem(
                        value: 'easy',
                        child: Text(
                          'Easy (800 Elo)',
                          style: TextStyle(color: AppColors.ivory),
                        ),
                      ),
                      DropdownMenuItem(
                        value: 'medium',
                        child: Text(
                          'Medium (1400 Elo)',
                          style: TextStyle(color: AppColors.ivory),
                        ),
                      ),
                      DropdownMenuItem(
                        value: 'hard',
                        child: Text(
                          'Hard (2000 Elo)',
                          style: TextStyle(color: AppColors.ivory),
                        ),
                      ),
                      DropdownMenuItem(
                        value: 'grandmaster',
                        child: Text(
                          'Master (2800 Elo)',
                          style: TextStyle(
                            color: AppColors.gold,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _botDifficulty = val);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],

            // 4. Local PvP Options
            if (widget.mode == GameModeType.local) ...[
              _buildSectionHeader('GAME OPTIONS'),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeColor: AppColors.gold,
                title: const Text(
                  'Auto-Flip Board',
                  style: TextStyle(color: AppColors.ivory),
                ),
                subtitle:
                    const TextStyle(
                          color: AppColors.ivoryMuted,
                          fontSize: 12,
                        ) ==
                        null
                    ? null
                    : const Text(
                        'Rotate board automatically after every turn',
                        style: TextStyle(
                          color: AppColors.ivoryMuted,
                          fontSize: 12,
                        ),
                      ),
                value: _autoFlipBoard,
                onChanged: (val) => setState(() => _autoFlipBoard = val),
              ),
              const SizedBox(height: 16),
            ],

            // 5. Online Options
            if (widget.mode == GameModeType.online) ...[
              _buildSectionHeader('MATCH TYPE'),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeColor: AppColors.gold,
                title: const Text(
                  'Rated Match',
                  style: TextStyle(color: AppColors.ivory),
                ),
                subtitle: const Text(
                  'Affects your Elo rating on LastPawn',
                  style: TextStyle(color: AppColors.ivoryMuted, fontSize: 12),
                ),
                value: _isRated,
                onChanged: (val) => setState(() => _isRated = val),
              ),
              const SizedBox(height: 16),
            ],

            // Play Button
            ElevatedButton(
              onPressed: _startGame,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.gold,
                foregroundColor: AppColors.backgroundDark,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 4,
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.play_arrow, size: 28),
                  SizedBox(width: 8),
                  Text(
                    'PLAY NOW',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.bold,
        color: AppColors.gold,
        letterSpacing: 1.2,
      ),
    );
  }

  Widget _buildTimeChip(int mins) {
    final bool isSelected = !_isCustomTime && _selectedTimeMinutes == mins;
    return ChoiceChip(
      label: Text('$mins min'),
      selected: isSelected,
      selectedColor: AppColors.gold,
      backgroundColor: AppColors.surfaceCard,
      labelStyle: TextStyle(
        color: isSelected ? AppColors.backgroundDark : AppColors.ivory,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
      ),
      onSelected: (selected) {
        if (selected) {
          debugPrint('[DEV CLICK] TimeChip selected: $mins min');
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
      label: Text(
        _isCustomTime ? 'Custom ($_selectedTimeMinutes m)' : 'Custom',
      ),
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
          setState(() {
            _isCustomTime = true;
          });
        }
      },
    );
  }

  Widget _buildSideTile(
    SideOption side,
    String label,
    String symbol,
    Color color,
  ) {
    final bool isSelected = _selectedSide == side;
    return InkWell(
      onTap: () {
        debugPrint('[DEV CLICK] SideTile clicked: $label');
        setState(() => _selectedSide = side);
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.gold.withAlpha(40)
              : AppColors.surfaceCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.gold : Colors.transparent,
            width: 2,
          ),
        ),
        child: Column(
          children: [
            Text(symbol, style: TextStyle(fontSize: 28, color: color)),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected ? AppColors.gold : AppColors.ivoryMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
