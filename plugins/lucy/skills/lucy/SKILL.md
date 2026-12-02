---
name: lucy
description: Build Roblox game UI with Lucy, the UI and app framework (Luau). Use when a game requires or installs Lucy (`require(...Lucy)`, `goatsoft/lucy` in pesde.toml or forest.json, a `Lucy` folder of components), or when asked to build menus, HUDs, shops, settings, dialogs, hotkeys or any screen in a Lucy game. Covers the App, scenes, app state, components, styling, input and focus, and hotkeys.
---

# Building UI with Lucy

Lucy is a UI and app framework for Roblox. A game makes one `Lucy.App` on
the client. The app owns the state, theme, input, scenes, overlays and toasts.
Every component works with mouse, keyboard, gamepad and touch, on desktop,
console, tablet and phone, as long as you build with Lucy's pieces.

Read the reference pages below before writing code. They are the docs, and
they are exact; this page only says where things are and what agents get wrong.

## Find Lucy in the game

- **pesde:** `ReplicatedStorage.roblox_packages.lucy` (see `pesde.toml`).
- **Forest:** `ReplicatedStorage.Packages.Lucy` (see `forest.json`).
- **Copied in:** a `Lucy` folder of source the game owns, often
  `ReplicatedStorage.Shared.Lucy`. Only the components that were added are
  there; add more with the copy-in command in
  [Getting started](references/index.md).
- Look for the existing `Lucy.App.new` call (usually a client script) and use
  that app. Never make a second one. Other scripts get it with
  `Lucy.App.current()` (nil until the app's script has run).
- If there is none, make one in a single client script, as in
  [Getting started](references/index.md).

## How it fits together

- **App state** is one tree. Read and write it by path:
  `app.state:get("player.coins")`, `app.state:set("player.coins", 10)`.
  `app.state:ref("player.coins")` is a ref that follows the path both ways.
- **Components** are `Lucy.X.new(props)` and return a handle. Each keeps its
  state at `ui.<id>`, so game code can drive one without a reference:
  `app.state:set("ui.quit.open", true)`. Give an `id` to anything game code
  needs to reach.
- **Props take a value, a ref, a computed or a getter function.** A ref or a
  writable computed binds both ways; a getter flows in only.
- **Plain instances** come from `Lucy.new "Frame" { ... }`; properties take the
  same values, and `Lucy.show` / `Lucy.each` handle conditions and lists.
- **Scenes** own one ScreenGui each: one screen at a time, overlays (HUD) and
  stacked modal scenes above it. Dialogs, sheets and selects float on the
  modal layer, a portal above every scene. See
  [Build screens with scenes](references/guide/scenes.md).
- **Looks come from the theme.** Colours, fonts, sizes and radius are style
  rules with `$Token` values (`$Primary`, `$Card`, `$Border`, `$FontSansSemibold`,
  `ControlMd`), switched by theme (light, dark) and density (default, touch, tv).
  The game picks colours with `baseColor` and `primary` on `App.new`, or its own
  `themes`; see [Add a theme](references/guide/themes.md) and the
  [theming reference](references/reference/theming.md) for every token.

## Rules

1. **Use a component when one exists** (list below) before building from
   instances. A Lucy Button, Select or Slider already handles focus, gamepad,
   touch and disabled states.
2. **Never hard code colours, fonts or text sizes** on instances. Use a
   component variant, or tag the instance and add a rule with
   `app.theme:addRules(key, rules)` whose values are `$Token`s. Setting
   `BackgroundTransparency = 1` on a layout frame is fine; a colour is not.
   To change the game's look, change the theme, not each instance. Text on a
   fill takes the fill's `*Foreground` token (`$Primary` with
   `$PrimaryForeground`), never `$White` or `$Black`; a new fill colour gets
   its text from `Lucy.Tokens.onColor`, which keeps it to WCAG AA.
   Gradients are theme tokens too: draw one with
   `Lucy.Gradient.new({ gradient = "Primary", Parent = frame })`, and add a
   new one to the theme with `Lucy.Tokens.gradient`. Never make a `UIGradient`
   by hand with fixed colours. See [Gradient](references/components/gradient.md).
3. **Bind, don't watch.** A property that follows state gets a ref or a getter.
   `Lucy.watch` and `Lucy.watchEffect` are only for side effects (tweens,
   sounds, calling game code), never to set a property a binding could own.
4. **Derive with `Lucy.computed`** when more than one binding reads the result;
   a plain getter otherwise.
5. **Give every screen and modal scene a `defaultFocus`**, and an `onBack` on
   screens where back should do something. Test with keys and a gamepad: a
   console player cannot click. Menus go on the scene stack with
   `app.scenes:push`, not as screens.
6. **Icons, not text glyphs.** Use `Lucy.Icon`, or a Button's `icon` prop, with
   a registered name (`"lucide:heart"` with lucy-icons, or the game's own
   images). See the `lucy-icons` skill.
7. **Hotkeys go through `app.actions`**, never raw `UserInputService` checks.
   Keep menu keys in their own set (not `gameplay`), and give touch players a
   button for each. To block gameplay and movement while a menu, dialog or
   sheet is open, use `Lucy.useWhile` with `app:modalOpen()`, as
   [Hotkeys and modal input](references/guide/actions.md) shows. Conditions
   must be tracked: `app.state:ref(path)`, not `app.state:get(path)`.
8. **Composables need an owner.** A component's render and a scene's `build`
   are owners; the top of a client script is not, so wrap `Lucy.use*` calls
   there in `Lucy.effectScope():run(function() ... end)`.
9. **Lists in state:** use `Lucy.insert` / `Lucy.remove` or set a new table;
   `table.insert` on a reactive list is not seen.
10. **Writing a component of your own:** follow
   [Build a component](references/guide/components.md). The spec is built once
   at module level, `render` runs once and must return an Instance, and looks
   go in its `rules`.

11. **Position components** by putting them in a Stack or Grid, or set
   `Position` and `AnchorPoint` on `handle.Instance`. Unknown props are
   ignored without an error, so check each prop on the component's page.
12. **Put content in the component's slot, don't build beside it.** Badge,
   Button, Toggle, SortButton, the items of Tabs, Toggle Group, Select, Radio
   Group and Accordion, and Checkbox, Switch and Collapsible take `children`
   (and most take `icon`): an icon-only badge, a price in a button, a count in a
   tab. What is in the slot takes the component's colours. To colour one your
   own way use `Lucy.Slot.foreground`, not a `TextColor3` rule on the root; see
   [Slot](references/components/slot.md).
13. **Keep HUDs in the safe area**: `ignoreGuiInset = false` on the scene and
   `Enum.ScreenInsets.CoreUISafeInsets` on `scene.gui`; see
   [Build screens with scenes](references/guide/scenes.md).
14. **Never hand-write focus or gamepad navigation.** Lucy owns it: no
   `NextSelectionUp/Down/Left/Right`, no `GuiService.SelectedObject`
   listeners, no `SelectionGroup`, no tables of "lines" or "rows" to step
   through, no custom back handling for B. Use what Lucy has:
   - A list whose rows hold several controls (an inventory with WEAR and
     colours, a shop row with BUY and PREVIEW): `Lucy.Item.new({ focus =
     "tile", actions = {...}, children = {...} })`. Each row is one stop, A
     steps in, B steps out. Extra controls go in `children` (under the text),
     inside the row, not in a frame beside it. See
     [Item: one stop per row](references/components/item.md#one-stop-per-row).
   - A panel that keeps focus inside it: a Dialog or Sheet, or
     `Lucy.useFocusScope`. Back on B: `Lucy.useBackHandler`.
   - HUD controls that must not hold the selection while the player plays
     (a player card, cheer buttons beside the stage), stepped into with a
     key: `Lucy.useFocusZone(app, root, { name, keys, enabled })`. B steps
     out. Never an action set, a first-button search and a back handler of
     your own. See
     [useFocusZone](references/reference/composables/use-focus-zone.md).
   - Where focus starts: `defaultFocus` on the scene, sheet or dialog.
   - What has focus now, for a binding: `app.input:focusRef()` (a tracked
     getter), never your own `SelectedObject` listener. Focus on something
     hidden is let go by Lucy; don't poll for it.
   - Arrows that change a value (a slider, a stepper): a component with a
     `nudge` method, as Slider and Number Field have. When the arrows
     belong to it only in a mode (a grabbed clip), `Lucy.useHoldArrows(target,
     active)` keeps the gamepad selection on it meanwhile; see
     [useHoldArrows](references/reference/composables/use-hold-arrows.md).
   - A drag with the mouse or a finger: `Lucy.useDrag`, never your own
     `UserInputService` listeners.
   If none of these fits, the gap belongs in Lucy: add it there (with a spec
   and docs) rather than working round it in the game.

## Check your work

- Stories render a piece of UI in Studio without pressing Play:
  `Lucy.Preview.show("Button")` from the command bar, or the game's own stories.
  See [Stories and preview](references/stories.md).
- With Studio's MCP server: press Play, then use `Lucy.Devtools` on the
  client to read the tree and state and to press buttons, and
  `screen_capture` to look. The `lucy-debug` skill shows how; see also
  [Devtools](references/reference/devtools.md).
- Styles apply a few frames after a change; read styled values with
  `instance:GetStyled("BackgroundColor3")`, not the plain property.
- Walk every list with the keys or a gamepad (the `lucy-debug` skill shows
  how): each row should be one stop, and nothing should be out of reach.

## Components

<!-- generated:components -->
- [Accordion](references/components/accordion.md): Sections the player opens and closes, one or several at a time.
- [Alert](references/components/alert.md): A box that calls attention to a message, such as a server notice.
- [Arrow](references/components/arrow.md): A big arrow that points at something on screen, grows in and bounces.
- [Attribution](references/components/attribution.md): A badge showing Built with Lucy with Lucy's mascot head.
- [Avatar](references/components/avatar.md): A player's headshot, or a monogram for a bot or an empty slot.
- [Badge](references/components/badge.md): A small label for a status or a count.
- [Button](references/components/button.md): A button, in six variants and five sizes.
- [Checkbox](references/components/checkbox.md): A box that can be checked, with an optional label.
- [Collapsible](references/components/collapsible.md): A header that shows or hides what is under it.
- [DataGrid](references/components/data-grid.md): A table the player can sort by pressing its headers.
- [Dialog](references/components/dialog.md): A modal window, and alert dialogs that ask for a yes or no.
- [Dialogue](references/components/dialogue.md): A themed NPC conversation panel with an actor portrait, typewriter text, branching responses and locked choices, paired with Lucy.DialogueTree.
- [Effect](references/components/effect.md): An animated celebration behind a reward or a level up, in types you can add to.
- [Gradient](references/components/gradient.md): One of the theme's gradients on a frame, a panel or a button.
- [Grid](references/components/grid.md): Rows of equal cells, such as shop items or emotes.
- [IconStack](references/components/icon-stack.md): Several icons drawn as one, overlapping, in a fan, a row, a pile or where you place them.
- [Icon](references/components/icon.md): A small picture in the theme's colours, by name or asset id.
- [Image](references/components/image.md): A picture from an asset id or a thumbnail.
- [Inline Confirm](references/components/inline-confirm.md): Asks "Are you sure?" in place, with YES and NO.
- [Input](references/components/input.md): A text field, on one line or several.
- [Item](references/components/item.md): A row in a list, with media, a title, a description and actions.
- [Kbd](references/components/kbd.md): The key to press, for the player's keyboard or controller.
- [Leaderboard](references/components/leaderboard.md): Players ranked as a podium, with your own place pinned at the bottom.
- [List](references/components/list.md): Bulleted, numbered, chevron or plain vertical lists whose rows take any Lucy Slot content and optional click handlers.
- [Marquee](references/components/marquee.md): One line of text that scrolls back and forth, or round like a ticker, when it is too long to fit.
- [Menu](references/components/menu.md): Actions that open as a list, a ring or a fan and close once one is picked.
- [Number Field](references/components/number-field.md): A number with minus and plus buttons, typed or stepped.
- [Panel](references/components/panel.md): A card with a header, content and footer.
- [Pressable](references/components/pressable.md): A surface the player can click that holds anything, such as a card in a shop.
- [Progress](references/components/progress.md): A bar that fills from 0 to a maximum.
- [Prompt](references/components/prompt.md): An interaction prompt in the world with a key for the player's device, action text, hold progress and ProximityPrompt restyling.
- [Radio Group](references/components/radio-group.md): A list of options where the player picks exactly one.
- [Scroll Area](references/components/scroll-area.md): A region that scrolls when its content does not fit.
- [Select](references/components/select.md): A button that opens a list of options to pick one from.
- [Separator](references/components/separator.md): A thin line between items.
- [Sheet](references/components/sheet.md): A panel from the side of the screen, a drawer from the bottom on touch.
- [Skeleton](references/components/skeleton.md): A pulsing placeholder while content loads.
- [Slider](references/components/slider.md): Picks a number in a range by dragging or with the arrows.
- [Slot](references/components/slot.md): What goes inside a badge, button, tab or option, and how it takes the component's colours.
- [SortButton](references/components/sort-button.md): A column heading that sorts a list when pressed.
- [Spinner](references/components/spinner.md): A turning ring that shows something is loading.
- [Stack](references/components/stack.md): A row or column that lays out its children.
- [Switch](references/components/switch.md): An on and off switch, with an optional label.
- [Table](references/components/table.md): Rows and columns for leaderboards, friends lists and inventories.
- [Tabs](references/components/tabs.md): A tab bar with one panel per tab, showing the picked one.
- [Text](references/components/text.md): Headings, body copy and labels.
- [Toaster](references/components/toaster.md): Toast notifications through app.toast.
- [Toggle Group](references/components/toggle-group.md): A row of toggles where the player picks one or several.
- [Toggle](references/components/toggle.md): A button that stays pressed until it is clicked again.
- [Tooltip](references/components/tooltip.md): A floating label or card beside a control or over a part, shown on hover, focus, press, proximity or always.
- [Tour](references/components/tour.md): A guided walk through your game's own UI, one step at a time.
- [Waveform](references/components/waveform.md): A row of columns from levels, for a song's loudness, an equaliser or a meter.
<!-- /generated:components -->

## Guides and reference

<!-- generated:guides -->
- [Getting started](references/index.md): Install Lucy, create an App and build your first scene.
- [Architecture](references/architecture.md): How App, AppState, Theme, scenes and input fit together.
- [Reactivity](references/reactivity.md): ref, computed, reactive and watch; Lucy.new for declarative UI; springs and tweens.
- [Components](references/components/index.md): Every Lucy component, how to use one and how to write your own.
- [Make your UI accessible](references/guide/accessibility.md): Check your own UI so every player can read it, reach it with a keyboard or gamepad, and use it at any text size.
- [Hotkeys and modal input](references/guide/actions.md): Name your game's actions once for keyboard and gamepad, switch them off while a menu is open, and stop the character moving under a dialog.
- [Work with app state](references/guide/app-state.md): Keep game data in the app's store and bind UI to it with state:ref, state.root, lists and subscribers.
- [Auras](references/guide/auras.md): Effects worn in the world, on a character or at a point, that every player sees, with a budget so a full server stays smooth.
- [Build a component](references/guide/components.md): Write a Stepper component step by step, with state keys, h:ref, bindings, methods and a value bound to app state.
- [Share logic with composables](references/guide/composables.md): Use Lucy's built in composables and write your own, such as a cooldown for a hype button.
- [Build screens with scenes](references/guide/scenes.md): Split your UI into scenes, move between screens, show a HUD over them, open a pause menu on top, and handle back with a gamepad.
- [Share state with the server](references/guide/server.md): Keep server state in Lucy's store on the server, see it in every App at server.*, and send requests back with checks.
- [Add a theme](references/guide/themes.md): Pick your game's colours, let players switch light and dark, make a theme of your own, and style your own UI with the same tokens.
- [Write a tutorial](references/guide/tutorials.md): Walk a new player through your game's own menus with Lucy.Tour, and keep everything else quiet while you do.
- [UI in the world](references/guide/world-ui.md): Put Lucy UI on parts and over players' heads with SurfaceGuis and BillboardGuis that follow the theme and take clicks.
- [Stories and preview](references/stories.md): Write stories for your UI and preview them in Studio, in edit mode or in Play.
- [Accessibility](references/reference/accessibility.md): What Lucy does so players can read, reach and use your UI, the contrast it promises, the Roblox accessibility settings it follows, and Lucy.Preferences.
- [Everything on Lucy](references/reference/api.md): Every name the Lucy module exports, what it is for, and the page that explains it.
- [The app](references/reference/app.md): Lucy.App.new and every option it takes, the parts an App holds, and its methods.
- [Tag binder](references/reference/binder.md): Lucy.Binder binds behaviour to CollectionService tags with automatic Maid cleanup, optional ancestor scoping, and StreamingEnabled safety.
- [Boards](references/reference/boards.md): Lucy.Boards keeps a game's leaderboards on the server, all time, this week and today, with each player's own rank, their names, the request a client asks with, and rows published for everyone. Every method and option.
- [Colours](references/reference/colors.md): Every colour Lucy ships, as tokens you can use in rules and themes, and the shades each named colour gets.
- [Composables](references/reference/composables/index.md): State over time and behaviour shared between components. Every Lucy.use* composable.
- [useBackHandler](references/reference/composables/use-back-handler.md): Intercepts back inputs while active, calling your function.
- [useCount](references/reference/composables/use-count.md): Counts a number smoothly up or down to a target value with easing.
- [useCountdown](references/reference/composables/use-countdown.md): Synchronised countdown of whole seconds remaining until a timestamp.
- [useDelayGroup](references/reference/composables/use-delay-group.md): Shares an open delay and warm skip window across tooltips so only one opens at a time.
- [useDensity](references/reference/composables/use-density.md): Returns a getter for the current device density profile.
- [useDismiss](references/reference/composables/use-dismiss.md): Closes floating content on Back (B, Backspace) or on a press outside it.
- [useDrag](references/reference/composables/use-drag.md): Follows a mouse or touch drag starting from a GUI element.
- [useFit](references/reference/composables/use-fit.md): Scales something down to the width its parent has, for words and rows that must not run out of a card.
- [useFocusScope](references/reference/composables/use-focus-scope.md): Traps keyboard and gamepad focus inside a container while active.
- [useFocusZone](references/reference/composables/use-focus-zone.md): A group of HUD controls nothing selects until the player steps in with a key; B steps out.
- [useFocus](references/reference/composables/use-focus.md): Tracks whether keyboard or gamepad focus is on a control or inside it.
- [useHasVisibleChild](references/reference/composables/use-has-visible-child.md): Follows whether any child of a frame has Visible on, so a slot whose contents all hide can drop out of its layout.
- [useHoldArrows](references/reference/composables/use-hold-arrows.md): Keeps the gamepad's selection on a control while it takes the arrows itself, such as a grabbed clip.
- [useHover](references/reference/composables/use-hover.md): Tracks pointer hover over a target with open and close delays and safe crossing.
- [useIntersect](references/reference/composables/use-intersect.md): Whether something has been scrolled near yet, for building it only then.
- [useMetric](references/reference/composables/use-metric.md): Computes a control size token in pixels following density.
- [usePress](references/reference/composables/use-press.md): Tracks hold, long-press or toggle presses on a control.
- [useProximity](references/reference/composables/use-proximity.md): Tracks whether the local character is within a stud distance of a world target.
- [useRequest](references/reference/composables/use-request.md): Asks the server with app.server:call and keeps the answer, the loading flag and any error as state, asking again when its arguments change.
- [useResponsive](references/reference/composables/use-responsive.md): Returns a getter for a responsive value keyed by device, input mode, breakpoint or orientation.
- [useReveal](references/reference/composables/use-reveal.md): Types text out character by character for dialogue and narrative lines.
- [useSize](references/reference/composables/use-size.md): Follows an object's size in the units you lay it out in, for layout that depends on the room it gets.
- [useSort](references/reference/composables/use-sort.md): Sorts any list by one or more keys.
- [useTable](references/reference/composables/use-table.md): Manages sorting for tabular data and column definitions.
- [useUiSound](references/reference/composables/use-ui-sound.md): Registers sound callbacks for UI component events like clicks, toggles and opens.
- [useWhile](references/reference/composables/use-while.md): Runs a setup function while a condition is true, cleaning it up when false.
- [The data queue](references/reference/data-queue.md): Lucy.DataQueue paces DataStore requests to the engine's limits, caches reads, keeps leaderboards and writes what is pending when the server closes. Every method and option.
- [Devtools](references/reference/devtools.md): Look at a running UI in Studio, and press, set and focus things the way a player would, from the command bar or a coding agent.
- [Dialogue trees](references/reference/dialogue-tree.md): Lucy.DialogueTree is a pure Luau branching conversation engine with a Blackboard, Priority Stack entry routing, Hub and Spokes, Branch and Bottleneck, and static validation.
- [The server](references/reference/server.md): Lucy.Server and app.server, every option and method, which paths reach which players, and how changes travel.
- [The store](references/reference/store.md): How app.state works, what it holds, every method, and the rules for reading, writing and following it.
- [Theming](references/reference/theming.md): Every theme option, colour token, primitive and density value, the Tokens helpers, app.theme's methods and how style rules work.
- [Utils](references/reference/utils.md): Plain helpers and utility classes: Lucy.Format, Lucy.Scroll, Lucy.Signal and Lucy.Maid.
- [Known issues](references/known-issues.md): Problems Lucy cannot fix on its own, what you will see, why, and what to do instead.
- [Game folder structure](references/recipes/folder-structure.md): A suggested layout for your game folder, and where each part of a Lucy game goes: one App, utils, features, composables, components, world UI, panels and scenes on the client; services and requests on the server.
- [HUD](references/recipes/hud.md): A dance floor HUD with a combo badge, coins that pop when they change, a hype meter that fills with the crowd, and a toast for combo milestones.
- [Recipes](references/recipes/index.md): Where each part of a game goes, then whole pieces from Club Lucy you can copy into a game and change: a HUD, a pause menu, audio settings that save, an emote shop and saved player data.
- [Leaderboards](references/recipes/leaderboards.md): Best combo and Hype boards kept in DataStores, all time and this week, a Leaderboards dialog with a tab per board and the dancer's own rank, and a top 5 every player sees.
- [Pause menu](references/recipes/pause-menu.md): A pause menu that opens on B or Backspace and from a button, with a dimmed backdrop, options on top, a confirm before leaving, and gameplay keys off while it is open.
- [Prompts and proximity](references/recipes/proximity-interactions.md): Open the DJ Booth deck, trigger the Dance Floor radial menu from an input hint, gate the VIP mirror and hang crew tags in the world.
- [Save player data](references/recipes/save-data.md): Each dancer's coins and best combo loaded into the server's store when they join and saved as they change, with a Top dancers board that every player sees.
- [Settings menu that saves](references/recipes/settings.md): Music, sound effects and crowd volume sliders and a theme picker bound to app state, loaded when the player joins and saved when they leave.
- [Shop](references/recipes/shop.md): An Emote Shop dialog with a grid of dances, Buy buttons that grey out when the player can't afford them, a confirm before buying, a hotkey and a HUD button.
<!-- /generated:guides -->
