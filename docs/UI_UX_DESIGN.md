# 🎨 UI/UX Design System Specification

**Last Pawn** features a luxury, tournament-inspired aesthetic using a deep dark canvas accentuated by gold and ivory highlights.

---

## 1. Color Palette

```text
+-------------------------------------------------------+
|  Primary Dark Canvas  | #0A0F1A / #121212              |
|  Surface Dark Card    | #161E2E / #1E293B              |
|  Accent Gold          | #D4AF37 / #FFD700              |
|  Accent Ivory         | #FFFFF0 / #F5F5DC              |
|  Light Board Square   | #EADECA (Warm Ivory)           |
|  Dark Board Square    | #3B4D3C (Muted Deep Olive)     |
|  Selected Highlight   | #7B9A34 (Soft Glowing Gold/Green)|
|  Check Warning Glow   | #D32F2F (Crimson Red Overlay)  |
+-------------------------------------------------------+
```

| Token Name | Hex Code | Usage |
| --- | --- | --- |
| `backgroundDark` | `#0A0F1A` | Main application background canvas |
| `surfaceDark` | `#161E2E` | Card containers, modal sheets, player header panels |
| `surfaceCard` | `#1E293B` | Input fields, active cards, dropdown menus |
| `accentGold` | `#D4AF37` | Primary action buttons, active timers, trophies, highlights |
| `textIvory` | `#FFFFF0` | Headings, primary text, light piece accents |
| `textMuted` | `#94A3B8` | Subtitles, labels, timestamps |
| `squareLight` | `#EADECA` | Chess board light squares |
| `squareDark` | `#3B4D3C` | Chess board dark squares |

---

## 2. Typography

- **Headings & Titles**: *Playfair Display* / Serif typography for a classical, grandmaster feel.
- **Body & UI Controls**: *Inter* / *Roboto* for clear, high-contrast readability.
- **Clock & Numbers**: *Monospace* font family for clean timer alignment.

---

## 3. Navigation System (4-Tab Bottom Bar)

The application navigation is anchored by a sleek **Bottom Navigation Bar**:

1. **🎮 Play**: Dashboard, Pass & Play Local, Online PvP, VS Stockfish Bot.
2. **🧩 Learn**: Daily Tactical Puzzles, Opening Explorer, Chess Academy.
3. **📊 Stats**: Match History, Stockfish Replay, Performance Analytics.
4. **👤 Profile**: Player Identity, Achievements, Leaderboards, Settings.

---

## 4. Audio & Haptics Specification

- **Move Piece**: Subtle wooden chess piece tap sound + light haptic tick.
- **Capture Piece**: Deeper wooden impact sound + medium haptic pulse.
- **Check Warning**: Low double-pulse haptic + soft chime.
- **Checkmate / Win**: Fanfare chime + heavy victory haptic sequence.
