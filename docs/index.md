---
title: Getting started
description: Install Lucy, create an App and build your first scene.
order: 1
---

# Getting started

Lucy is a UI and app framework for Roblox, built on
[Universal Styling](https://create.roblox.com/docs/ui/styling). It gives you
themeable components, scenes and one app state, and works with mouse, keyboard,
gamepad and touch on desktop, console, tablet and phone.

## Install

### Copy in (recommended)

Components are copied into your project as source you own. You need
[Lune](https://lune-org.github.io/docs) and a checkout of Lucy.

```sh
git clone https://github.com/goatsoft/lucy ~/Projects/Lucy
cd your-game
lune run ~/Projects/Lucy/scripts/add -- button dialog --from ~/Projects/Lucy --out src/shared/Lucy
```

- Core is always copied; dependencies come along (Dialog brings Button).
- Files you have edited are kept unless you pass `--overwrite`.
- `--list` shows every component, `--all` installs them all, `--specs` copies the tests too.

### pesde

```sh
pesde add goatsoft/lucy
pesde install
```

### Forest

```sh
forest install goatsoft/lucy
```

## Create the App

Create one App on the client. It owns the state, theme, input, scenes and toasts.

```luau [StarterPlayerScripts/UI.client.luau]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lucy = require(ReplicatedStorage.Shared.Lucy) -- or ReplicatedStorage.Packages.Lucy

local app = Lucy.App.new({
    theme = "dark",
    baseColor = "zinc",
    primary = "violet",
    state = { player = { coins = 0 } },
})
```

Every option, and everything an App holds, is listed in [The app](reference/app.md).

Make it once, in one client script. Components you create use this App without
being told, and other scripts reach it with `Lucy.App.current()`:

```luau
local app = Lucy.App.current() -- the App, or nil if UI.client hasn't made it yet
```

`Lucy.App.current()` is nil until that script has run, so a script that may
start first should wait for it, or get the App from a ModuleScript that makes
it and returns it.

For typed code, Lucy exports its types: `Lucy.App`, `Lucy.Scene`, `Lucy.Handle`
(any component), `Lucy.Ref<T>` and more. A scene and a handle both take your own
fields, such as `scene.play`.

## Build a scene

Each scene owns one ScreenGui. Only one screen shows at a time; modals and
overlays sit above it. This title screen has a "Hit the floor" button that
switches to the game screen:

<!-- preview screen trim -->
<figure class="example-preview example-trim"><img class="example-light" src="/images/examples/index-light.webp" alt="Getting started example" loading="lazy"><img class="example-dark" src="/images/examples/index-dark.webp" alt="Getting started example" loading="lazy"></figure>

```luau
app.scenes:register("Title", {
    build = function(scene)
        scene.play = Lucy.Button.new({
            text = "Hit the floor",
            size = "lg",
            onClick = function()
                app.scenes:goTo("Game")
            end,
        })
        Lucy.Stack.new({
            size = UDim2.fromScale(1, 1),
            align = "center",
            justify = "center",
            gap = "Space4",
            children = {
                Lucy.Text.new({ text = "Club Lucy", variant = "h1", align = "center" }),
                scene.play,
            },
            Parent = scene.gui,
        })
    end,
    -- What keyboard and gamepad players start on.
    defaultFocus = function(scene)
        return scene.play
    end,
})

local coins = app.state:ref("player.coins")

app.scenes:register("Game", {
    build = function(scene)
        Lucy.Text.new({
            text = function()
                return `Coins: {coins()}`
            end,
            Parent = scene.gui,
        })
    end,
})

app.scenes:goTo("Title")
```

The coins text reads app state, so it changes by itself when the game sets
`player.coins`. For more, see [Build screens with scenes](guide/scenes.md), and
the [Recipes](recipes/index.md) for whole screens to copy: a settings menu that
saves, a pause menu, a HUD and a shop.

## Drive anything from app state

```luau
app.state:set("ui.leave.open", true)          -- any component, by id
app.state:set("theme", "light")               -- switch theme
app.state:set("scenes.current", "Game")       -- navigate
app.state:subscribe("input.device", print)    -- "desktop" | "console" | "tablet" | "mobile"
```

## Dialogs and toasts

<!-- preview solo -->
<figure class="example-preview"><img class="example-light" src="/images/examples/index-2-light.webp" alt="Getting started example" loading="lazy"><img class="example-dark" src="/images/examples/index-2-dark.webp" alt="Getting started example" loading="lazy"></figure>

```luau
local leave = Lucy.Dialog.new({
    id = "leave",
    title = "Leave the club?",
    description = "Your combo will reset.",
    actions = {
        { text = "Keep dancing", variant = "outline" },
        { text = "Leave", variant = "destructive", onClick = leaveClub },
    },
})
leave:open() -- or app.state:set("ui.leave.open", true)

app.toast.success("Dance-off won", { description = "+250 coins" })
```

## Next

The basics, in order:

1. [Build screens with scenes](guide/scenes.md): screens, a HUD, menus on top, and back
2. [Work with app state](guide/app-state.md): your game's data, read, written and shown
3. [Hotkeys and modal input](guide/actions.md): keys and buttons for every device, and menus that pause gameplay keys

Then build out your game:

- [Add a theme](guide/themes.md) and [icons](guide/icons.md): your game's colours, fonts and pictures
- [Share state with the server](guide/server.md): rounds, scores and each player's coins, sent to every App
- [UI in the world](guide/world-ui.md): boards on parts and name tags over heads
- [Make your UI accessible](guide/accessibility.md): readable colours, focus, text size and motion
- [Components](components/index.md): a page for each component with its props and examples
- [Recipes](recipes/index.md): whole pieces to copy, from a game folder structure to a HUD, menus, a shop and saved player data

When you need more, [Go further](guide/components.md) covers your own components
and composables, stories and agents, and the [Reference](reference/api.md) lists
everything on Lucy.
