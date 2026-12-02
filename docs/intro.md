---
title: Introduction
description: A UI and app framework for Roblox, built on Universal Styling.
---

# Lucy

Lucy is a UI and app framework for Roblox, built on
[Universal Styling](https://create.roblox.com/docs/ui/styling). It gives you
themeable components, scenes and one app state, and works with mouse, keyboard,
gamepad and touch on desktop, console, tablet and phone.

Full interactive docs with light and dark previews live at
[lucy.goatsoft.io](https://lucy.goatsoft.io/docs/).

## Install

### pesde

```sh
pesde add goatsoft/lucy
pesde install
```

### Forest

```sh
forest install goatsoft/lucy
```

## Quick start

Create one App on the client. It owns the state, theme, input, scenes and toasts.

```luau
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lucy = require(ReplicatedStorage.roblox_packages.lucy)

local app = Lucy.App.new({
    theme = "dark",
    baseColor = "zinc",
    primary = "violet",
    state = { player = { coins = 0 } },
})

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
    defaultFocus = function(scene)
        return scene.play
    end,
})

app.scenes:goTo("Title")
```

## Where to go next

- [Getting started](https://lucy.goatsoft.io/docs/): full walkthrough with scenes, state, dialogs and toasts
- [Architecture](https://lucy.goatsoft.io/docs/architecture/): how the App, state, styling, input and scenes fit together
- [Reactivity](https://lucy.goatsoft.io/docs/reactivity/): refs, computed values, watchers and declarative instances
- [Components](https://lucy.goatsoft.io/docs/components/): every component, its props and light/dark previews
- [API reference](https://lucy.goatsoft.io/docs/reference/api/): every export and type on `Lucy`
