return {
	group = "Components",
	description = "Conversation panel with a speaker portrait, reveal text and branching choices.",
	controls = {
		instant = true,
	},
	render = function(ctx)
		local Lucy = ctx.Lucy
		local c = ctx.controls
		local bb = Lucy.DialogueTree.blackboard({ name = "Alex", score = 40 })
		local tree = {
			id = "club_nova",
			speaker = "dj_nova",
			entry = "hub",
			nodes = {
				hub = {
					text = "Hey {name}! Ready for tonight's set at Club Lucy?",
					choices = {
						{ id = "tips", label = "Any rhythm tips?", next = "tips", variant = "default" },
						{
							id = "vip_mix",
							label = "Spin the VIP mix",
							next = "vip",
							when = function(b)
								return (b:get("score") or 0) >= 100
							end,
							locked = "disable",
							lockedReason = "Score 100+",
						},
						{ id = "leave", label = "Catch you later", close = true },
					},
				},
				tips = { text = "Stay on the beat to keep your combo climbing.", next = "hub" },
				vip = { text = "Dropping the VIP mix now!", isEnd = true },
			},
		}
		local runner = Lucy.DialogueTree.new(tree, bb)
		runner:start()
		return {
			Lucy.Dialogue.new({
				runner = runner,
				instant = c.instant,
				size = UDim2.fromOffset(620, 0),
				resolveActor = function()
					return { name = "DJ Nova", role = "Resident DJ", portrait = 1 }
				end,
			}),
		}
	end,
}
