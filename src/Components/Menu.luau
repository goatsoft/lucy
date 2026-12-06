--!strict
--[[
	Menu: a set of actions that opens on demand and closes once one is picked
	(a game's main actions, a player's options, a build tool's modes).

		local menu = Menu.new({
			id = "club",
			items = {
				{ value = "dj", label = "DJ request", icon = "club:dj", hint = "djVote" },
				{ value = "lab", label = "The Lab", icon = "club:lab" },
				{ value = "exit", label = "Exit", icon = "lucy:close", disabled = false },
			},
			variant = { gamepad = "radial", touch = "arc", default = "list" },
			anchor = clubButton,       -- an instance, handle or getter; nothing centres it
			returnFocus = nil,         -- focus on close: nil the anchor, an object, handle or
			                           -- getter, or false for nothing (a HUD button)
			side = "auto",             -- list: auto | bottom | top | left | right
			align = "start",           -- list: start | center | end
			width = 220,               -- list: at least this wide (and the anchor's, and the widest label's)
			radius = nil,              -- radial: the ring's (by item count); arc: its curve's (900)
			toward = "auto",           -- arc: auto (the screen's middle) | left | right: its labels' side
			shape = "round",           -- radial and arc buttons: round | squircle | square
			size = "md",               -- md | lg, like a Button's: lg rows and ring buttons are bigger
			mount = "shown",           -- shown: rows and buttons are built the first time it opens |
			                           -- immediate: built with the menu
			keep = true,               -- false: taken away once it has closed, built again next open
			onBuild = function(menu) end, -- once its rows exist (each time they are built), before
			                           -- it shows: the place to style them (menu.items, menu.slices)
			onSelect = function(value, menu) end,
		})
		clubButton.Activated:Connect(function() menu:toggle() end)
		menu:open()  menu:close()  menu:toggle()  menu:select("dj")
		menu:build()               -- builds the rows now, without opening (Lucy.prebuild)

	An item is { value, label?, icon?, hint?, disabled? }. icon is any name Icon
	draws (a lucy: icon or one of the game's own sheets). hint names an action
	(app.actions); the list shows its key beside the item.

	Variants (a value or a responsive value, so each input gets its own shape):
	  list    a list next to its anchor, on the side that fits (side = "auto"
	          opens below, then above, then beside), kept on screen; a drawer
	          from the bottom on touch
	  radial  a ring of round buttons around the anchor (or the screen centre);
	          when it does not fit around an anchor by the edge it opens clear
	          of the anchor, toward the middle; the stick points at one
	  arc     a fan like a dock's stack: buttons one above another from the
	          anchor (below it from an anchor in the top half) along a gentle
	          curve, each tilted with it, its label in a pill on the side toward
	          the middle (toward = "left" or "right" picks the side); up and
	          down walk it in item order (D-pad, stick and arrow keys). Too tall
	          for the screen (a phone), it wraps into curves side by side, past
	          the labels, and up and down still walk every item in order, left
	          and right step across the curves
	Ring buttons show the item's icon (or its initials) with its label under
	it. shape (a value or a responsive value) picks the outline of ring and fan
	buttons: round, squircle (a rounded square) or square (slightly rounded
	corners). A ring or fan item's focus ring goes round the whole item, its
	button and its label (each button's ItemRing, a Component.partRing).

	It opens on the app's overlay layer as a modal: keyboard and gamepad focus
	stays inside, back and a press outside close it, and focus returns to the
	anchor. Picking an item calls onSelect, emits "select" and closes it.

	Its rows and round buttons are built the first time it opens (ADR 0049), before
	anything hears it open, so focus, placing and "open" find them. Code that reads
	them before that calls menu:build() first, or styles them in onBuild.

	State keys: open, visible.
	Events: "open", "close" and "select" with the value, for Lucy.useUiSound.
	menu.items holds one list row per item, menu.slices one round button per
	item, in order (nil until built); menu.variant(), menu.shape() and menu.size()
	are the ones in use.
	Menu.ring, Menu.fan, Menu.fanRows, Menu.fanLinks, Menu.toward, Menu.fit, Menu.around, Menu.nudge, Menu.angles,
	Menu.pick and Menu.itemBounds are the geometry it uses.
]]

local ContextActionService = game:GetService("ContextActionService")
local TextService = game:GetService("TextService")
local UserInputService = game:GetService("UserInputService")

local Animate = require(script.Parent.Parent.Core.Animate)
local Component = require(script.Parent.Parent.Core.Component)
local Composables = require(script.Parent.Parent.Composables)
local Deferred = require(script.Parent.Parent.Core.Deferred)
local Element = require(script.Parent.Parent.Core.Element)
local Icon = require(script.Parent.Icon)
local Kbd = require(script.Parent.Kbd)
local Overlay = require(script.Parent.Parent.Core.Overlay)
local Parts = require(script.Parent.Parent.Core.Parts)
local Reactive = require(script.Parent.Parent.Core.Reactive)
local Responsive = require(script.Parent.Parent.Core.Responsive)
local ScrollArea = require(script.Parent.ScrollArea)

local Menu = {}

Menu.variants = { "list", "radial", "arc" }
Menu.shapes = { "round", "squircle", "square", "sharp" }
Menu.sizes = { "md", "lg" }
Menu.towards = { "auto", "left", "right" }
Menu.orientations = { "horizontal", "vertical" }

-- A round button's size at each size (sliceSize is md's) and the room under it for its label
-- (lg's text is larger, so it has captionGrow more).
Menu.sliceSizes = { md = 56, lg = 72 }
Menu.sliceSize = Menu.sliceSizes.md
Menu.captionRoom = 26
Menu.captionGrow = 6
-- How far a label sits from its button: beside it (a fan) or under it (a ring).
Menu.captionGap = 10
Menu.captionDrop = 4
-- The room between a ring or fan item (its button and label) and the focus ring round it.
Menu.itemRingPad = 6
-- A fan's curve: the radius of the circle its buttons follow, and the room between them.
Menu.fanRadius = 900
Menu.fanGap = 10
-- A scrolling arc: visible item limit, gap between tiles, touch swipe step, and motion defaults.
Menu.scrollMaxVisible = 5
Menu.scrollArcGap = 10
Menu.scrollSwipeStep = 36
Menu.scrollSpeed = 7
Menu.scrollDamping = 1
Menu.scrollFadeMargin = 0.95
-- Between a wrapped fan's curves, past the last one's labels: a focused item's ring clears the
-- next curve's buttons by about one ring's width (Menu.itemRingPad and its stroke), tilt included.
Menu.fanCurveGap = 34
-- How far the stick must be pushed before it points at an item.
Menu.deadzone = 0.5

local ACTIVATED = Element.on("Activated")

-- Geometry. Angles are degrees on the screen: 0 is right, 90 is down.

-- count points on a circle of `radius` around (0, 0), the first at `start` (the top), clockwise.
function Menu.ring(count: number, radius: number, start: number?): { Vector2 }
	local points = {}
	for i = 1, count do
		local angle = math.rad((start or -90) + (i - 1) * 360 / count)
		points[i] = Vector2.new(math.cos(angle), math.sin(angle)) * radius
	end
	return points
end

-- A fan like a dock's stack: count buttons one after another from an anchor along a gentle
-- curve. `start` is the distance from the anchor's centre to the first button, `step` the distance
-- between buttons, both along the curve. `up` is -1 to rise up the screen and 1 to drop down it;
-- `bend` is 1 to curve right and -1 to curve left. Returns each button's offset from the anchor's
-- centre and its tilt in degrees, so each faces along the curve.
-- With `rows` (fewer than count), the fan wraps: rows buttons a curve, each next curve
-- `columnStep` beside the last, on the side away from the bend (where the labels are), its
-- buttons level with the first curve's. `columnStep` can be a list, one step a curve: the
-- room past each curve's own labels, so a short-labelled curve keeps the next one close.
function Menu.fan(
	count: number,
	start: number,
	step: number,
	radius: number,
	up: number,
	bend: number,
	rows: number?,
	columnStep: (number | { number })?
): ({ Vector2 }, { number })
	local perCurve = math.max(1, rows or count)
	local function beside(column: number): number
		if type(columnStep) == "table" then
			local sum = 0
			for c = 1, column do
				sum += columnStep[c] or 0
			end
			return sum
		end
		return column * (columnStep or 0)
	end
	local points, tilts = {}, {}
	for i = 1, count do
		local row, column = (i - 1) % perCurve, (i - 1) // perCurve
		local theta = (start + row * step) / radius
		local x = bend * radius * (1 - math.cos(theta)) - bend * beside(column)
		points[i] = Vector2.new(x, up * radius * math.sin(theta))
		tilts[i] = math.deg(theta) * bend * -up
	end
	return points, tilts
end

-- A centered horizontal or vertical arc of `visibleCount` slots, `step` apart along a circle
-- of `radius`. Horizontal: `up` is -1 above its anchor (centre highest, outer tiles gently
-- lower) and 1 below. Vertical: `bend` is 1 curving right and -1 curving left.
function Menu.scrollArc(
	visibleCount: number,
	step: number,
	radius: number,
	up: number,
	orientation: string?,
	bend: number?
): ({ Vector2 }, { number })
	local points, tilts = {}, {}
	local mid = (visibleCount + 1) / 2
	local isVertical = orientation == "vertical"
	local curve = bend or 1
	for slot = 1, visibleCount do
		local offset = slot - mid
		local theta = (offset * step) / radius
		if isVertical then
			local x = curve * radius * (1 - math.cos(theta))
			local y = radius * math.sin(theta)
			points[slot] = Vector2.new(x, y)
			tilts[slot] = math.deg(theta) * curve
		else
			local x = radius * math.sin(theta)
			local y = -up * radius * (1 - math.cos(theta))
			points[slot] = Vector2.new(x, y)
			tilts[slot] = math.deg(theta) * -up
		end
	end
	return points, tilts
end

-- Position and tilt for any fractional slot on a scrolling arc (including off-screen slots
-- so entering and leaving tiles glide along the same curve instead of jumping from the centre).
local function scrollArcSlot(
	slot: number,
	visible: number,
	step: number,
	radius: number,
	up: number,
	isVertical: boolean,
	bend: number,
	start: number
): (Vector2, number)
	if isVertical then
		local theta = (start + (slot - 1) * step) / radius
		local x = bend * radius * (1 - math.cos(theta))
		local y = up * radius * math.sin(theta)
		return Vector2.new(x, y), math.deg(theta) * bend * -up
	end
	local mid = (visible + 1) / 2
	local offset = slot - mid
	local theta = (offset * step) / radius
	local x = radius * math.sin(theta)
	local y = -up * radius * (1 - math.cos(theta))
	return Vector2.new(x, y), math.deg(theta) * -up
end

-- The first visible index in a window of `limit` items out of `count`, shifted only as needed
-- to keep `active` visible.
function Menu.scrollWindow(active: number, windowStart: number, count: number, limit: number): number
	local visible = math.min(count, math.max(1, limit))
	local maxStart = math.max(1, count - visible + 1)
	local start = math.clamp(windowStart, 1, maxStart)
	if active < start then
		start = active
	elseif active > start + visible - 1 then
		start = active - visible + 1
	end
	return math.clamp(start, 1, maxStart)
end

-- How many buttons a fan puts on each curve: all of them when they fit in `room` (from the
-- anchor's centre to the screen's edge the fan runs toward), else as few curves as fit, the
-- buttons shared evenly between them.
function Menu.fanRows(count: number, room: number, start: number, step: number, size: number): number
	local fits = math.floor((room - start - size / 2) / step) + 1
	if fits >= count then
		return count
	end
	local curves = math.ceil(count / math.max(1, fits))
	return math.ceil(count / curves)
end

-- Where each arrow goes from each of a fan's buttons: along the fan (away from the anchor and
-- back) in item order, wrapping round, so a fan wrapped into curves walks as if it were one;
-- across to the button level with it on the next curve (`columnsRight`: the curves run right)
-- or the last on a shorter curve; nowhere (itself) past the outer curves. `usable[i]` false
-- (disabled) is passed over. `up` is the fan's, -1 when it rises. Indices into the items.
export type FanLink = { up: number, down: number, left: number, right: number }
function Menu.fanLinks(
	count: number,
	rows: number,
	up: number,
	columnsRight: boolean,
	usable: { boolean }
): { FanLink }
	local perCurve = math.max(1, rows)
	local function along(from: number, step: number): number
		for offset = 1, count do
			local index = ((from - 1 + step * offset) % count) + 1
			if usable[index] ~= false then
				return index
			end
		end
		return from
	end
	local function across(from: number, side: number): number
		local row, column = (from - 1) % perCurve, (from - 1) // perCurve
		local first = (column + side) * perCurve + 1
		if first < 1 or first > count then
			return from
		end
		local last = math.min(count, first + perCurve - 1)
		for index = math.min(first + row, last), first, -1 do
			if usable[index] ~= false then
				return index
			end
		end
		return from
	end
	local links = {}
	for i = 1, count do
		local away, back = along(i, 1), along(i, -1)
		local right, left =
			across(i, if columnsRight then 1 else -1), across(i, if columnsRight then -1 else 1)
		links[i] = {
			up = if up < 0 then away else back,
			down = if up < 0 then back else away,
			left = left,
			right = right,
		}
	end
	return links
end

export type Pad = { left: number, right: number, top: number, bottom: number }

-- How far to move `center` so every point around it, with `pad` around each, is `margin` inside
-- the screen.
function Menu.nudge(center: Vector2, points: { Vector2 }, pad: Pad, view: Vector2, margin: number): Vector2
	if #points == 0 then
		return Vector2.zero
	end
	local low, high = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge)
	for _, point in points do
		local at = center + point
		low = low:Min(at - Vector2.new(pad.left, pad.top))
		high = high:Max(at + Vector2.new(pad.right, pad.bottom))
	end
	local function axis(lowValue: number, highValue: number, limit: number): number
		if lowValue < margin then
			return margin - lowValue
		elseif highValue > limit - margin then
			return math.max(margin - lowValue, limit - margin - highValue)
		end
		return 0
	end
	return Vector2.new(axis(low.X, high.X, view.X), axis(low.Y, high.Y, view.Y))
end

-- The angle from `from` toward the middle of a `view`-sized screen (up when already there).
function Menu.toward(from: Vector2, view: Vector2): number
	local d = view / 2 - from
	if d.Magnitude < 1 then
		return -90
	end
	return math.deg(math.atan2(d.Y, d.X))
end

-- `center` moved in until a circle of `extent` around it is `margin` inside the screen.
function Menu.fit(center: Vector2, extent: number, view: Vector2, margin: number): Vector2
	local function axis(value: number, size: number): number
		local low, high = extent + margin, size - extent - margin
		if low > high then
			return size / 2
		end
		return math.clamp(value, low, high)
	end
	return Vector2.new(axis(center.X, view.X), axis(center.Y, view.Y))
end

-- Where the focus ring of a ring or fan item goes, in its button's own space: round the button
-- (`size` square) and its label (`caption`, the label's size) on `side` ("left", "right" or
-- "below"), with `pad` of room, and twice that past the label's far end (the ring's stroke sits
-- inside its edge, so it would run into the label's text). Returns its top left corner and size.
function Menu.itemBounds(side: string, size: number, caption: Vector2, pad: number): (Vector2, Vector2)
	local minX, minY, maxX, maxY = 0, 0, size, size
	local middle = size / 2
	if side == "left" or side == "right" then
		minY = math.min(0, middle - caption.Y / 2)
		maxY = math.max(size, middle + caption.Y / 2)
		if side == "left" then
			minX = -Menu.captionGap - caption.X - pad
		else
			maxX = size + Menu.captionGap + caption.X + pad
		end
	else
		minX = math.min(0, middle - caption.X / 2)
		maxX = math.max(size, middle + caption.X / 2)
		maxY = math.max(size, size + Menu.captionDrop + caption.Y + pad)
	end
	return Vector2.new(minX - pad, minY - pad), Vector2.new(maxX - minX + pad * 2, maxY - minY + pad * 2)
end

-- The centre of a ring opened from an anchor: around the anchor when the whole ring fits there,
-- otherwise clear of it toward the middle of the screen, so the ring never covers the button that
-- opened it.
function Menu.around(
	anchorCenter: Vector2,
	anchorSize: Vector2,
	extent: number,
	view: Vector2,
	margin: number
): Vector2
	local fitted = Menu.fit(anchorCenter, extent, view, margin)
	if (fitted - anchorCenter).Magnitude < 0.5 then
		return fitted
	end
	local angle = math.rad(Menu.toward(anchorCenter, view))
	local direction = Vector2.new(math.cos(angle), math.sin(angle))
	local along = math.abs(direction.X) * anchorSize.X / 2 + math.abs(direction.Y) * anchorSize.Y / 2
	return Menu.fit(anchorCenter + direction * (extent + along + 8), extent, view, margin)
end

-- Each point's angle from the centre.
function Menu.angles(points: { Vector2 }): { number }
	local out = {}
	for i, point in points do
		out[i] = math.deg(math.atan2(point.Y, point.X))
	end
	return out
end

-- The index of the angle closest to `direction` (a screen direction), or nil for a small push.
function Menu.pick(direction: Vector2, angles: { number }): number?
	if direction.Magnitude < Menu.deadzone or #angles == 0 then
		return nil
	end
	local want = math.deg(math.atan2(direction.Y, direction.X))
	local best, bestGap = nil, math.huge
	for i, angle in angles do
		local gap = math.abs((want - angle + 180) % 360 - 180)
		if gap < bestGap then
			best, bestGap = i, gap
		end
	end
	return best
end

local function check(what: string, allowed: { string }, value: any)
	local values = if Responsive.isResponsive(value) then value else { value }
	for _, one in values do
		if not table.find(allowed, one) then
			error(`[Lucy] unknown Menu {what} "{tostring(one)}" ({table.concat(allowed, ", ")})`, 0)
		end
	end
end

-- text, icon and disabled may be refs or getters: a menu made once follows them
type Entry = { value: any, text: any, icon: any, hint: string?, disabled: any, content: any }

local function normalize(items: { any }?): { Entry }
	local list: { Entry } = {}
	local source: { any } = items or {}
	for _, raw in source do
		local item: { [string]: any } = if type(raw) == "table" then raw else { value = raw }
		if item.value == nil then
			error("[Lucy] Menu item needs a value", 0)
		end
		table.insert(list, {
			value = item.value,
			text = item.label or item.text or tostring(item.value),
			icon = item.icon,
			hint = item.hint,
			disabled = if type(item.disabled) == "function" then item.disabled else item.disabled == true,
			content = item.content,
		})
	end
	return list
end

-- An item's label and whether it is disabled now (either may be a ref or getter).
local function textOf(item: Entry): string
	return tostring(Reactive.toValue(item.text) or "")
end
local function offOf(item: Entry): boolean
	return Reactive.toValue(item.disabled) == true
end

-- Up to two initials, for a round button with no icon.
local function initials(text: string): string
	local out = ""
	for word in string.gmatch(text, "%w+") do
		out ..= string.upper(string.sub(word, 1, 1))
		if #out == 2 then
			break
		end
	end
	return out
end

Menu.rules = {
	{
		selector = ".ui-menu-content",
		priority = 0,
		properties = { BackgroundColor3 = "$Popover", BackgroundTransparency = 0, BorderSizePixel = 0 },
	},
	{ selector = ".ui-menu-content::UICorner", priority = 0, properties = { CornerRadius = "$RadiusMd" } },
	{
		selector = ".ui-menu-content::UIStroke",
		priority = 0,
		properties = {
			Color = "$Border",
			Thickness = "$StrokeThin",
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		},
	},
	{
		selector = ".ui-menu-content::UIPadding",
		priority = 0,
		properties = {
			PaddingTop = "$Space1",
			PaddingBottom = "$Space1",
			PaddingLeft = "$Space1",
			PaddingRight = "$Space1",
		},
	},
	-- A ring or an arc floats with no panel behind it
	{
		selector = ".ui-menu-content.ui-menu-ring",
		priority = 10,
		properties = { BackgroundTransparency = 1 },
	},
	{
		selector = ".ui-menu-content.ui-menu-ring::UIStroke",
		priority = 10,
		properties = { Transparency = 1 },
	},
	{
		selector = ".ui-menu-content.ui-menu-ring::UIPadding",
		priority = 10,
		properties = {
			PaddingTop = UDim.new(0, 0),
			PaddingBottom = UDim.new(0, 0),
			PaddingLeft = UDim.new(0, 0),
			PaddingRight = UDim.new(0, 0),
		},
	},
	{
		selector = ".ui-menu-drawer::UIPadding",
		priority = 20,
		properties = {
			PaddingTop = "$Space4",
			PaddingBottom = "$Space4",
			PaddingLeft = "$Space4",
			PaddingRight = "$Space4",
		},
	},
	{ selector = ".ui-menu-drawer::UICorner", priority = 20, properties = { CornerRadius = "$RadiusLg" } },
	{
		selector = ".ui-menu-item",
		priority = 0,
		properties = { BackgroundColor3 = "$Accent", BackgroundTransparency = 1, BorderSizePixel = 0 },
	},
	{ selector = ".ui-menu-item::UICorner", priority = 0, properties = { CornerRadius = "$RadiusSm" } },
	{
		selector = ".ui-menu-item::UIPadding",
		priority = 0,
		properties = { PaddingLeft = "$Space2", PaddingRight = "$Space2" },
	},
	{ selector = ".ui-menu-item:Hover", priority = 10, properties = { BackgroundTransparency = 0 } },
	{
		selector = ".ui-menu-item-label",
		priority = 0,
		properties = {
			BackgroundTransparency = 1,
			TextColor3 = "$PopoverForeground",
			FontFace = "$FontSans",
			TextSize = "$TextSm",
		},
	},
	{ selector = ".ui-menu-item-label.ui-disabled", priority = 30, properties = { TextTransparency = 0.5 } },
	{
		selector = ".ui-menu-slice",
		priority = 0,
		properties = { BackgroundColor3 = "$Popover", BackgroundTransparency = 0, BorderSizePixel = 0 },
	},
	{ selector = ".ui-menu-slice::UICorner", priority = 0, properties = { CornerRadius = UDim.new(0.5, 0) } },
	{
		selector = ".ui-menu-slice.ui-menu-squircle::UICorner",
		priority = 5,
		properties = { CornerRadius = UDim.new(0.3, 0) },
	},
	{
		selector = ".ui-menu-slice.ui-menu-square::UICorner",
		priority = 5,
		properties = { CornerRadius = "$RadiusMd" },
	},
	{
		selector = ".ui-menu-slice.ui-menu-sharp::UICorner",
		priority = 5,
		properties = { CornerRadius = UDim.new(0, 0) },
	},
	{
		selector = ".ui-menu-slice.ui-menu-active",
		priority = 8,
		properties = { BackgroundColor3 = "$Accent" },
	},
	{
		selector = ".ui-menu-slice.ui-menu-active::UIStroke",
		priority = 12,
		properties = { Color = "$Ring", Thickness = 3, Transparency = 0 },
	},
	{
		selector = ".ui-menu-slice.ui-menu-fade-left",
		priority = 15,
		properties = { BackgroundTransparency = 0.45 },
	},
	{
		selector = ".ui-menu-slice.ui-menu-fade-right",
		priority = 15,
		properties = { BackgroundTransparency = 0.45 },
	},
	{
		selector = ".ui-menu-slice::UIStroke",
		priority = 0,
		properties = {
			Color = "$Border",
			Thickness = "$StrokeThin",
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		},
	},
	{ selector = ".ui-menu-slice:Hover", priority = 10, properties = { BackgroundColor3 = "$Accent" } },
	-- A ring or fan item's focus ring (round its button and label) follows the button's shape: a
	-- pill round a round button, a rounded box round a squircle or square one
	{
		selector = ".ui-menu-item-ring.ui-menu-squircle >> .ui-part-ring-corner",
		priority = 5,
		properties = { CornerRadius = UDim.new(0, 17 + Menu.itemRingPad) },
	},
	{
		selector = ".ui-menu-item-ring.ui-menu-squircle.ui-menu-lg >> .ui-part-ring-corner",
		priority = 6,
		properties = { CornerRadius = UDim.new(0, 22 + Menu.itemRingPad) },
	},
	-- size = "lg": larger text on rows, labels and initials
	{
		selector = ".ui-menu-item.ui-menu-lg >> .ui-menu-item-label",
		priority = 5,
		properties = { TextSize = "$TextBase" },
	},
	{
		selector = ".ui-menu-slice.ui-menu-lg >> .ui-menu-caption",
		priority = 5,
		properties = { TextSize = "$TextBase" },
	},
	{
		selector = ".ui-menu-slice.ui-menu-lg >> .ui-menu-slice-mark",
		priority = 5,
		properties = { TextSize = "$TextBase" },
	},
	{
		selector = ".ui-menu-item-ring.ui-menu-square >> .ui-part-ring-corner",
		priority = 5,
		properties = { CornerRadius = "$RadiusMd" },
	},
	{
		selector = ".ui-menu-item-ring.ui-menu-sharp >> .ui-part-ring-corner",
		priority = 5,
		properties = { CornerRadius = UDim.new(0, 0) },
	},
	{ selector = ".ui-menu-slice.ui-disabled", priority = 30, properties = { BackgroundTransparency = 0.5 } },
	{
		selector = ".ui-menu-slice-mark",
		priority = 0,
		properties = {
			BackgroundTransparency = 1,
			TextColor3 = "$PopoverForeground",
			FontFace = "$FontSansSemibold",
			TextSize = "$TextSm",
		},
	},
	{
		selector = ".ui-menu-caption",
		priority = 0,
		properties = {
			BackgroundColor3 = "$Popover",
			BackgroundTransparency = 0.1,
			TextColor3 = "$PopoverForeground",
			FontFace = "$FontSansMedium",
			TextSize = "$TextSm",
		},
	},
	{ selector = ".ui-menu-caption::UICorner", priority = 0, properties = { CornerRadius = "$RadiusSm" } },
	{
		selector = ".ui-menu-caption::UIPadding",
		priority = 0,
		properties = { PaddingLeft = "$Space1", PaddingRight = "$Space1" },
	},
	{ selector = ".ui-menu-caption.ui-disabled", priority = 30, properties = { TextTransparency = 0.5 } },
	-- A fan's labels are pills beside their buttons
	{
		selector = ".ui-menu-caption.ui-menu-caption-pill::UICorner",
		priority = 10,
		properties = { CornerRadius = UDim.new(0.5, 0) },
	},
	{
		selector = ".ui-menu-caption.ui-menu-caption-pill::UIPadding",
		priority = 10,
		properties = {
			PaddingLeft = "$Space3",
			PaddingRight = "$Space3",
			PaddingTop = "$Space1",
			PaddingBottom = "$Space1",
		},
	},
} :: { Component.Rule }

local spec: Component.Spec = {
	kind = "menu",
	defaults = { open = false, visible = true },
	rules = Menu.rules,
	render = function(h)
		local p: Component.Props = h.props
		local app = h.app
		local open = h:ref("open")
		local entries: { Entry } = p._menuEntries
		local count = #entries
		local variant = Composables.useResponsive(app, p.variant or "list") :: () -> string
		h.variant = variant
		local shape = Composables.useResponsive(app, p.shape or "round") :: () -> string
		h.shape = shape
		local sizeName = Composables.useResponsive(app, p.size or "md") :: () -> string
		h.size = sizeName
		local function large(): boolean
			return sizeName() == "lg"
		end
		local function sliceSize(): number
			return Menu.sliceSizes[sizeName()] or Menu.sliceSize
		end
		local function captionRoom(): number
			return Menu.captionRoom + (if large() then Menu.captionGrow else 0)
		end
		local function isList(): boolean
			return variant() == "list"
		end
		local function isRing(): boolean
			return not isList()
		end
		local isScroll = p.scroll == true
		local isWrap = isScroll and p.wrap == true
		local orientation = Composables.useResponsive(app, p.orientation or "horizontal") :: () -> string
		h.orientation = orientation
		local maxVisibleVal =
			Composables.useResponsive(app, p.maxVisible or Menu.scrollMaxVisible) :: () -> number
		local tileSizeVal: (() -> Vector2)? = if p.tileSize ~= nil
			then Composables.useResponsive(app, p.tileSize) :: () -> Vector2
			else nil
		local function isArcScroll(): boolean
			return variant() == "arc" and isScroll
		end
		h._isArcScroll = isArcScroll
		local function tileDim(): Vector2
			if tileSizeVal then
				return Reactive.toValue(tileSizeVal()) :: Vector2
			end
			local s = sliceSize()
			return Vector2.new(s, s)
		end
		local function visibleLimit(): number
			return math.min(count, math.max(1, math.floor(Reactive.toValue(maxVisibleVal()) :: number)))
		end
		local function firstUsable(): number
			for index, item in entries do
				if not offOf(item) then
					return index
				end
			end
			return 1
		end
		local function indexOfValue(): number
			if p.value ~= nil then
				local target = Reactive.toValue(p.value)
				for index, item in entries do
					if item.value == target and not offOf(item) then
						return index
					end
				end
			end
			return firstUsable()
		end
		local function wrapsLayout(): boolean
			return isWrap and count > visibleLimit()
		end
		local function centeredWindow(target: number): number
			local visible = visibleLimit()
			if wrapsLayout() then
				return target - math.floor((visible - 1) / 2)
			end
			local maxStart = math.max(1, count - visible + 1)
			return math.clamp(target - math.floor((visible - 1) / 2), 1, maxStart)
		end
		local function slotFor(index: number, offset: number, visible: number): number
			if wrapsLayout() then
				local mid = (visible + 1) / 2
				local centerItem = offset + mid - 1
				local raw = (index - centerItem) % count
				if raw > count / 2 then
					raw -= count
				end
				return mid + raw
			end
			return index - offset + 1
		end
		local initial = indexOfValue()
		local activeIndex = Reactive.ref(initial)
		local windowStart = Reactive.ref(
			if p.value ~= nil
				then centeredWindow(initial)
				else Menu.scrollWindow(initial, 1, count, visibleLimit())
		)
		local scrollSpeed = p.scrollSpeed or Menu.scrollSpeed
		local scrollDamping = p.scrollDamping or Menu.scrollDamping
		local fadeMargin = if p.fadeMargin ~= nil then p.fadeMargin else Menu.scrollFadeMargin
		local scrollOffset: () -> number = if isScroll
			then Animate.spring(windowStart, scrollSpeed, scrollDamping) :: any
			else windowStart
		local arcParams = Reactive.ref({
			visible = visibleLimit(),
			step = Menu.sliceSize + Menu.scrollArcGap,
			radius = Menu.fanRadius,
			up = -1,
			isVertical = false,
			bend = 1,
			start = 0,
		})
		h.activeIndex = activeIndex
		h.windowStart = windowStart
		local heightMd = Composables.useMetric(app, "ControlMd")
		local heightLg = Composables.useMetric(app, "ControlLg")
		local function height(): number
			return if large() then heightLg() else heightMd()
		end

		-- The ring's radius: by item count, so neighbours never overlap. A label sits under
		-- each button, so neighbours stay a button and a label apart.
		local function radius(): number
			if p.radius then
				return p.radius
			end
			local gap = sliceSize() + captionRoom() + 8
			if variant() == "arc" then
				return Menu.fanRadius
			end
			return math.max(80, math.ceil(gap / 2 / math.sin(math.pi / math.max(count, 2))))
		end
		local function extent(): number
			return radius() + sliceSize() / 2 + captionRoom()
		end
		-- Where each round button sits around the centre; set when it is placed.
		local points = Reactive.ref(Menu.ring(count, 80) :: { Vector2 })

		local overlayRef: Reactive.Ref<Overlay.Overlay?> = Reactive.ref(nil :: Overlay.Overlay?)
		-- What the overlay, focus and "open" follow: true once it is open and its presence is built
		-- (and a write to it writes `open`). Set below, before anything is built
		local shown: Reactive.Ref<boolean> = open
		h.presentation = function(): string?
			local overlay = overlayRef()
			return if overlay then overlay.presentation() else nil
		end
		-- The root's one instance: where the menu sits in its parent (its overlay floats in the portal)
		local root = Element.new("Frame", {
			Name = "Menu",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(0, 0),
			Visible = h:ref("visible"),
		}) :: Frame

		-- The presence (ADR 0050): the overlay, the list or ring and every row and button, built on
		-- the first open (or when made, mount = "immediate"), in its own scope (Core/Deferred)
		local function presence()
			-- The list.
			local rows = {}
			local makeRow: (index: number, item: Entry) -> ()
			local makeSlice: (index: number, item: Entry) -> ()
			local listFrame = Element.new("Frame", {
				Name = "Items",
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				Component.list({ Padding = UDim.new(0, 2) }) :: any,
			})
			-- When any item has an icon, every label starts after the icon's column.
			local hasIcon = false
			for _, item in entries do
				if item.icon then
					hasIcon = true
				end
			end
			local function indent(): number
				return if not hasIcon then 0 elseif large() then 28 else 24
			end
			local function makeRows()
				for index, item in entries do
					makeRow(index, item)
				end
			end
			function makeRow(index: number, item: Entry)
				local function off(): boolean
					return offOf(item)
				end
				local function usable(): boolean
					return isList() and not offOf(item)
				end
				local hintRoom = if item.hint then 56 else 0
				local row = Element.new("TextButton", {
					Name = `Item{index}`,
					LayoutOrder = index,
					Text = "",
					AutoButtonColor = false,
					Size = function(): UDim2
						return UDim2.new(1, 0, 0, height())
					end,
					Visible = isList,
					Interactable = usable,
					Selectable = usable,
					Tags = { "ui-menu-item" :: any, ["ui-disabled"] = off, ["ui-menu-lg"] = large },
					[ACTIVATED] = function()
						h:select(item.value)
					end,
					Element.new("TextLabel", {
						Name = "Label",
						Position = function(): UDim2
							return UDim2.fromOffset(indent(), 0)
						end,
						Size = function(): UDim2
							return UDim2.new(1, -(indent() + hintRoom), 1, 0)
						end,
						TextXAlignment = Enum.TextXAlignment.Left,
						TextTruncate = Enum.TextTruncate.AtEnd,
						Text = function(): string
							return textOf(item)
						end,
						Tags = { "ui-menu-item-label" :: any, ["ui-disabled"] = off },
					}),
				})
				if item.icon then
					local icon = Icon.new({
						app = app,
						icon = item.icon,
						size = function(): string
							return if large() then "md" else "sm"
						end,
						name = "Icon",
					})
					icon.Instance.AnchorPoint = Vector2.new(0, 0.5)
					icon.Instance.Position = UDim2.fromScale(0, 0.5)
					icon.Instance.Parent = row
				end
				if item.hint then
					local kbd = Kbd.new({ app = app, action = item.hint, variant = "mono" })
					kbd.Instance.AnchorPoint = Vector2.new(1, 0.5)
					kbd.Instance.Position = UDim2.fromScale(1, 0.5)
					kbd.Instance.Parent = row
				end
				row.Parent = listFrame
				rows[index] = row
			end

			-- The list is at least as wide as its widest row needs (label, icon column, key, padding),
			-- so a label never ends in an ellipsis however large the game styles its type. Measured
			-- with the label's styled font and size, again whenever its style changes.
			local fitWidth = Reactive.ref(0)
			local measuring = false
			local function measureRows()
				if measuring then
					return
				end
				measuring = true
				task.defer(function()
					measuring = false
					-- Destroyed, or its rows taken away (keep = false), before this ran
					if h.destroyed or #rows == 0 then
						return
					end
					local widest = 0
					for index, row in rows do
						local label = row:FindFirstChild("Label") :: TextLabel?
						if label and label.Text ~= "" then
							local ok, bounds = pcall(function(): Vector2
								local params = Instance.new("GetTextBoundsParams")
								params.Text = label.Text
								params.Font = (label :: any):GetStyled("FontFace")
								params.Size = (label :: any):GetStyled("TextSize")
								params.Width = math.huge
								return TextService:GetTextBoundsAsync(params)
							end)
							if ok then
								local hintRoom = if entries[index].hint then 56 else 0
								widest = math.max(widest, bounds.X + indent() + hintRoom)
							end
						end
					end
					-- The row's padding (Space2 each side) and a little air, so rounding never truncates
					local pad = Component.space(app, "Space2", 8).Offset
					fitWidth(math.ceil(widest + pad * 2 + 8))
				end)
			end
			local function watchRows()
				for _, row in rows do
					local label = row:FindFirstChild("Label")
					if label then
						pcall(function()
							(label :: any).StyledPropertiesChanged:Connect(measureRows)
						end)
					end
				end
				measureRows()
			end

			-- A fan's label that changes size while it is open (a label that follows the game) places
			-- it again, at most once a frame. Its first show is measured by the overlay (ADR 0050, 6).
			local replacing = false
			local function replace()
				if replacing or variant() ~= "arc" then
					return
				end
				replacing = true
				task.defer(function()
					replacing = false
					-- A deferred task: nothing tracks this read
					local overlay = overlayRef()
					if overlay and not h.destroyed then
						overlay.place()
					end
				end)
			end
			local function isDrawer(): boolean
				local overlay = overlayRef()
				return overlay ~= nil and overlay.presentation() == "drawer"
			end
			local padSmall = Component.space(app, "Space1", 4).Offset
			local padLarge = Component.space(app, "Space4", 16).Offset
			local list = ScrollArea.new({
				app = app,
				name = "List",
				scrollbar = "auto",
				visible = isList,
				maxHeight = function(): number
					local overlay = overlayRef()
					if not overlay then
						return math.huge
					end
					local pad = if isDrawer() then padLarge else padSmall
					return math.max(0, overlay.maxHeight() - pad * 2 - overlay.safeBottom())
				end,
				children = { listFrame },
			})

			-- The ring or arc. A fan's buttons tilt along its curve, with their labels beside them
			-- (left or right); a ring's labels sit below. Set when it is placed.
			local tilts = Reactive.ref({} :: { number })
			-- Where the arrows go from each fan button (empty for a ring: the engine and the stick)
			local links = Reactive.ref({} :: { FanLink })
			local labelSide = Reactive.ref("below")
			local fanSize = Reactive.ref(Vector2.zero)
			local slices = {}
			local captions = {}
			local swipeConsumed = false
			local casHandledShoulder = false
			local function stepActive(delta: number)
				if count == 0 or delta == 0 then
					return
				end
				local dir = if delta > 0 then 1 else -1
				local current: number = Reactive.peek(activeIndex) :: any
				local nextIndex = current
				local stepsTaken = 0
				if isWrap and count > 1 then
					local cursor = current
					for stepCount = 1, count do
						cursor = ((cursor - 1 + dir) % count) + 1
						if not offOf(entries[cursor]) then
							nextIndex = cursor
							stepsTaken = stepCount
							break
						end
					end
				else
					local cursor = current + dir
					while cursor >= 1 and cursor <= count do
						if not offOf(entries[cursor]) then
							nextIndex = cursor
							break
						end
						cursor += dir
					end
				end
				activeIndex(nextIndex)
				local prevStart: number = Reactive.peek(windowStart) :: any
				if wrapsLayout() then
					if stepsTaken > 0 then
						windowStart(prevStart + dir * stepsTaken)
					end
				else
					windowStart(Menu.scrollWindow(nextIndex, prevStart, count, visibleLimit()))
				end
				local isShown: boolean = Reactive.peek(shown) :: any
				if isShown == true and slices[nextIndex] and app.input then
					app.input:focus(slices[nextIndex])
				end
			end
			h._stepActive = stepActive
			h._casHandledShoulder = function(): boolean
				return casHandledShoulder
			end
			local ringFrame = Element.new("Frame", {
				Name = "Ring",
				BackgroundTransparency = 1,
				Visible = isRing,
				Size = function(): UDim2
					if not isRing() then
						return UDim2.fromOffset(0, 0)
					elseif variant() == "arc" then
						local size = fanSize()
						return UDim2.fromOffset(math.ceil(size.X), math.ceil(size.Y))
					end
					local side = math.ceil(extent() * 2)
					return UDim2.fromOffset(side, side)
				end,
			})
			local function makeSlices()
				for index, item in entries do
					makeSlice(index, item)
				end
			end
			function makeSlice(index: number, item: Entry)
				local hasCustom = item.content ~= nil or p.renderItem ~= nil
				local function off(): boolean
					return offOf(item)
				end
				local function inWindow(): boolean
					if not isArcScroll() then
						return true
					end
					local start = windowStart()
					return index >= start and index <= start + visibleLimit() - 1
				end
				local function usable(): boolean
					return isRing() and inWindow() and not offOf(item)
				end
				local function onPick()
					if swipeConsumed then
						swipeConsumed = false
						return
					end
					h:select(item.value)
				end
				local function slicePos(): Vector2
					if isArcScroll() then
						local pr = arcParams()
						local slot = slotFor(index, scrollOffset(), pr.visible)
						local pos = scrollArcSlot(
							slot,
							pr.visible,
							pr.step,
							pr.radius,
							pr.up,
							pr.isVertical,
							pr.bend,
							pr.start
						)
						return pos
					end
					return points()[index] or Vector2.zero
				end
				local function sliceRot(): number
					if variant() ~= "arc" then
						return 0
					end
					if isArcScroll() then
						local pr = arcParams()
						local slot = slotFor(index, scrollOffset(), pr.visible)
						local _, tilt = scrollArcSlot(
							slot,
							pr.visible,
							pr.step,
							pr.radius,
							pr.up,
							pr.isVertical,
							pr.bend,
							pr.start
						)
						return tilt
					end
					return tilts()[index] or 0
				end
				local animScale = if isScroll
					then Animate.spring(function(): number
						return if isArcScroll() and activeIndex() == index then 1.07 else 1
					end, 9, 0.85)
					else nil
				local function visibleInArc(): boolean
					if not isRing() then
						return false
					end
					if not isArcScroll() then
						return true
					end
					local margin = math.clamp(Reactive.toValue(fadeMargin) :: number, 0, 1)
					local visible = visibleLimit()
					local slot = slotFor(index, scrollOffset(), visible)
					return slot > (1 - margin) and slot < (visible + margin)
				end
				local slice = Element.new("TextButton", {
					Name = `Slice{index}`,
					Text = "",
					AutoButtonColor = false,
					AnchorPoint = Vector2.new(0.5, 0.5),
					ZIndex = function(): number
						return if isArcScroll() and activeIndex() == index then 2 else 1
					end,
					Size = function(): UDim2
						local dim = tileDim()
						return UDim2.fromOffset(dim.X, dim.Y)
					end,
					Position = function(): UDim2
						local at = slicePos()
						return UDim2.new(0.5, math.floor(at.X + 0.5), 0.5, math.floor(at.Y + 0.5))
					end,
					Rotation = sliceRot,
					Visible = visibleInArc,
					-- A fan walks in item order, also across its curves (Menu.fanLinks)
					NextSelectionUp = function(): GuiObject?
						if isArcScroll() then
							return slices[index]
						end
						local link = links()[index]
						return link and slices[link.up]
					end,
					NextSelectionDown = function(): GuiObject?
						if isArcScroll() then
							return slices[index]
						end
						local link = links()[index]
						return link and slices[link.down]
					end,
					NextSelectionLeft = function(): GuiObject?
						if isArcScroll() then
							return slices[index]
						end
						local link = links()[index]
						return link and slices[link.left]
					end,
					NextSelectionRight = function(): GuiObject?
						if isArcScroll() then
							return slices[index]
						end
						local link = links()[index]
						return link and slices[link.right]
					end,
					Interactable = usable,
					Selectable = usable,
					-- Its focus ring goes round the whole item, button and label (the ItemRing below)
					Tags = {
						"ui-menu-slice" :: any,
						"ui-ring-host",
						["ui-disabled"] = off,
						["ui-menu-lg"] = large,
						["ui-menu-squircle"] = function(): boolean
							return shape() == "squircle"
						end,
						["ui-menu-square"] = function(): boolean
							return shape() == "square"
						end,
						["ui-menu-sharp"] = function(): boolean
							return shape() == "sharp"
						end,
						["ui-menu-active"] = function(): boolean
							return isArcScroll() and activeIndex() == index
						end,
						["ui-menu-fade-left"] = function(): boolean
							return isArcScroll() and windowStart() > 1 and index == windowStart()
						end,
						["ui-menu-fade-right"] = function(): boolean
							local start = windowStart()
							local lim = visibleLimit()
							return isArcScroll() and (start + lim - 1) < count and index == start + lim - 1
						end,
					},
					[ACTIVATED] = onPick,
				})
				if hasCustom then
					local built = if p.renderItem
						then p.renderItem(item, index, slice)
						elseif type(item.content) == "function" then item.content(item, slice)
						else item.content
					if typeof(built) == "Instance" then
						(built :: Instance).Parent = slice
					end
					local pad = Menu.itemRingPad
					Element.hydrate(Component.partRing(app), {
						Name = "ItemRing",
						AnchorPoint = Vector2.zero,
						Position = UDim2.fromOffset(-pad, -pad),
						Size = UDim2.new(1, pad * 2, 1, pad * 2),
						Tags = {
							"ui-menu-item-ring" :: any,
							["ui-menu-lg"] = large,
							["ui-menu-squircle"] = function(): boolean
								return shape() == "squircle"
							end,
							["ui-menu-square"] = function(): boolean
								return shape() == "square"
							end,
							["ui-menu-sharp"] = function(): boolean
								return shape() == "sharp"
							end,
						},
						Parent = slice,
					})
					Element.new("TextButton", {
						Name = "Hit",
						Text = "",
						AutoButtonColor = false,
						BackgroundTransparency = 1,
						BorderSizePixel = 0,
						Selectable = false,
						Interactable = usable,
						ZIndex = 3,
						Position = UDim2.fromScale(0, 0),
						Size = UDim2.fromScale(1, 1),
						[ACTIVATED] = onPick,
						Parent = slice,
					})
				else
					local function beside(): boolean
						return labelSide() ~= "below"
					end
					captions[index] = Element.new("TextLabel", {
						Name = "Caption",
						AnchorPoint = function(): Vector2
							local side = labelSide()
							return if side == "left"
								then Vector2.new(1, 0.5)
								elseif side == "right" then Vector2.new(0, 0.5)
								else Vector2.new(0.5, 0)
						end,
						Position = function(): UDim2
							local side = labelSide()
							return if side == "left"
								then UDim2.new(0, -Menu.captionGap, 0.5, 0)
								elseif side == "right" then UDim2.new(1, Menu.captionGap, 0.5, 0)
								else UDim2.new(0.5, 0, 1, Menu.captionDrop)
						end,
						-- A pill beside its button is as tall as its text (and padding), so a game's
						-- theme can give it any text size
						Size = function(): UDim2
							return UDim2.fromOffset(0, if beside() then 0 elseif large() then 24 else 20)
						end,
						AutomaticSize = function(): Enum.AutomaticSize
							return if beside() then Enum.AutomaticSize.XY else Enum.AutomaticSize.X
						end,
						Text = function(): string
							return textOf(item)
						end,
						Tags = {
							"ui-menu-caption" :: any,
							["ui-disabled"] = off,
							["ui-menu-caption-pill"] = beside,
						},
						Parent = slice,
					})

					-- The item's focus ring (Component.partRing), round the button and its label. The label's
					-- size is measured in the button's own units: a UIScale above scales AbsoluteSize, not offsets.
					local caption = captions[index]
					local captionSize = Reactive.ref(Vector2.zero)
					local function measure()
						local base = tileDim().X
						local scale = if base > 0 then slice.AbsoluteSize.X / base else 0
						captionSize(if scale > 0 then caption.AbsoluteSize / scale else caption.AbsoluteSize)
					end
					caption:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
						measure()
						replace()
					end)
					measure()
					local function itemBounds(): (Vector2, Vector2)
						return Menu.itemBounds(labelSide(), sliceSize(), captionSize(), Menu.itemRingPad)
					end
					Element.hydrate(Component.partRing(app), {
						Name = "ItemRing",
						AnchorPoint = Vector2.zero,
						Position = function(): UDim2
							local at = itemBounds()
							return UDim2.fromOffset(math.floor(at.X), math.floor(at.Y))
						end,
						Size = function(): UDim2
							local _, size = itemBounds()
							return UDim2.fromOffset(math.ceil(size.X), math.ceil(size.Y))
						end,
						Tags = {
							"ui-menu-item-ring" :: any,
							["ui-menu-lg"] = large,
							["ui-menu-squircle"] = function(): boolean
								return shape() == "squircle"
							end,
							["ui-menu-square"] = function(): boolean
								return shape() == "square"
							end,
							["ui-menu-sharp"] = function(): boolean
								return shape() == "sharp"
							end,
						},
						Parent = slice,
					})
					-- The whole item takes a press, as its focus ring shows it: the button, its label and the
					-- gap between them. Clear, never selected itself (the button is what focus lands on).
					Element.new("TextButton", {
						Name = "Hit",
						Text = "",
						AutoButtonColor = false,
						BackgroundTransparency = 1,
						BorderSizePixel = 0,
						Selectable = false,
						Interactable = usable,
						ZIndex = 3,
						Position = function(): UDim2
							local at = itemBounds()
							return UDim2.fromOffset(math.floor(at.X), math.floor(at.Y))
						end,
						Size = function(): UDim2
							local _, size = itemBounds()
							return UDim2.fromOffset(math.ceil(size.X), math.ceil(size.Y))
						end,
						[ACTIVATED] = onPick,
						Parent = slice,
					})
					if item.icon then
						local icon = Icon.new({
							app = app,
							icon = item.icon,
							size = function(): number
								return if large() then 32 else 24
							end,
							name = "Icon",
						})
						icon.Instance.AnchorPoint = Vector2.new(0.5, 0.5)
						icon.Instance.Position = UDim2.fromScale(0.5, 0.5)
						icon.Instance.Parent = slice
					else
						Element.new("TextLabel", {
							Name = "Mark",
							Size = UDim2.fromScale(1, 1),
							Text = function(): string
								return initials(textOf(item))
							end,
							Tags = { "ui-menu-slice-mark" :: any },
							Parent = slice,
						})
					end
				end
				if animScale then
					Element.new("UIScale", {
						Name = "ActiveScale",
						Scale = animScale,
						Parent = slice,
					})
				end
				slice.Parent = ringFrame
				slices[index] = slice
			end

			local content = Element.new("Frame", {
				Name = "Content",
				Size = UDim2.fromOffset(0, 0),
				AutomaticSize = Enum.AutomaticSize.XY,
				-- A list takes every press on it; a ring or a fan only on its buttons and labels, so a
				-- press in a gap (or on the anchor under it) reaches the scrim and closes it
				Active = isList,
				Tags = {
					"ui-menu-content" :: any,
					["ui-menu-ring"] = isRing,
					["ui-menu-drawer"] = function(): boolean
						return isList() and isDrawer()
					end,
				},
				Element.new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }),
				list.Instance,
				ringFrame,
			}) :: Frame
			h.content = content

			-- The rows and buttons
			makeRows()
			makeSlices()
			h.items, h.slices = rows, slices
			watchRows()

			local overlay = Overlay.use(app, {
				open = shown,
				content = content,
				-- Built as it opens: its first show waits off the screen for its labels (ADR 0050, 6)
				measureFirst = true,
				returnFocus = p.returnFocus,
				presentation = function(): string
					return if isList() then "auto" else "popup"
				end,
				prefer = "popup",
				anchor = p.anchor,
				side = p.side or "auto",
				align = p.align,
				width = function(): number
					return math.max(p.width or 220, fitWidth())
				end,
				name = "Menu",
				-- A ring or a fan is buttons with gaps between them: a press in a gap (or on the anchor
				-- under it) is outside it and closes it, as a list's outside presses do
				solid = isList,
				tags = { "ui-menu-overlay" },
				id = h.id,
				place = function(_presentation: string, input: Overlay.PlaceInput): Overlay.Placement?
					if isList() then
						return nil
					end
					local view = input.view
					local anchor = input.anchor
					local center = if anchor then anchor.position + anchor.size / 2 else view / 2
					local r = radius()
					if variant() == "radial" then
						points(Menu.ring(count, r))
						tilts({})
						links({})
						labelSide("below")
						center = if anchor
							then Menu.around(center, anchor.size, extent(), view, Overlay.margin)
							else Menu.fit(center, extent(), view, Overlay.margin)
					elseif isArcScroll() then
						local dim = tileDim()
						local visible = visibleLimit()
						local isVertical = orientation() == "vertical"
						if isVertical then
							local up = if center.Y > view.Y / 2 then -1 else 1
							h._arcUp = up
							local labelsLeft = if p.toward == "left"
								then true
								elseif p.toward == "right" then false
								else center.X >= view.X / 2
							local bend = if labelsLeft then 1 else -1
							local start = (if anchor then anchor.size.Y / 2 else 0) + 12 + dim.Y / 2
							local room = if up < 0
								then center.Y - Overlay.margin
								else view.Y - Overlay.margin - center.Y
							local maxSpan = math.max(dim.Y, room - start - dim.Y / 2)
							local step = if visible > 1
								then math.min(dim.Y + Menu.scrollArcGap, maxSpan / (visible - 1))
								else dim.Y + Menu.scrollArcGap
							local arcPoints, arcTilts = Menu.fan(visible, start, step, r, up, bend)
							arcParams({
								visible = visible,
								step = step,
								radius = r,
								up = up,
								isVertical = true,
								bend = bend,
								start = start,
							})
							points(arcPoints)
							tilts(arcTilts)
							links({})
							labelSide(if labelsLeft then "left" else "right")
							local pad = {
								left = dim.X / 2,
								right = dim.X / 2,
								top = dim.Y / 2,
								bottom = dim.Y / 2,
							}
							center += Menu.nudge(center, arcPoints, pad, view, Overlay.margin)
							local reach = Vector2.zero
							for _, point in arcPoints do
								reach = reach:Max(Vector2.new(math.abs(point.X), math.abs(point.Y)))
							end
							fanSize(Vector2.new(reach.X + dim.X / 2, reach.Y + dim.Y / 2) * 2)
						else
							local up = if center.Y > view.Y / 2 then -1 else 1
							local maxSpan = math.max(dim.X, view.X - Overlay.margin * 2 - dim.X)
							local step = if visible > 1
								then math.min(dim.X + Menu.scrollArcGap, maxSpan / (visible - 1))
								else dim.X + Menu.scrollArcGap
							local arcPoints, arcTilts = Menu.scrollArc(visible, step, r, up, "horizontal")
							arcParams({
								visible = visible,
								step = step,
								radius = r,
								up = up,
								isVertical = false,
								bend = 1,
								start = 0,
							})
							points(arcPoints)
							tilts(arcTilts)
							links({})
							labelSide("below")
							local maxDrop = 0
							for _, point in arcPoints do
								maxDrop = math.max(maxDrop, if up < 0 then point.Y else -point.Y)
							end
							local anchorHalfY = if anchor then anchor.size.Y / 2 else 0
							local originY = center.Y + up * (anchorHalfY + 12 + dim.Y / 2 + maxDrop)
							local origin = Vector2.new(center.X, originY)
							local pad = {
								left = dim.X / 2,
								right = dim.X / 2,
								top = dim.Y / 2,
								bottom = dim.Y / 2,
							}
							origin += Menu.nudge(origin, arcPoints, pad, view, Overlay.margin)
							center = origin
							local reach = Vector2.zero
							for _, point in arcPoints do
								reach = reach:Max(Vector2.new(math.abs(point.X), math.abs(point.Y)))
							end
							fanSize(Vector2.new(reach.X + dim.X / 2, reach.Y + dim.Y / 2) * 2)
						end
					else
						-- Up from an anchor in the lower half, down from one in the upper half; labels
						-- on the side toward the middle, the curve bending away from them.
						local up = if center.Y > view.Y / 2 then -1 else 1
						local labelsLeft = if p.toward == "left"
							then true
							elseif p.toward == "right" then false
							else center.X >= view.X / 2
						local size = sliceSize()
						local start = (if anchor then anchor.size.Y / 2 else 0) + 12 + size / 2
						local step = size + Menu.fanGap
						-- Labels measured in the menu's own units: a UIScale above scales AbsoluteSize
						local shown = if slices[1] then slices[1].AbsoluteSize.X / size else 0
						-- Too many for the screen's height: the fan wraps into curves side by side, the
						-- next one past the labels of the last (its own labels, not the whole menu's)
						local room = if up < 0
							then center.Y - Overlay.margin
							else view.Y - Overlay.margin - center.Y
						local rows = Menu.fanRows(count, room, start, step, size)
						local curveRoom: { number } = {}
						for index, item in entries do
							local curve = (index - 1) // math.max(1, rows) + 1
							local measured = captions[index].AbsoluteSize.X / (if shown > 0 then shown else 1)
							curveRoom[curve] =
								math.max(curveRoom[curve] or 0, measured, #textOf(item) * 8 + 24)
						end
						local steps: { number } = {}
						for curve, width in curveRoom do
							curveRoom[curve] = width + 10
							steps[curve] = size + curveRoom[curve] + Menu.fanCurveGap
						end
						-- The outer labels: the last curve's
						local labelRoom = curveRoom[#curveRoom] or 10
						local fan, tilt =
							Menu.fan(count, start, step, r, up, if labelsLeft then 1 else -1, rows, steps)
						points(fan)
						tilts(tilt)
						local usable = {}
						for index, item in entries do
							usable[index] = not offOf(item)
						end
						links(Menu.fanLinks(count, rows, up, not labelsLeft, usable))
						labelSide(if labelsLeft then "left" else "right")
						local pad = {
							left = size / 2 + (if labelsLeft then labelRoom else 0),
							right = size / 2 + (if labelsLeft then 0 else labelRoom),
							top = size / 2,
							bottom = size / 2,
						}
						center += Menu.nudge(center, fan, pad, view, Overlay.margin)
						-- The frame around the centre covers every button and label.
						local reach = Vector2.zero
						for _, point in fan do
							reach = reach:Max(Vector2.new(math.abs(point.X), math.abs(point.Y)))
						end
						fanSize(Vector2.new(reach.X + size / 2 + labelRoom, reach.Y + size / 2) * 2)
					end
					return {
						anchorPoint = Vector2.new(0.5, 0.5),
						position = UDim2.fromOffset(math.floor(center.X + 0.5), math.floor(center.Y + 0.5)),
						maxHeight = view.Y,
					}
				end,
				defaultFocus = function()
					local set = if isList() then rows else slices
					if isArcScroll() then
						local current: number = Reactive.peek(activeIndex) :: any
						if entries[current] and not offOf(entries[current]) then
							return set[current]
						end
					end
					for index, item in entries do
						if not offOf(item) then
							return set[index]
						end
					end
					return nil
				end,
			})
			overlayRef(overlay)
			Parts.own(h, overlay.root)
			Component.claimSelection(app, overlay.root)

			-- The stick points at a round button while a ring is open (a fan is a stack: up and down
			-- walk it).
			Composables.useWhile(function(): boolean
				return shown() == true and variant() == "radial"
			end, function()
				return UserInputService.InputChanged:Connect(function(input: InputObject)
					if input.KeyCode ~= Enum.KeyCode.Thumbstick1 then
						return
					end
					local index =
						Menu.pick(Vector2.new(input.Position.X, -input.Position.Y), Menu.angles(points()))
					if index and not offOf(entries[index]) and app.input then
						app.input:focus(slices[index])
					end
				end)
			end)

			-- Scrolling arc input: mouse wheel, touch swipes, and LB/RB capture while open.
			Composables.useWhile(function(): boolean
				return shown() == true and isArcScroll()
			end, function()
				if p.value ~= nil then
					local idx = indexOfValue()
					activeIndex(idx)
					windowStart(centeredWindow(idx))
				end
				local sinkName = `LucyMenuShoulder_{h.id}`
				pcall(function()
					ContextActionService:BindActionAtPriority(
						sinkName,
						function(_name: string, state: Enum.UserInputState, input: InputObject)
							if state == Enum.UserInputState.Begin then
								casHandledShoulder = true
								task.defer(function()
									casHandledShoulder = false
								end)
								stepActive(if input.KeyCode == Enum.KeyCode.ButtonL1 then -1 else 1)
							end
							return Enum.ContextActionResult.Sink
						end,
						false,
						Enum.ContextActionPriority.High.Value + 50,
						Enum.KeyCode.ButtonL1,
						Enum.KeyCode.ButtonR1
					)
				end)
				local touchOrigin: Vector2? = nil
				local beganConn = UserInputService.InputBegan:Connect(function(input: InputObject)
					if input.UserInputType == Enum.UserInputType.Touch then
						touchOrigin = Vector2.new(input.Position.X, input.Position.Y)
						swipeConsumed = false
					end
				end)
				local changedConn = UserInputService.InputChanged:Connect(function(input: InputObject)
					if input.UserInputType == Enum.UserInputType.MouseWheel then
						if input.Position.Z > 0 then
							stepActive(-1)
						elseif input.Position.Z < 0 then
							stepActive(1)
						end
					elseif input.UserInputType == Enum.UserInputType.Touch and touchOrigin ~= nil then
						local isVertical = orientation() == "vertical"
						local delta = if isVertical
							then input.Position.Y - touchOrigin.Y
							else input.Position.X - touchOrigin.X
						if math.abs(delta) >= Menu.scrollSwipeStep then
							swipeConsumed = true
							stepActive(if delta > 0 then -1 else 1)
							touchOrigin = Vector2.new(input.Position.X, input.Position.Y)
						end
					end
				end)
				local endedConn = UserInputService.InputEnded:Connect(function(input: InputObject)
					if input.UserInputType == Enum.UserInputType.Touch then
						touchOrigin = nil
					end
				end)
				return function()
					pcall(function()
						ContextActionService:UnbindAction(sinkName)
					end)
					beganConn:Disconnect()
					changedConn:Disconnect()
					endedConn:Disconnect()
				end
			end)
		end

		local part = Deferred.new(h, {
			slots = { root },
			keep = p._menuKeep,
			build = function()
				presence()
				if p.onBuild then
					p.onBuild(h)
				end
			end,
			-- keep = false: the overlay floats in the portal, so it goes by hand; the rest with the scope
			removed = function()
				local overlay = Reactive.peek(overlayRef) :: any
				overlayRef(nil)
				if overlay then
					overlay.root:Destroy()
				end
				h.items, h.slices, h.content = nil, nil, nil
			end,
		})
		h._part = part
		shown = part:follow(open, {
			visible = function(): boolean
				local overlay = overlayRef()
				return overlay ~= nil and overlay.visible()
			end,
		})

		Reactive.watch(shown, function(isOpen, previous)
			if previous ~= nil and (isOpen == true) ~= (previous == true) then
				h:emit(if isOpen then "open" else "close")
			end
		end, { immediate = true })

		return root
	end,
}

function Menu.new(props: { [string]: any }?)
	local given: { [string]: any } = table.clone(props or {})
	check("variant", Menu.variants, given.variant or "list")
	check("shape", Menu.shapes, given.shape or "round")
	check("size", Menu.sizes, given.size or "md")
	check("toward", Menu.towards, given.toward or "auto")
	check("orientation", Menu.orientations, given.orientation or "horizontal")
	given._menuEntries = normalize(given.items)
	given._menuMount, given._menuKeep = Deferred.mode(given, "Menu")
	if given.onBuild ~= nil and type(given.onBuild) ~= "function" then
		error(`[Lucy] Menu: onBuild is a function, not "{tostring(given.onBuild)}"`, 0)
	end
	local handle = Component.mount(spec, given)
	function handle.open(h)
		h:set("open", true)
	end
	function handle.close(h)
		h:set("open", false)
	end
	function handle.toggle(h)
		h:set("open", not h:get("open"))
	end
	-- The player picked `value`: report it, emit select and close. A disabled or unknown
	-- item is ignored.
	function handle.select(h, value: any)
		if h.destroyed then
			return
		end
		for _, item in h.props._menuEntries do
			if item.value == value then
				if offOf(item) then
					return
				end
				h:emit("select", value)
				if h.props.onSelect then
					h.props.onSelect(value, h)
				end
				h:close()
				return
			end
		end
	end
	-- Moves through items in a scrolling arc without selecting.
	function handle.step(h, delta: number)
		if not h.destroyed and h._stepActive then
			h._stepActive(delta)
		end
	end
	-- LB / RB while a scrolling arc is open (InputManager.shoulder).
	function handle.shoulder(h, step: number): boolean
		if h.destroyed or h:get("open") ~= true or not (h._isArcScroll and h._isArcScroll()) then
			return false
		end
		if h._casHandledShoulder and h._casHandledShoulder() then
			return true
		end
		if h._stepActive then
			h._stepActive(step)
		end
		return true
	end
	-- Arrows or D-pad while a scrolling arc is open (InputManager.nudge).
	function handle.nudge(h, dx: number, dy: number): boolean
		if h.destroyed or h:get("open") ~= true or not (h._isArcScroll and h._isArcScroll()) then
			return false
		end
		local isVertical = h.orientation and h.orientation() == "vertical"
		local step = 0
		if isVertical and dy ~= 0 then
			local up = h._arcUp or -1
			step = if dy < 0 then -up else up
		elseif not isVertical and dx ~= 0 then
			step = if dx < 0 then -1 else 1
		end
		if step == 0 then
			return false
		end
		if h._stepActive then
			h._stepActive(step)
		end
		return true
	end
	-- Builds the rows and buttons now, without opening. Nothing happens once they are built.
	function handle.build(h)
		if not h.destroyed and h._part then
			h._part:build()
		end
	end
	-- The handle is finished: the presence is built now with mount = "immediate", or if it starts
	-- open
	local part = handle._part
	if given._menuMount == "immediate" then
		part:build()
	end
	part:start(handle:ref("open"))
	-- Warmed ahead: preload, trigger, ahead and warm() (ADR 0051)
	Deferred.anticipate(handle, given, "Menu")
	return handle
end

Component.define(spec)

return Menu
