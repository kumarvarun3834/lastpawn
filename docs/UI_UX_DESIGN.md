# 🎨 UI/UX Design System Specification

**Last Pawn** features a luxury, tournament-inspired aesthetic using a deep dark canvas accentuated by gold and ivory highlights.

---

## 1. Color Palette

```text
+-------------------------------------------------------+
|  Primary Dark Canvas  | #0A0F1A / #121212              |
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
| `surfaceDark` | `#161E2E` | Cards, modals, player info header panels |
| `accentGold` | `#D4AF37` | Primary action buttons, active timers, trophies |
| `textIvory` | `#FFFFF0` | Headings, primary text, light piece accents |
| `squareLight` | `#EADECA` | Chess board light squares |
| `squareDark` | `#3B4D3C` | Chess board dark squares |

---

## 2. Typography

- **Headings & Titles**: *Playfair Display* / Serif typography for a classical, grandmaster feel.
- **Body & UI Controls**: *Inter* / *Roboto* for clear, high-contrast readability.

---

## 3. Screen Specs & Wireframes

### A. Dashboard / Home Screen
- **Header**: Centered **Knight Logo** in Gold with glowing subtle shadow.
- **Mode Selector Cards**:
  1. ⚔️ **Pass & Play (Local)** - Play side-by-side.
  2. 🌐 **Online Multiplayer** - Create/join room code.
  3. 🤖 **Play vs Bot** - Test skills against Neural Engine.
- **Footer**: Quick Settings (Theme, Sound, Haptics).

### B. Game Board View
- **Top Header**: Opponent Player Card (Avatar, Name, Timer, Captured Pieces).
- **Center**: Interactive 8x8 Chess Board.
  - Smooth piece drag animation.
  - Soft glowing dots on valid target squares.
  - Border highlight for the last move executed.
- **Bottom Header**: Active Player Card.
- **Footer Controls**: Resign, Offer Draw, Move History Toggle, Flip Board.

---

## 4. Audio & Haptics Specification

- **Move Piece**: Subtle wooden chess piece tap sound + light haptic tick.
- **Capture Piece**: Deeper wooden impact sound + medium haptic pulse.
- **Check Warning**: Low double-pulse haptic + soft chime.
- **Checkmate / Win**: Fanfare chime + heavy victory haptic sequence.
