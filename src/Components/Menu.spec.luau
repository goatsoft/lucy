return function()
	local Menu = require(script.Parent.Menu)
	local Composables = require(script.Parent.Parent.Composables)
	local Reactive = require(script.Parent.Parent.Core.Reactive)
	local Element = require(script.Parent.Parent.Core.Element)
	local Harness = require(script.Parent.Parent.Testing.Harness)
	local Overlay = require(script.Parent.Parent.Core.Overlay)

	local function near(a: Vector2, b: Vector2): boolean
		return (a - b).Magnitude < 0.5
	end

	describe("geometry", function()
		it("puts a ring's items around a circle, the first at the top, clockwise", function()
			local points = Menu.ring(4, 100)
			expect(#points).to.equal(4)
			expect(near(points[1], Vector2.new(0, -100))).to.equal(true)
			expect(near(points[2], Vector2.new(100, 0))).to.equal(true)
			expect(near(points[3], Vector2.new(0, 100))).to.equal(true)
			expect(near(points[4], Vector2.new(-100, 0))).to.equal(true)
		end)

		it("stacks a fan's items along a gentle curve, a step apart, tilting more as it goes", function()
			-- rising and bending right, like a dock's stack
			local points, tilts = Menu.fan(3, 50, 60, 1000, -1, 1)
			expect(#points).to.equal(3)
			expect(points[1].Y).to.be.near(-50, 0.1)
			for i = 2, 3 do
				expect(points[i].Y < points[i - 1].Y).to.equal(true)
				expect(points[i].X > points[i - 1].X).to.equal(true)
				expect(tilts[i] > tilts[i - 1]).to.equal(true)
				expect((points[i] - points[i - 1]).Magnitude).to.be.near(60, 0.5)
			end
			expect(tilts[1] > 0).to.equal(true)

			-- dropping and bending left mirrors it
			local down = Menu.fan(3, 50, 60, 1000, 1, -1)
			expect(near(down[3], Vector2.new(-points[3].X, -points[3].Y))).to.equal(true)
		end)

		it("wraps a fan too tall for the screen into curves side by side, toward its labels", function()
			-- all fit: one curve
			expect(Menu.fanRows(8, 1000, 50, 82, 72)).to.equal(8)
			-- room for 4 (50 + 3 * 82 + 36 = 332): two curves of 4
			expect(Menu.fanRows(8, 340, 50, 82, 72)).to.equal(4)
			-- room for 3: three curves (3, 3 and 2)
			expect(Menu.fanRows(8, 260, 50, 82, 72)).to.equal(3)
			-- no room at all still puts one a curve
			expect(Menu.fanRows(3, 0, 50, 82, 72)).to.equal(1)

			-- bending right, the second curve sits to the left, level with the first
			local points, tilts = Menu.fan(6, 50, 60, 1000, -1, 1, 3, 200)
			local one = Menu.fan(3, 50, 60, 1000, -1, 1)
			for row = 1, 3 do
				expect(near(points[row], one[row])).to.equal(true)
				expect(near(points[row + 3], one[row] - Vector2.new(200, 0))).to.equal(true)
				expect(tilts[row + 3]).to.be.near(tilts[row], 0.01)
			end

			-- a step a curve: each curve only as far past the last as that one's labels need
			local stepped = Menu.fan(9, 50, 60, 1000, -1, 1, 3, { 120, 300 })
			for row = 1, 3 do
				expect(near(stepped[row + 3], one[row] - Vector2.new(120, 0))).to.equal(true)
				expect(near(stepped[row + 6], one[row] - Vector2.new(420, 0))).to.equal(true)
			end
		end)

		it("walks a fan in item order, across its curves too, past disabled items", function()
			-- one rising curve of 3: up walks away from the anchor, wrapping; left and right stay
			local one = Menu.fanLinks(3, 3, -1, true, {})
			expect(one[1].up).to.equal(2)
			expect(one[3].up).to.equal(1)
			expect(one[1].down).to.equal(3)
			expect(one[2].left).to.equal(2)
			expect(one[2].right).to.equal(2)

			-- 7 rising in curves of 3, running right: the top of a curve goes on to the next
			local wrapped = Menu.fanLinks(7, 3, -1, true, {})
			expect(wrapped[3].up).to.equal(4)
			expect(wrapped[4].down).to.equal(3)
			expect(wrapped[2].right).to.equal(5)
			expect(wrapped[5].left).to.equal(2)
			-- the short last curve: level with row 3 is its last button
			expect(wrapped[6].right).to.equal(7)
			expect(wrapped[2].left).to.equal(2)

			-- dropping, curves running left: mirrored
			local down = Menu.fanLinks(6, 3, 1, false, {})
			expect(down[1].down).to.equal(2)
			expect(down[1].left).to.equal(4)

			-- disabled items are passed over
			local skip = Menu.fanLinks(4, 4, -1, true, { true, false, true, true })
			expect(skip[1].up).to.equal(3)
			expect(skip[3].down).to.equal(1)
		end)

		it("finds the direction toward the middle of the screen", function()
			local view = Vector2.new(800, 600)
			local corner = Menu.toward(Vector2.new(760, 560), view)
			expect(corner > -180 and corner < -90).to.equal(true)
			expect(math.abs(Menu.toward(Vector2.new(400, 20), view) - 90) < 1).to.equal(true)
			expect(math.abs(Menu.toward(Vector2.new(20, 300), view)) < 1).to.equal(true)
		end)

		it("moves a ring's centre in until the whole ring is on screen", function()
			local view = Vector2.new(800, 600)
			expect(Menu.fit(Vector2.new(20, 300), 100, view, 8)).to.equal(Vector2.new(108, 300))
			expect(Menu.fit(Vector2.new(790, 590), 100, view, 8)).to.equal(Vector2.new(692, 492))
			expect(Menu.fit(Vector2.new(400, 300), 100, view, 8)).to.equal(Vector2.new(400, 300))
		end)

		it("nudges points that spill off the screen back on, and leaves the rest", function()
			local view = Vector2.new(800, 600)
			local points = { Vector2.new(-50, 0), Vector2.new(50, 40) }
			-- a label of 100 to the left of each point
			local pad = { left = 110, right = 10, top = 10, bottom = 10 }
			expect(Menu.nudge(Vector2.new(400, 300), points, pad, view, 8)).to.equal(Vector2.zero)
			-- the lower point would end at 550 + 40 + 10 = 600
			expect(Menu.nudge(Vector2.new(400, 550), points, pad, view, 8)).to.equal(
				Vector2.new(0, 592 - 600)
			)
			-- the left point's label would start at 150 - 50 - 110 = -10
			expect(Menu.nudge(Vector2.new(150, 300), points, pad, view, 8)).to.equal(Vector2.new(18, 0))
		end)

		it("opens a ring around an anchor that has room, and clear of one by the edge", function()
			local view = Vector2.new(800, 600)
			local size = Vector2.new(100, 40)
			expect(Menu.around(Vector2.new(400, 300), size, 100, view, 8)).to.equal(Vector2.new(400, 300))

			local button = Vector2.new(400, 570)
			local center = Menu.around(button, size, 100, view, 8)
			expect(center.X).to.be.near(400, 0.01)
			-- the whole ring sits above the button's top edge
			expect(center.Y + 100 <= button.Y - size.Y / 2).to.equal(true)
		end)

		it("bounds a ring button and its label, beside it or under it, with room around", function()
			-- A 56 button, a 60x20 label beside it (10 away) or under it (4 away), 6 of room, and
			-- twice that past the label's far end, so the ring never runs into the label's text
			local at, size = Menu.itemBounds("right", 56, Vector2.new(60, 20), 6)
			expect(at).to.equal(Vector2.new(-6, -6))
			expect(size).to.equal(Vector2.new(56 + 10 + 60 + 18, 56 + 12))

			at, size = Menu.itemBounds("left", 56, Vector2.new(60, 20), 6)
			expect(at).to.equal(Vector2.new(-10 - 60 - 12, -6))
			expect(size).to.equal(Vector2.new(60 + 10 + 56 + 18, 56 + 12))

			-- Under it: a wide label sets the width, centred on the button
			at, size = Menu.itemBounds("below", 56, Vector2.new(80, 20), 6)
			expect(at).to.equal(Vector2.new(-12 - 6, -6))
			expect(size).to.equal(Vector2.new(80 + 12, 56 + 4 + 20 + 18))

			-- A label taller than the button sets the height beside it
			at, size = Menu.itemBounds("right", 56, Vector2.new(60, 80), 0)
			expect(at).to.equal(Vector2.new(0, -12))
			expect(size).to.equal(Vector2.new(126, 80))
		end)

		it("picks the item a stick points at, and nothing for a small push", function()
			local angles = Menu.angles(Menu.ring(4, 100))
			-- screen directions: x right, y down
			expect(Menu.pick(Vector2.new(0, -1), angles)).to.equal(1)
			expect(Menu.pick(Vector2.new(0.9, 0.2), angles)).to.equal(2)
			expect(Menu.pick(Vector2.new(-1, 0.1), angles)).to.equal(4)
			expect(Menu.pick(Vector2.new(0.2, 0.1), angles)).to.equal(nil)
		end)
	end)

	describe("component", function()
		local app, cleanup, gui
		beforeEach(function()
			app, cleanup = Harness.app({ theme = "light" })
			gui = Harness.mount(app)
		end)
		afterEach(function()
			cleanup()
		end)

		local ITEMS = {
			{ value = "dj", label = "DJ request" },
			{ value = "lab", label = "The Lab" },
			{ value = "items", label = "Items", disabled = true },
			{ value = "exit", label = "Exit" },
		}

		local function make(props: { [string]: any }?)
			local p = table.clone(props or {})
			p.app = app
			p.items = p.items or ITEMS
			p.Parent = gui
			return Menu.new(p)
		end

		it("keeps open in state, opens into the modal layer and closes on back", function()
			local menu = make({ id = "club" })
			expect(app.state:get("ui.club.open")).to.equal(false)
			menu:open()
			expect(app.state:get("ui.club.open")).to.equal(true)
			expect(menu.content:IsDescendantOf(app:portal("modal"))).to.equal(true)
			expect(app.input:back()).to.equal(true)
			expect(menu:get("open")).to.equal(false)
		end)

		it("gives focus back to its anchor on close, or to nothing with returnFocus false", function()
			local trigger = Instance.new("TextButton")
			trigger.Position = UDim2.fromOffset(0, 400)
			trigger.Parent = gui
			app.input:setMode("gamepad")
			app.input:focus(trigger)
			local menu = make({ id = "back", anchor = trigger })
			menu:open()
			expect(app.input:focused()).never.to.equal(trigger)
			menu:close()
			expect(app.input:focused()).to.equal(trigger)

			local hud = make({ id = "hud", anchor = trigger, returnFocus = false })
			hud:open()
			expect(app.input:focused()).never.to.equal(trigger)
			hud:close()
			expect(app.input:focused()).to.equal(nil)
		end)

		it("picks an item: reports it, emits select and closes", function()
			local picked, events = {}, {}
			local function on(name: string)
				return function(_, value)
					table.insert(events, if value == nil then name else `{name}:{tostring(value)}`)
				end
			end
			local scope = Reactive.effectScope(true)
			local menu = scope:run(function()
				Composables.useUiSound(app, { open = on("open"), close = on("close"), select = on("select") })
				return make({
					onSelect = function(value)
						table.insert(picked, value)
					end,
				})
			end)
			menu:open()
			menu:select("lab")
			expect(picked[1]).to.equal("lab")
			expect(menu:get("open")).to.equal(false)
			expect(table.concat(events, " ")).to.equal("open select:lab close")
			scope:stop()
		end)

		it("ignores a disabled item and an unknown value", function()
			local picked = {}
			local menu = make({
				onSelect = function(value)
					table.insert(picked, value)
				end,
			})
			menu:open()
			menu:select("items")
			menu:select("nope")
			expect(#picked).to.equal(0)
			expect(menu:get("open")).to.equal(true)
		end)

		it("follows an item's label, icon and disabled when they are refs or getters", function()
			local inShow = Reactive.ref(false)
			local picked = {}
			local menu = make({
				variant = "arc",
				items = {
					{
						value = "show",
						label = function()
							return if inShow() then "Leave show" else "Join show"
						end,
						icon = function()
							return if inShow() then "lucy:minus" else "lucy:plus"
						end,
					},
					{ value = "practice", label = "Practice", disabled = inShow },
				},
				onSelect = function(value)
					table.insert(picked, value)
				end,
			})
			menu:build()
			local slice, caption = menu.slices[1], nil
			for _, d in slice:GetDescendants() do
				if d:IsA("TextLabel") and d:HasTag("ui-menu-caption") then
					caption = d
				end
			end
			expect(caption.Text).to.equal("Join show")
			inShow(true)
			expect(menu.slices[1]).to.equal(slice) -- the same menu, not made again
			expect(caption.Text).to.equal("Leave show")
			expect(menu.slices[2]:HasTag("ui-disabled")).to.equal(true)
			menu:open()
			menu:select("practice")
			expect(#picked).to.equal(0)
			inShow(false)
			menu:select("practice")
			expect(picked[1]).to.equal("practice")
		end)

		it("is a list popup with mouse and a drawer on touch", function()
			local menu = make()
			menu:open()
			expect(menu.presentation()).to.equal("popup")
			menu:close()
			app.input:setMode("touch")
			menu:open()
			expect(menu.presentation()).to.equal("drawer")
		end)

		it("never turns a ring or an arc into a drawer", function()
			app.input:setMode("touch")
			local ring = make({ variant = "radial" })
			ring:open()
			expect(ring.presentation()).to.equal("popup")
			local fan = make({ variant = "arc" })
			fan:open()
			expect(fan.presentation()).to.equal("popup")
		end)

		it("lets presses between a ring's or a fan's buttons close it, a list's never", function()
			-- The box round a fan reaches over its anchor and, on a phone, past the screen: a catcher
			-- that size took every press, so neither the anchor nor a press outside closed it
			local anchor = Instance.new("TextButton")
			anchor.Size = UDim2.fromOffset(120, 40)
			anchor.Position = UDim2.new(0.5, -60, 1, -60)
			anchor.Parent = gui
			for _, variant in { "arc", "radial" } do
				local menu = make({ variant = variant, anchor = anchor })
				menu:open()
				Harness.flush()
				task.wait()
				local root = menu.content.Parent :: Instance
				local sink = root:FindFirstChild("ContentSink") :: GuiObject?
				expect(sink == nil or not sink.Visible).to.equal(true)
				-- Its box passes a press in a gap on to the scrim behind it
				expect(menu.content.Active).to.equal(false)
				menu:close()
			end
			local list = make({ variant = "list", anchor = anchor })
			list:open()
			Harness.flush()
			task.wait()
			local sink = (list.content.Parent :: Instance):FindFirstChild("ContentSink") :: GuiObject?
			expect(sink ~= nil and sink.Visible).to.equal(true)
			expect(list.content.Active).to.equal(true)
			list:close()
		end)

		it("shows the rows for a list and the slices for a ring or arc", function()
			local menu = make({ variant = "radial" })
			menu:open()
			expect(#menu.slices).to.equal(4)
			expect(menu.slices[1].Visible).to.equal(true)
			expect(menu.items[1].Visible).to.equal(false)
			expect(menu.slices[3].Selectable).to.equal(false) -- disabled
		end)

		it("rings a whole ring or arc item, its button and its label, when it has focus", function()
			local menu = make({ variant = "arc", shape = "squircle" })
			menu:open()
			local slice = menu.slices[1]
			-- The button's own ring hides (ui-ring-host) and the item's shows
			expect(slice:HasTag("ui-ring-host")).to.equal(true)
			local ring = slice:FindFirstChild("ItemRing") :: Frame
			expect(ring).to.be.ok()
			expect(ring:HasTag("ui-part-ring")).to.equal(true)
			expect(ring:HasTag("ui-menu-item-ring")).to.equal(true)
			expect(ring:HasTag("ui-menu-squircle")).to.equal(true)
			expect(ring.Selectable).to.equal(false)
			-- It reaches past the button, toward its label
			expect(ring.Size.X.Offset > Menu.sliceSize).to.equal(true)
		end)

		it("takes a press anywhere its focus ring shows, label and all", function()
			local picked = nil
			local menu = make({
				variant = "arc",
				onSelect = function(value)
					picked = value
				end,
			})
			menu:open()
			local slice = menu.slices[1]
			local hit = slice:FindFirstChild("Hit") :: TextButton
			local ring = slice:FindFirstChild("ItemRing") :: Frame
			expect(hit).to.be.ok()
			expect(hit.Selectable).to.equal(false)
			expect(hit.Size).to.equal(ring.Size)
			expect(hit.Position).to.equal(ring.Position)
			-- What a click on it runs (the same as Enter on keyboard)
			local run = Element.activator(hit) :: () -> ()
			expect(run).to.be.ok()
			run()
			expect(picked).to.equal(menu.props._menuEntries[1].value)
		end)

		it("follows a responsive variant as the input changes", function()
			local menu = make({ variant = { gamepad = "radial", touch = "arc", default = "list" } })
			expect(menu.variant()).to.equal("list")
			app.input:setMode("gamepad")
			expect(menu.variant()).to.equal("radial")
			app.input:setMode("touch")
			expect(menu.variant()).to.equal("arc")
		end)

		it("rejects an unknown variant", function()
			expect(function()
				make({ variant = "spiral" })
			end).to.throw()
		end)

		it("shapes the round buttons, round unless told, and follows a responsive shape", function()
			local round = make({ variant = "radial" })
			round:build()
			expect(round.shape()).to.equal("round")
			expect(round.slices[1]:HasTag("ui-menu-squircle")).to.equal(false)
			expect(round.slices[1]:HasTag("ui-menu-square")).to.equal(false)

			local shaped = make({ variant = "radial", shape = { gamepad = "squircle", default = "square" } })
			shaped:build()
			expect(shaped.slices[1]:HasTag("ui-menu-square")).to.equal(true)
			app.input:setMode("gamepad")
			expect(shaped.shape()).to.equal("squircle")
			expect(shaped.slices[1]:HasTag("ui-menu-squircle")).to.equal(true)
			expect(shaped.slices[1]:HasTag("ui-menu-square")).to.equal(false)
		end)

		it("sizes its items like a button: md unless told, lg taller rows and bigger ring buttons", function()
			local md = make({ variant = "radial" })
			md:build()
			expect(md.size()).to.equal("md")
			expect(md.slices[1].Size.X.Offset).to.equal(Menu.sliceSizes.md)
			expect(md.items[1].Size.Y.Offset).to.equal(app.theme:resolve("ControlMd").Y.Offset)
			expect(md.items[1]:HasTag("ui-menu-lg")).to.equal(false)

			local lg = make({ variant = "radial", size = { gamepad = "lg", default = "md" } })
			lg:build()
			expect(lg.size()).to.equal("md")
			app.input:setMode("gamepad")
			expect(lg.size()).to.equal("lg")
			expect(lg.slices[1].Size.X.Offset).to.equal(Menu.sliceSizes.lg)
			expect(lg.items[1].Size.Y.Offset).to.equal(app.theme:resolve("ControlLg").Y.Offset)
			expect(lg.items[1]:HasTag("ui-menu-lg")).to.equal(true)
			expect(lg.slices[1]:HasTag("ui-menu-lg")).to.equal(true)
			expect(Menu.sliceSizes.lg > Menu.sliceSizes.md).to.equal(true)
		end)

		it("grows a list to fit its widest label, so no label ends in an ellipsis", function()
			if not Harness.laysOutLive() then
				return -- TextFits and the placed width are measured: live layout only (Harness.laysOutLive)
			end
			local menu = make({
				id = "wide",
				items = {
					{ value = "long", label = "A menu label far too long for the usual width" },
					{ value = "short", label = "Exit" },
				},
			})
			menu:open()
			local label = menu.items[1]:FindFirstChild("Label") :: TextLabel
			for _ = 1, 60 do
				if label.TextFits and menu.content.AbsoluteSize.X > 220 then
					break
				end
				task.wait()
			end
			expect(label.TextFits).to.equal(true)
			menu:close()
		end)

		it("rejects an unknown size", function()
			expect(function()
				make({ size = "xl" })
			end).to.throw()
		end)

		it("rejects an unknown shape", function()
			expect(function()
				make({ shape = "star" })
			end).to.throw()
		end)

		describe("building its rows (mount)", function()
			-- The rows and round buttons the menu holds now
			local function made(menu: any): number
				if not menu.content then
					return 0
				end
				local count = 0
				for _, d in menu.content:GetDescendants() do
					if d:HasTag("ui-menu-item") or d:HasTag("ui-menu-slice") then
						count += 1
					end
				end
				return count
			end

			it("builds its rows and buttons the first time it opens, and keeps them", function()
				local menu = make({ id = "lazy" })
				-- Nothing of it floats yet: no overlay in the portal (ADR 0050)
				expect(menu.content).to.equal(nil)
				local floating = 0
				for _, child in app:portal("modal"):GetChildren() do
					if child:IsA("GuiObject") then
						floating += 1
					end
				end
				expect(floating).to.equal(0)
				expect(menu.items).to.equal(nil)
				expect(menu.slices).to.equal(nil)
				expect(made(menu)).to.equal(0)
				menu:open()
				expect(#menu.items).to.equal(4)
				expect(#menu.slices).to.equal(4)
				expect(made(menu)).to.equal(8)
				local first = menu.items[1]
				menu:close()
				menu:open()
				expect(menu.items[1]).to.equal(first)
				expect(made(menu)).to.equal(8)
			end)

			it("has its rows before anything hears it open, and focuses the first usable one", function()
				app.input:setMode("gamepad")
				local seen = nil
				local menu
				local scope = Reactive.effectScope(true)
				menu = scope:run(function()
					Composables.useUiSound(app, {
						open = function()
							seen = if menu.slices then #menu.slices else 0
						end,
					})
					return make({ variant = "radial" })
				end)
				menu:open()
				expect(seen).to.equal(4)
				expect(app.input:focused()).to.equal(menu.slices[1])
				scope:stop()
			end)

			it("builds them all at once with mount = immediate", function()
				local menu = make({ mount = "immediate" })
				expect(#menu.items).to.equal(4)
				expect(made(menu)).to.equal(8)
			end)

			it("builds them ahead with build, without opening", function()
				local menu = make()
				menu:build()
				expect(#menu.slices).to.equal(4)
				expect(menu:get("open")).to.equal(false)
				local first = menu.slices[1]
				menu:build()
				expect(menu.slices[1]).to.equal(first)
				expect(made(menu)).to.equal(8)
			end)

			it("takes them away once closed with keep = false, and builds them on the next open", function()
				local menu = make({ keep = false })
				menu:open()
				local first = menu.items[1]
				menu:close()
				Harness.flush()
				expect(menu.items).to.equal(nil)
				expect(menu.slices).to.equal(nil)
				expect(first.Parent).to.equal(nil)
				expect(made(menu)).to.equal(0)
				menu:open()
				expect(#menu.items).to.equal(4)
				expect(menu.items[1]).never.to.equal(first)
				expect(made(menu)).to.equal(8)
			end)

			it("hands onBuild the menu once its rows exist, each time it builds them", function()
				local counts = {}
				local menu = make({
					keep = false,
					onBuild = function(m)
						table.insert(counts, #m.items + #m.slices)
					end,
				})
				expect(#counts).to.equal(0)
				menu:open()
				expect(counts[1]).to.equal(8)
				menu:close()
				Harness.flush()
				menu:open()
				expect(#counts).to.equal(2)

				local now = {}
				make({
					mount = "immediate",
					onBuild = function(m)
						table.insert(now, #m.slices)
					end,
				})
				expect(now[1]).to.equal(4)
			end)

			it("places a fan again once its labels are measured", function()
				if not Harness.laysOutLive() then
					return -- labels are measured: live layout only (Harness.laysOutLive)
				end
				local anchor = Instance.new("TextButton")
				anchor.Size = UDim2.fromOffset(120, 40)
				anchor.Position = UDim2.new(0.5, -60, 1, -60)
				anchor.Parent = gui
				local function placed(props: { [string]: any }): Vector2
					local menu = make(props)
					menu:open()
					for _ = 1, 10 do
						task.wait()
					end
					local size = menu.content.AbsoluteSize
					menu:destroy()
					return size
				end
				local items = {
					{ value = "a", label = "A label long enough to measure" },
					{ value = "b", label = "B" },
				}
				local built = placed({ variant = "arc", anchor = anchor, items = items, mount = "immediate" })
				local lazy = placed({ variant = "arc", anchor = anchor, items = items })
				expect((lazy - built).Magnitude < 1).to.equal(true)
			end)

			it("keeps a fan off the screen until its labels are measured, on its first show", function()
				-- A frame drawn, the Heartbeat after it and what that defers
				local function nextFrame()
					local RunService = game:GetService("RunService")
					if RunService:IsClient() then
						RunService.RenderStepped:Wait()
					end
					RunService.Heartbeat:Wait()
					task.wait()
				end
				local function onScreen(menu: any): boolean
					return menu.content.Position ~= Overlay.offscreen
				end
				local menu = make({ variant = "arc" })
				menu:open()
				expect(onScreen(menu)).to.equal(false)
				nextFrame()
				expect(onScreen(menu)).to.equal(true)
				-- Kept: the next open shows it at once
				menu:close()
				menu:open()
				expect(onScreen(menu)).to.equal(true)

				-- Built ahead: still measured on its first show
				local ahead = make({ variant = "radial" })
				ahead:build()
				ahead:open()
				expect(onScreen(ahead)).to.equal(false)
				nextFrame()
				expect(onScreen(ahead)).to.equal(true)

				-- Built with the menu: measured on its first show the same way (ADR 0050, 6)
				local now = make({ variant = "arc", mount = "immediate" })
				now:open()
				expect(onScreen(now)).to.equal(false)
				nextFrame()
				expect(onScreen(now)).to.equal(true)
			end)

			it("refuses keep with mount = immediate, an unknown mount and a bad onBuild", function()
				expect(function()
					make({ mount = "immediate", keep = false })
				end).to.throw()
				expect(function()
					make({ mount = "later" })
				end).to.throw()
				expect(function()
					make({ onBuild = true })
				end).to.throw()
			end)
		end)

		describe("scrolling arc", function()
			local function nineItems(): { any }
				local list = {}
				for i = 1, 9 do
					table.insert(list, {
						value = `weapon_{i}`,
						label = `Weapon {i} Extended Tactical Loadout Name`,
					})
				end
				return list
			end

			it("places slots symmetrically on a centered horizontal arc", function()
				local points, tilts = Menu.scrollArc(5, 100, 900, -1)
				expect(#points).to.equal(5)
				expect(#tilts).to.equal(5)
				-- Center slot is at (0, 0) with 0 tilt
				expect(near(points[3], Vector2.zero)).to.equal(true)
				expect(tilts[3]).to.be.near(0, 0.01)
				-- Symmetric left and right, outer tiles sit lower than the center (Y > 0)
				expect(points[1].X).to.be.near(-points[5].X, 0.1)
				expect(points[1].Y).to.be.near(points[5].Y, 0.1)
				expect(points[1].Y > points[2].Y).to.equal(true)
				expect(points[2].Y > points[3].Y).to.equal(true)
				expect(tilts[1] < 0 and tilts[5] > 0).to.equal(true)
				expect(tilts[1]).to.be.near(-tilts[5], 0.01)

				-- Vertical orientation spreads along Y and bows gently along X
				local vPoints, vTilts = Menu.scrollArc(5, 72, 900, -1, "vertical", 1)
				expect(#vPoints).to.equal(5)
				expect(near(vPoints[3], Vector2.zero)).to.equal(true)
				expect(vTilts[3]).to.be.near(0, 0.01)
				expect(vPoints[1].Y).to.be.near(-vPoints[5].Y, 0.1)
				expect(vPoints[1].X).to.be.near(vPoints[5].X, 0.1)
				expect(vPoints[1].X > vPoints[3].X).to.equal(true)
			end)

			it("computes the visible window to keep the active item in view", function()
				expect(Menu.scrollWindow(1, 1, 9, 5)).to.equal(1)
				expect(Menu.scrollWindow(5, 1, 9, 5)).to.equal(1)
				expect(Menu.scrollWindow(6, 1, 9, 5)).to.equal(2)
				expect(Menu.scrollWindow(9, 1, 9, 5)).to.equal(5)
				expect(Menu.scrollWindow(4, 5, 9, 5)).to.equal(4)
				expect(Menu.scrollWindow(1, 5, 9, 5)).to.equal(1)
			end)

			it(
				"shows at most maxVisible items, hides the rest from focus, and fades only edges with more items",
				function()
					local selected = nil
					local menu = make({
						variant = "arc",
						scroll = true,
						maxVisible = 5,
						shape = "sharp",
						tileSize = Vector2.new(96, 64),
						items = nineItems(),
						onSelect = function(value)
							selected = value
						end,
					})
					menu:open()
					Harness.flush()

					-- Only 5 items visible and focusable; items 6..9 hidden and not selectable
					expect(menu.windowStart()).to.equal(1)
					expect(menu.activeIndex()).to.equal(1)
					for i = 1, 5 do
						expect(menu.slices[i].Visible).to.equal(true)
						expect(menu.slices[i].Selectable).to.equal(true)
						expect(menu.slices[i].Interactable).to.equal(true)
						expect(menu.slices[i].Size).to.equal(UDim2.fromOffset(96, 64))
					end
					for i = 6, 9 do
						expect(menu.slices[i].Visible).to.equal(false)
						expect(menu.slices[i].Selectable).to.equal(false)
						expect(menu.slices[i].Interactable).to.equal(false)
					end

					-- At start: right edge fades, left edge does not
					expect(menu.slices[1]:HasTag("ui-menu-fade-left")).to.equal(false)
					expect(menu.slices[5]:HasTag("ui-menu-fade-right")).to.equal(true)

					-- Step right to item 6: window shifts to 2..6, both edges fade, nothing selected
					for _ = 1, 5 do
						menu:step(1)
					end
					Harness.flush()
					expect(selected).to.equal(nil)
					expect(menu:get("open")).to.equal(true)
					expect(menu.activeIndex()).to.equal(6)
					expect(menu.windowStart()).to.equal(2)
					expect(menu.slices[1].Visible).to.equal(false)
					expect(menu.slices[1].Selectable).to.equal(false)
					expect(menu.slices[2]:HasTag("ui-menu-fade-left")).to.equal(true)
					expect(menu.slices[6]:HasTag("ui-menu-fade-right")).to.equal(true)

					-- Step to the last item (9): window is 5..9, left fades, right does not
					for _ = 1, 5 do
						menu:step(1)
					end
					Harness.flush()
					expect(menu.activeIndex()).to.equal(9)
					expect(menu.windowStart()).to.equal(5)
					expect(menu.slices[5]:HasTag("ui-menu-fade-left")).to.equal(true)
					expect(menu.slices[9]:HasTag("ui-menu-fade-right")).to.equal(false)

					-- Step back to item 1: window returns to 1..5
					for _ = 1, 10 do
						menu:step(-1)
					end
					Harness.flush()
					expect(menu.activeIndex()).to.equal(1)
					expect(menu.windowStart()).to.equal(1)
					expect(menu.slices[1]:HasTag("ui-menu-fade-left")).to.equal(false)
					expect(menu.slices[5]:HasTag("ui-menu-fade-right")).to.equal(true)
				end
			)

			it("captures LB/RB only while open, moves without equipping, and cancels on back", function()
				local selected = nil
				local menu = make({
					variant = "arc",
					scroll = true,
					maxVisible = 5,
					items = nineItems(),
					onSelect = function(value)
						selected = value
					end,
				})
				-- Closed: shoulder is not captured
				expect(app.input:shoulder(1)).to.equal(false)

				menu:open()
				Harness.flush()
				app.input:focus(menu.slices[1])
				expect(app.input:shoulder(1)).to.equal(true)
				Harness.flush()
				expect(menu.activeIndex()).to.equal(2)
				expect(app.input:focused()).to.equal(menu.slices[2])
				expect(selected).to.equal(nil)

				expect(app.input:shoulder(-1)).to.equal(true)
				Harness.flush()
				expect(menu.activeIndex()).to.equal(1)
				expect(app.input:focused()).to.equal(menu.slices[1])

				-- Horizontal D-pad / Left Stick nudge moves right and left
				expect(app.input:nudge(1, 0)).to.equal(true)
				Harness.flush()
				expect(menu.activeIndex()).to.equal(2)
				expect(app.input:nudge(-1, 0)).to.equal(true)
				Harness.flush()
				expect(menu.activeIndex()).to.equal(1)

				-- Back cancels without selecting
				app.input:back()
				Harness.flush()
				expect(menu:get("open")).to.equal(false)
				expect(selected).to.equal(nil)
				-- Closed again: shoulder is no longer captured
				expect(app.input:shoulder(1)).to.equal(false)
			end)

			it("renders custom tile content and makes the whole tile selectable", function()
				local built = 0
				local selected = nil
				local items = {}
				for i = 1, 3 do
					table.insert(items, {
						value = `gun_{i}`,
						label = `Gun {i}`,
						content = function()
							built += 1
							return Element.new("Frame", {
								Name = "CustomWeaponCard",
								Size = UDim2.fromScale(1, 1),
								BackgroundTransparency = 1,
							})
						end,
					})
				end
				local menu = make({
					variant = "arc",
					scroll = true,
					maxVisible = 5,
					shape = "sharp",
					tileSize = Vector2.new(104, 68),
					items = items,
					onSelect = function(value)
						selected = value
					end,
				})
				menu:open()
				Harness.flush()
				expect(built).to.equal(3)
				expect(menu.slices[1]:FindFirstChild("CustomWeaponCard")).to.be.ok()
				-- Custom content suppresses the default Caption and Mark
				expect(menu.slices[1]:FindFirstChild("Caption")).to.equal(nil)
				expect(menu.slices[1]:FindFirstChild("Mark")).to.equal(nil)
				-- Hit button covers the whole tile
				local hit = menu.slices[1]:FindFirstChild("Hit") :: TextButton?
				expect(hit).to.be.ok()
				expect((hit :: TextButton).Size).to.equal(UDim2.fromScale(1, 1))
				-- Selecting closes and reports value
				menu:select("gun_2")
				expect(selected).to.equal("gun_2")
				expect(menu:get("open")).to.equal(false)
			end)

			it("centres and focuses the current value when opened", function()
				local current = Reactive.ref("weapon_5")
				local menu = make({
					variant = "arc",
					scroll = true,
					maxVisible = 5,
					value = current,
					items = nineItems(),
				})
				menu:open()
				Harness.flush()
				expect(menu.activeIndex()).to.equal(5)
				expect(menu.windowStart()).to.equal(3)
				menu:close()
				Harness.flush()
				current("weapon_8")
				menu:open()
				Harness.flush()
				expect(menu.activeIndex()).to.equal(8)
				expect(menu.windowStart()).to.equal(5)
			end)

			it(
				"stays centered above a bottom-center anchor on compact desktop and landscape phone",
				function()
					for _, view in { Vector2.new(800, 600), Vector2.new(667, 375) } do
						local tile = Vector2.new(96, 64)
						local anchorCenter = Vector2.new(view.X / 2, view.Y - 48)
						local anchorHalfY = 24
						local visible = 5
						local maxSpan = math.max(tile.X, view.X - Overlay.margin * 2 - tile.X)
						local step = math.min(tile.X + Menu.scrollArcGap, maxSpan / (visible - 1))
						local arcPoints = Menu.scrollArc(visible, step, Menu.fanRadius, -1)
						local maxDrop = 0
						for _, pt in arcPoints do
							maxDrop = math.max(maxDrop, pt.Y)
						end
						local origin = Vector2.new(
							anchorCenter.X,
							anchorCenter.Y - (anchorHalfY + 12 + tile.Y / 2 + maxDrop)
						)
						local pad =
							{ left = tile.X / 2, right = tile.X / 2, top = tile.Y / 2, bottom = tile.Y / 2 }
						origin += Menu.nudge(origin, arcPoints, pad, view, Overlay.margin)
						-- Centered horizontally on the anchor
						expect(origin.X).to.be.near(anchorCenter.X, 0.5)
						-- Every visible tile is inside the viewport and above the anchor
						for _, pt in arcPoints do
							local pos = origin + pt
							expect(pos.X - tile.X / 2 >= Overlay.margin - 0.5).to.equal(true)
							expect(pos.X + tile.X / 2 <= view.X - Overlay.margin + 0.5).to.equal(true)
							expect(pos.Y - tile.Y / 2 >= Overlay.margin - 0.5).to.equal(true)
							expect(pos.Y + tile.Y / 2 <= anchorCenter.Y - anchorHalfY).to.equal(true)
						end
					end
				end
			)

			it("wraps endlessly in both directions when wrap = true", function()
				local items = {}
				for i = 1, 5 do
					table.insert(items, { value = i, label = "Item " .. i })
				end
				local menu = make({
					variant = "arc",
					scroll = true,
					wrap = true,
					maxVisible = 3,
					value = 5,
					items = items,
				})
				menu:open()
				Harness.flush()
				expect(menu.activeIndex()).to.equal(5)
				-- Stepping right from the last item wraps smoothly to 1
				menu:step(1)
				Harness.flush()
				expect(menu.activeIndex()).to.equal(1)
				-- Stepping left from 1 wraps smoothly back to 5
				menu:step(-1)
				Harness.flush()
				expect(menu.activeIndex()).to.equal(5)
			end)

			it("keeps window steady when wrap = true and count <= maxVisible (e.g. 2 items)", function()
				local menu = make({
					variant = "arc",
					scroll = true,
					wrap = true,
					maxVisible = 3,
					value = 1,
					items = {
						{ value = 1, label = "Pipe" },
						{ value = 2, label = "Pistol" },
					},
				})
				menu:open()
				Harness.flush()
				expect(menu.activeIndex()).to.equal(1)
				expect(menu.windowStart()).to.equal(1)
				menu:step(1)
				Harness.flush()
				expect(menu.activeIndex()).to.equal(2)
				expect(menu.windowStart()).to.equal(1)
				menu:step(1)
				Harness.flush()
				expect(menu.activeIndex()).to.equal(1)
				expect(menu.windowStart()).to.equal(1)
			end)
		end)
	end)
end
