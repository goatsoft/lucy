# Changelog

What changed in each version of Lucy (`goatsoft/lucy`, published on pesde and
Forest). The npm packages keep their own: `libs/icons/CHANGELOG.md` and
`libs/mcp/CHANGELOG.md`.

## 0.4.6

Fixes:

- **Scrolling arc wrapping with few items:** `Lucy.Menu` with `wrap = true` now keeps `windowStart` steady when `count <= maxVisible` (e.g. 2 weapons in a 3-slot arc) instead of bouncing tiles, while still wrapping `activeIndex` smoothly.
- **Active arc ring:** Scrolling arc tiles now draw the theme's `$Ring` border on `.ui-menu-slice.ui-menu-active` so the active tile stays clearly highlighted even when gamepad movement keeps `GuiService.SelectedObject` clear.

## 0.4.5

Features:

- **Endless wrap-around scrolling arcs:** `Lucy.Menu`'s scrolling `arc` (`scroll = true`) now supports `wrap = true`, letting players step and swipe continuously past the last item straight back to the first (and vice versa) with seamless spring motion.

## 0.4.4

Features:

- **Scrolling arc menus:** `Lucy.Menu`'s `arc` variant can now scroll through a long list in a single arc instead of wrapping into columns (`scroll = true`), either horizontally above a bottom anchor or vertically above a trigger.
- **Custom tiles:** Ring and arc menus now support custom tile sizes (`tileSize`), crisp square corners (`shape = "sharp"`), and custom content inside each tile (`content` or `renderItem`), so a game can draw things like 3D weapon previews with text overlaid while keeping the whole tile clickable.
- **Controller and touch scrolling:** Scrolling arcs work out of the box with mouse wheel, touch swipes, arrow keys, D-pad, and controller LB/RB, with smooth spring motion (`scrollSpeed`, `scrollDamping`, `fadeMargin`) and automatic centring on the current item (`value`).

## 0.4.3

Fixes:

- Keep a docked sheet's backdrop shown without flashing while the last sheet slides out.

## 0.4.2

Fixes:

- Ship only `docs/intro.md` in the pesde package, linking to `lucy.goatsoft.io` for full component docs with light and dark previews instead of broken relative image paths.

## 0.4.1

Fixes:

- Added `docs/intro.md` so the Docs tab on `pesde.dev` loads instead of 404ing.
- Resized the README Lucy logo to 200px so it renders cleanly on Forest and pesde.

## 0.4.0

New:

- **pesde and Forest distribution**: Lucy now publishes to `pesde.dev` and
  `forest.dev` (`goatsoft/lucy`) instead of Wally.
- **Docked sheets**: `Sheet` can dock to screen edges side by side, with
  `dockPin`, `dockSlide`, reactive docked widths, `scroll = false` for fixed
  bodies, edge scroll handling, and gamepad/keyboard focus on the newest docked
  sheet.
- **Dialogue and List**: `Lucy.DialogueTree` engine, `Lucy.Dialogue` panel with
  portraits and controller focus, and `Lucy.List` with interactive and disabled
  rows.
- **Tag binder**: `Lucy.Binder` binds behaviour to `CollectionService` tags with
  per-instance `Maid` cleanup and optional `ancestor` scoping, plus a filter on
  `Prompt.restyle`.
- **Progress stars**: `Progress` adds `shape = "stars"` and the `starFill`
  helper for smooth partial star fills.
- **Slider thumb grab**: press A or Enter on gamepad and keyboard to grab a
  `Slider` thumb, and B to release it.

Fixes:

- `Focus.claimSelection` leaves a custom selection image set by the game alone.
- Docked sheets respect `scrim = false`, and an empty sheet footer takes no
  space.

## 0.3.0

What a game has to change:

- **A failed `app.server:call` no longer carries the server's error text.** The
  reason stays on the server (in its output); the client only hears that the
  request failed. Show your own message from what `call` returns.
- **Every request now has a rate.** A handler made without `rate` gets 30 a
  second per player; a player who asks faster has the request dropped. Give
  busy handlers their own `rate`.

New:

- **Checked requests**: `server:handle(name, fn, { check, rate, unreliable })`.
  `check` lists a check per argument from the new **`Lucy.Check`** (`string`,
  `number`, `vector`, `instance`, `oneOf`, `optional`, `array`, `map`,
  `struct` and more), and the handler only runs when they all pass. `rate` is a
  token bucket per player. `Lucy.Server.new({ strict = true })` makes `check`
  required, so nothing reaches a handler unchecked, and `onReject` hears every
  dropped request.
- **An unreliable channel** for aim, effects and positions:
  `app.server:stream` to a handler made with `unreliable = true`, and
  `server:stream(player?, name, ...)` to `app.server:onStream(name, fn)`.
- **Cheaper syncing**: the shared state is compared once for every player, and
  `flushRate` sends it less often than every frame.
- **`Lucy.Profiles`**: players' saved data held by one server at a time on the
  data queue (session locking), so a trade then a quick server hop cannot
  duplicate items. Purchases are granted once with `profiles:receipt` (a grant
  gets a copy of the data and must not yield), trades are saved together with
  `Lucy.Profiles.commit`, and `profiles:close` saves everything on close.
- **`Lucy.Services`**: a game's modules started in the order they `need` each
  other, with a missing need or a loop named at start up.
- **`boards.get`** is checked and rate limited, so `Lucy.Boards` works on a
  strict server.
- A ready from a player who left is ignored, and repeated readies resend the
  whole state at most once every ten seconds.

## 0.2.0

- **Tooltip**: floating labels and cards attached to screen controls or world
  parts, with hover, focus, press, click, proximity, always and manual
  triggers, centred directional arrows, positioning options (`side`, `align`,
  `placement`, `sideOffset`, `alignOffset`, `avoidCollisions`,
  `collisionPadding`, `arrowPadding`), theme variants, custom variants and
  full `Lucy.Text` or custom component content.
- **Prompt**: a themed replacement for Roblox's `ProximityPrompt` with a
  circular `Kbd` key cap inside a circular `Progress` hold ring, nearest-prompt
  exclusivity, touch support, and `Prompt.restyle` / `Prompt.restyleOne` for
  existing `ProximityPrompt` instances.
- **Circular `Kbd` and `Progress`**: `Kbd` and `Progress` both support
  `shape = "circle"` (and `variant = "circle"`), so a circular key cap can sit
  inside a clockwise progress ring.
- **Text colour variants**: `Text` adds theme colour variants (`default`,
  `primary`, `secondary`, `destructive`, `success`, `warning`, `info`,
  `inverse`, `outline`, `overlay`), and explicit colour variants override a
  parent `Tooltip`'s variant colour.
- **Floating composables**: `useHover`, `useFocus`, `usePress`, `useDismiss`,
  `useDelayGroup` and `useProximity`, backed by `Core/Floating` and
  `World.positionOf`.
- **Fixes**: component state now tears down last when an outer effect scope
  stops, and stories register the docs icon sheet when needed.

## 0.1.0

The first release on Wally.

- Lucy's components, the App (scenes, app state, overlays, actions, and input
  for mouse, keyboard, gamepad and touch), themes on Universal Styling,
  reactivity, icons and Devtools. The docs at https://lucy.goatsoft.io cover
  each one.
- For games that used Lucy from source before this release, one change to the
  look: an App that picks no colours now starts in mauve greys with a violet
  primary, as on the website. `primary = "none"` gives the old black and white
  look. `Lucy.Tokens.spectrum` holds the mascot's magenta, orchid and sky to
  use as named colours.
