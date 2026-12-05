return {
	group = "Components",
	title = "Menu (Scrolling Arc)",
	description = "A centered scrolling arc above a bottom-center weapon card, with nine items, long labels, rectangular sharp tiles and custom content.",
	width = 640,
	height = 360,
	controls = {
		orientation = { "horizontal", "vertical" },
		maxVisible = { default = 5, min = 3, max = 7, step = 1 },
		scrollSpeed = { default = 7, min = 2, max = 16, step = 1 },
		scrollDamping = { default = 1, min = 0.5, max = 1.5, step = 0.05 },
		fadeMargin = { default = 0.95, min = 0.1, max = 1, step = 0.05 },
		open = true,
	},
	render = function(ctx)
		local Lucy = ctx.Lucy
		local equipped = Lucy.ref("smg")

		local WEAPONS = {
			{ value = "pistol", label = "Silenced Sidearm Compact 9mm Pistol", ammo = "15 / 60" },
			{ value = "smg", label = "Suppressed Tactical Submachine Gun Mk IV", ammo = "32 / 128" },
			{ value = "shotgun", label = "Heavy Breaching Pump-Action Shotgun", ammo = "8 / 32" },
			{ value = "carbine", label = "Modular Urban Assault Carbine Rifle", ammo = "30 / 120" },
			{ value = "sniper", label = "Long-Range Precision Marksman Rifle", ammo = "5 / 25" },
			{ value = "lmg", label = "Sustained-Fire Squad Automatic Weapon", ammo = "100 / 200" },
			{ value = "launcher", label = "Multi-Purpose Concussion Grenade Launcher", ammo = "4 / 12" },
			{ value = "taser", label = "High-Voltage Close-Quarters Stun Disruptor", ammo = "2 / 6" },
			{ value = "crowbar", label = "Reinforced Titanium Vault Breaching Prybar", ammo = "INF" },
		}

		local function weaponTile(item)
			return function()
				local card = Lucy.new("Frame")({
					Name = "WeaponCard",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ClipsDescendants = true,
				})
				-- Placeholder for a 3D ViewportFrame weapon preview
				Lucy.new("Frame")({
					Name = "Preview",
					Size = UDim2.new(1, -12, 1, -28),
					Position = UDim2.fromOffset(6, 6),
					BackgroundTransparency = 0.85,
					BorderSizePixel = 0,
					Parent = card,
				})
				Lucy.new("TextLabel")({
					Name = "WeaponName",
					Size = UDim2.new(1, -8, 0, 14),
					Position = UDim2.new(0, 4, 1, -24),
					BackgroundTransparency = 1,
					Text = item.label,
					TextTruncate = Enum.TextTruncate.AtEnd,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextSize = 11,
					FontFace = Font.fromEnum(Enum.Font.GothamMedium),
					TextColor3 = Color3.fromRGB(240, 240, 245),
					Parent = card,
				})
				Lucy.new("TextLabel")({
					Name = "Ammo",
					Size = UDim2.new(1, -8, 0, 12),
					Position = UDim2.new(0, 4, 1, -12),
					BackgroundTransparency = 1,
					Text = item.ammo,
					TextXAlignment = Enum.TextXAlignment.Right,
					TextSize = 10,
					FontFace = Font.fromEnum(Enum.Font.RobotoMono),
					TextColor3 = Color3.fromRGB(180, 185, 195),
					Parent = card,
				})
				return card
			end
		end

		local items = {}
		for _, weapon in WEAPONS do
			table.insert(items, {
				value = weapon.value,
				label = weapon.label,
				content = weaponTile(weapon),
			})
		end

		local holder = Lucy.new("Frame")({
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
		})

		local current = nil
		Lucy.watch(ctx.controls.orientation, function(dir)
			if current then
				current.menu:destroy()
				current.anchor:destroy()
			end
			local anchor = Lucy.Button.new({
				text = function()
					return `Equipped: {equipped()}`
				end,
				variant = "outline",
				Parent = holder,
			})
			if dir == "vertical" then
				anchor.Instance.AnchorPoint = Vector2.new(1, 0.5)
				anchor.Instance.Position = UDim2.new(1, -16, 0.5, 0)
			else
				anchor.Instance.AnchorPoint = Vector2.new(0.5, 1)
				anchor.Instance.Position = UDim2.new(0.5, 0, 1, -16)
			end
			local menu = Lucy.Menu.new({
				items = items,
				variant = "arc",
				scroll = true,
				orientation = dir,
				value = equipped,
				maxVisible = ctx.controls.maxVisible,
				scrollSpeed = ctx.controls.scrollSpeed,
				scrollDamping = ctx.controls.scrollDamping,
				fadeMargin = ctx.controls.fadeMargin,
				shape = "sharp",
				tileSize = Vector2.new(104, 68),
				anchor = anchor,
				open = ctx.controls.open(),
				onSelect = function(value)
					equipped(value)
					ctx.app.toast(`Equipped {value}`)
				end,
				Parent = holder,
			})
			anchor.Activated:Connect(function()
				menu:toggle()
			end)
			current = { menu = menu, anchor = anchor }
		end, { immediate = true })

		Lucy.watch(ctx.controls.open, function(isOpen)
			if current then
				if isOpen then
					current.menu:open()
				else
					current.menu:close()
				end
			end
		end)

		return { holder }
	end,
}
