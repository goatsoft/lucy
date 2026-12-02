return {
	group = "Components",
	description = "Vertical list with disc, decimal, chevron or plain markers and clickable rows.",
	controls = {
		marker = { "disc", "decimal", "chevron", "none" },
	},
	render = function(ctx)
		local Lucy = ctx.Lucy
		local c = ctx.controls
		return {
			Lucy.List.new({
				marker = c.marker,
				width = UDim.new(0, 280),
				items = {
					{
						content = "Any rhythm tips?",
						variant = "primary",
						onClick = function()
							ctx.app.toast("Stay on the beat")
						end,
					},
					{
						content = {
							"Spin the VIP mix",
							Lucy.Badge.new({ text = "Score 100+", variant = "outline", size = "sm" }),
						},
						disabled = true,
						onClick = function() end,
					},
					{
						content = "Catch you later",
						onClick = function()
							ctx.app.toast("See you on the floor")
						end,
					},
				},
			}),
		}
	end,
}
