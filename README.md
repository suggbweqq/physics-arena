# PHYSICS ARENA — 3D Online Multiplayer Party Battle (Android / Godot 4.3)

An original stylized 3D physics-based online multiplayer party battle game built for Android 12–16 (`ARM64-v8a`, landscape) with **real authoritative WebSocket multiplayer** (2–10 players per room).

## Current Milestone (Milestone 1 — Playable Core + Real Online Multiplayer)

- **Shared Authoritative 3D Physics (`scripts/core/arena_collision.gd`, `player_physics.gd`)**:
  - Identical pure-math arena collision shared between headless server & Android clients (zero desync, zero tunnelling)
  - Acceleration, deceleration, ground/air friction, momentum, variable jump height, coyote time, jump buffering, functional crouch/slide burst
  - Moving platforms that carry players dynamically, jump pads, orbiting bumpers (including giant donut bumper!), wind zones, low-gravity air
  - Heavy knockback → active ragdoll tumble → smooth recovery transition
  - Throwables: Standard Bomb, Bounce Bomb, Sticky Bomb, Freeze Orb, Engineer Shock Bumper
- **3 Complete Stylized 3D Maps**:
  1. `sky_islands` — Star-shaped grassy islands over sparkling turquoise sea, bridges, palms, moving hover pads, jump pads & wind zone
  2. `volcano_arena` — Chunky basalt blocks over glowing animated lava, magma jump vents & orbiting bumper
  3. `cloud_kingdom` — Glowing rune-stone central spire above golden sunset clouds, orbiting giant donut bumper & floating audience stands
- **3 Complete Online Game Modes**:
  1. `lps` — Last Player Standing (stock elimination)
  2. `bomb_chaos` — Bomb Chaos (non-stop explosive bomb rain & KOs)
  3. `king_arena` — King of the Arena (moving golden control zone)
- **6 Stylized 3D Characters across all 5 Classes**:
  - **TITAN** (Aegis Dome barrier) · **NINJA** (Blink Dash) · **ENGINEER** (Shock Bumper deployable) · **FROST** (Cryo Pulse slowing field) · **PHANTOM** (Turbo Phase speed surge)
  - Color variants & 3D accessories (Crown, Headband, Goggles, Horns, Halo, Stars)
- **Real Dedicated Headless Server (`server/` & `scripts/server/server_main.gd`)**:
  - `WebSocketMultiplayerPeer` works on ₹0 HTTPS/TCP PaaS tiers (see [`server/README.md`](server/README.md) for honest free sleeping-tier notes)
  - Concurrent 2–10 player rooms, public Quick Match, private 6-char room codes, session-token reconnection, live RTT ping, rate-limiting & server-side authority
- **Universal Android Optimization & Lifecycle**:
  - `GL Compatibility` renderer for universal Android 12–16 support
  - Graphics presets (`LOW` / `MEDIUM` / `HIGH` / `ULTRA`), resolution scale, FPS limits (`30` / `60` / `90` / `120`), audio & touch control customization
  - Safe Android pause/resume focus recovery & automatic WebSocket reconnect

## Controls
- **Touch (Landscape)**: Left joystick + Right `JUMP`, `PUNCH`, `BOMB`, `SKILL` (class ability with cooldown), `SLIDE`
- **Keyboard / Testing**: `WASD` / Arrows + `Space` (Jump) + `J` (Punch) + `K` (Throw Bomb) + `L` (Ability) + `Shift` (Slide)

## Roadmap (Milestone 2)
- Maps 04–10 (Neon City, Pirate Ship, Desert Temple, Space Station, Jungle Ruins, Toy Factory, Frozen Fortress)
- Characters 07–12 + emotes
- Game Modes 04–08 (Team Battle, Survival, Race Chaos, Soccer Chaos, Party Royale)
