# OpiumwareUI

Frosted LiquidGlass custom macOS SwiftUI + AppKit frontend for the Opiumware executor.

## Features
- **Frosted LiquidGlass** (`NSVisualEffectView`) with live transparency slider, 5 theme presets, and custom `#hex` / `ColorPicker` accent.
- **Persistent Window Frame** via `NSWindow.setFrameAutosaveName("OpiumwareCustomUIMainWindow")`.
- **Menu Bar Quick Menu** (`MenuBarExtra` with Opiumware logo): Port `8390` status, Execute Clipboard (`⌘⇧E`), Uncap FPS toggle, and dynamic Quick Scripts pinned directly from Explorer, Script Library, or the active editor tab.
- **Flexible Layout**:
  - `3-Column Split` toggle (`Sidebar | Editor | Console` or `Console | Editor | Sidebar`).
  - `Sidebar Side` (`Left` / `Right`) with Console automatically placed on the opposite side.
  - `Sidebar Buttons Position` (`Top` / `Bottom`) synced with the collapsed rail expand button.
  - Toggleable sidebar module visibility and centered horizontal icon strip.
- **Opiumware Parity**: Explorer (`~/Opiumware/workspace`), Search, AI Assistant & MCP settings, Script Library, Inspection (`Dex / Remotes / Raknet / Watch`), Music Player, Console/RConsole/Problems/Terminal dock, and local TCP execution on `127.0.0.1:8390`.

## Build & Run
```bash
swift build
./build_app.sh
open build/OpiumwareUI.app
```
