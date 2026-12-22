--[[
	NEBULA — ClickGUI + визуалы (стиль Celestial)
	Куда вставлять: LocalScript в StarterPlayer > StarterPlayerScripts
	RightShift — открыть / закрыть меню (на телефоне — кнопка "Меню")
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local Lighting = game:GetService("Lighting")

local player = Players.LocalPlayer
local CLIENT_NAME = "Nebula"
local TOGGLE_KEY = Enum.KeyCode.RightShift

local camera = workspace.CurrentCamera
while not camera do
	task.wait()
	camera = workspace.CurrentCamera
end

---------------------------------------------------------------- ТЕМЫ
local Themes = {
	{ name = "Blue / Red", a = Color3.fromRGB(64, 110, 255), b = Color3.fromRGB(235, 60, 90) },
	{ name = "Purple / Pink", a = Color3.fromRGB(150, 70, 255), b = Color3.fromRGB(255, 80, 200) },
	{ name = "Mint / Cyan", a = Color3.fromRGB(50, 230, 150), b = Color3.fromRGB(40, 170, 255) },
	{ name = "Sunset", a = Color3.fromRGB(255, 170, 50), b = Color3.fromRGB(255, 60, 90) },
}
local theme = Themes[1]
local gradients = {}
local themeListeners = {}

local WHITE = Color3.new(1, 1, 1)
local BG = Color3.fromRGB(11, 11, 13)
local PANEL = Color3.fromRGB(16, 16, 19)
local CARD_OFF = Color3.fromRGB(22, 22, 26)
local CARD_HOVER = Color3.fromRGB(30, 30, 35)
local GREY = Color3.fromRGB(150, 150, 160)

local function seq()
	return ColorSequence.new(theme.a, theme.b)
end

local function themeColor(t)
	return theme.a:Lerp(theme.b, math.clamp(t, 0, 1))
end

local function applyTheme(i)
	theme = Themes[i]
	for idx = #gradients, 1, -1 do
		local g = gradients[idx]
		if g.Parent then
			g.Color = seq()
		else
			table.remove(gradients, idx)
		end
	end
	for _, fn in ipairs(themeListeners) do
		pcall(fn)
	end
end

---------------------------------------------------------------- ХЕЛПЕРЫ UI
local function new(class, props, children)
	local inst = Instance.new(class)
	for k, v in pairs(props) do
		if k ~= "Parent" then
			inst[k] = v
		end
	end
	for _, c in ipairs(children or {}) do
		c.Parent = inst
	end
	if props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

local function corner(r)
	return new("UICorner", { CornerRadius = UDim.new(0, r) })
end

local function stroke(color, transparency, thickness)
	return new("UIStroke", {
		Color = color,
		Transparency = transparency,
		Thickness = thickness or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

local function gradient(parent, rotation)
	local g = Instance.new("UIGradient")
	g.Color = seq()
	g.Rotation = rotation or 0
	g.Parent = parent
	table.insert(gradients, g)
	return g
end

local function tween(obj, time, props, style)
	local t = TweenService:Create(obj, TweenInfo.new(time, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

---------------------------------------------------------------- ROOT
local pg = player:WaitForChild("PlayerGui")
local oldGui = pg:FindFirstChild("NebulaGui")
if oldGui then oldGui:Destroy() end
local oldFx = camera:FindFirstChild("NebulaFX")
if oldFx then oldFx:Destroy() end

local gui = new("ScreenGui", {
	Name = "NebulaGui",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 100,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = pg,
})

local fx = new("Folder", { Name = "NebulaFX", Parent = camera })

---------------------------------------------------------------- МОДУЛИ (реестр)
local Modules = {}
local arrayRefresh = nil
local fpsAvg = 60
local shownName = player.Name

local function addModule(cfg)
	cfg.enabled = false
	cfg.width = TextService:GetTextSize(cfg.name, 14, Enum.Font.GothamMedium, Vector2.new(1000, 100)).X
	table.insert(Modules, cfg)
	return cfg
end

local function setModule(m, state)
	if m.enabled == state then return end
	m.enabled = state
	local fn = state and m.onEnable or m.onDisable
	if fn then
		local ok, err = pcall(fn)
		if not ok then warn("[" .. CLIENT_NAME .. "] " .. m.name .. ": " .. tostring(err)) end
	end
	if m.setVisual then m.setVisual(state) end
	if arrayRefresh then arrayRefresh() end
end

---------------------------------------------------------------- ПЕРСОНАЖ
local function charPart(name)
	local c = player.Character
	return c and c:FindFirstChild(name)
end
local function getRoot() return charPart("HumanoidRootPart") end
local function getHead() return charPart("Head") end
local function getTorso() return charPart("UpperTorso") or charPart("Torso") end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function groundPos()
	local root = getRoot()
	if not root then return nil end
	rayParams.FilterDescendantsInstances = { player.Character, fx }
	local res = workspace:Raycast(root.Position, Vector3.new(0, -15, 0), rayParams)
	if res then
		return res.Position + Vector3.new(0, 0.06, 0)
	end
	return root.Position - Vector3.new(0, 3, 0)
end

---------------------------------------------------------------- КОЛЬЦА (из неоновых сегментов)
local function newRing(count, width)
	local parts = {}
	for i = 1, count do
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Size = Vector3.new(width, width, 0.5)
		p.Parent = fx
		parts[i] = p
	end
	return parts
end

local function updateRing(parts, center, radius, spin, width, phase)
	local n = #parts
	if n == 0 then return end
	local seg = 2 * radius * math.sin(math.pi / n) + 0.04
	for i, p in ipairs(parts) do
		local a = (i / n) * math.pi * 2 + spin
		local pos = center + Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius)
		local tangent = Vector3.new(-math.sin(a), 0, math.cos(a))
		p.Size = Vector3.new(width, width, seg)
		p.CFrame = CFrame.lookAt(pos, pos + tangent)
		p.Color = themeColor((math.sin(a + phase) + 1) / 2)
	end
end

local function destroyParts(parts)
	for _, p in ipairs(parts) do
		p:Destroy()
	end
	table.clear(parts)
end

---------------------------------------------------------------- HUD: Watermark
local watermark = new("Frame", {
	Name = "Watermark",
	Position = UDim2.new(0, 12, 0, 12),
	Size = UDim2.new(0, 220, 0, 26),
	BackgroundColor3 = PANEL,
	BackgroundTransparency = 0.1,
	BorderSizePixel = 0,
	Visible = false,
	Parent = gui,
}, { corner(6) })
local wmLine = new("Frame", {
	Position = UDim2.new(0, 6, 0, 0),
	Size = UDim2.new(1, -12, 0, 2),
	BackgroundColor3 = WHITE,
	BorderSizePixel = 0,
	Parent = watermark,
})
gradient(wmLine, 0)
local wmLabel = new("TextLabel", {
	Position = UDim2.new(0, 10, 0, 0),
	Size = UDim2.new(1, -20, 1, 0),
	BackgroundTransparency = 1,
	Text = CLIENT_NAME,
	Font = Enum.Font.GothamMedium,
	TextSize = 13,
	TextColor3 = WHITE,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = watermark,
})

local function getPing()
	local ok, v = pcall(function() return player:GetNetworkPing() end)
	if ok and v then return math.floor(v * 2000 + 0.5) end
	return 0
end

---------------------------------------------------------------- HUD: ArrayList
local arrayFrame = new("Frame", {
	Name = "ArrayList",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -12, 0, 12),
	Size = UDim2.new(0, 240, 1, -24),
	BackgroundTransparency = 1,
	Visible = false,
	Parent = gui,
}, {
	new("UIListLayout", {
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 2),
	}),
})

local entries = {}

local function createEntry(m)
	local f = new("Frame", {
		Size = UDim2.new(0, m.width + 18, 0, 20),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = arrayFrame,
	})
	local l = new("TextLabel", {
		Size = UDim2.new(1, -8, 1, 0),
		BackgroundTransparency = 1,
		Text = m.name,
		Font = Enum.Font.GothamMedium,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextTransparency = 1,
		TextColor3 = WHITE,
		Parent = f,
	})
	local bar = new("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0, 2, 1, 0),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = f,
	})
	tween(f, 0.2, { BackgroundTransparency = 0.35 })
	tween(l, 0.2, { TextTransparency = 0 })
	tween(bar, 0.2, { BackgroundTransparency = 0 })
	return { frame = f, label = l, bar = bar }
end

arrayRefresh = function()
	local list = {}
	for _, m in ipairs(Modules) do
		if m.enabled and m.showInList ~= false then
			table.insert(list, m)
		end
	end
	table.sort(list, function(a, b) return a.width > b.width end)

	local active = {}
	for i, m in ipairs(list) do
		active[m] = true
		local e = entries[m] or createEntry(m)
		entries[m] = e
		e.frame.LayoutOrder = i
		local c = themeColor((i - 1) / math.max(#list - 1, 1))
		e.label.TextColor3 = c
		e.bar.BackgroundColor3 = c
	end
	for m, e in pairs(entries) do
		if not active[m] then
			entries[m] = nil
			tween(e.frame, 0.15, { BackgroundTransparency = 1 })
			tween(e.label, 0.15, { TextTransparency = 1 })
			tween(e.bar, 0.15, { BackgroundTransparency = 1 })
			task.delay(0.2, function() e.frame:Destroy() end)
		end
	end
end
table.insert(themeListeners, function() arrayRefresh() end)

---------------------------------------------------------------- HUD: Keystrokes
local keysFrame = new("Frame", {
	Name = "Keystrokes",
	Position = UDim2.new(0, 16, 1, -150),
	Size = UDim2.new(0, 124, 0, 110),
	BackgroundTransparency = 1,
	Visible = false,
	Parent = gui,
})
local keyFrames = {}
local function makeKey(kc, text, x, y, w, h)
	local f = new("Frame", {
		Position = UDim2.new(0, x, 0, y),
		Size = UDim2.new(0, w, 0, h),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Parent = keysFrame,
	}, { corner(6) })
	new("TextLabel", {
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = text,
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = WHITE,
		Parent = f,
	})
	keyFrames[kc] = f
end
makeKey(Enum.KeyCode.W, "W", 40, 0, 36, 36)
makeKey(Enum.KeyCode.A, "A", 0, 40, 36, 36)
makeKey(Enum.KeyCode.S, "S", 40, 40, 36, 36)
makeKey(Enum.KeyCode.D, "D", 80, 40, 36, 36)
makeKey(Enum.KeyCode.Space, "SPACE", 0, 80, 116, 26)

---------------------------------------------------------------- МОДУЛИ: RENDER
local halo = {}
addModule({
	category = "Render", name = "Halo", desc = "Светящийся нимб над головой",
	onEnable = function() halo = newRing(28, 0.12) end,
	onDisable = function() destroyParts(halo) end,
	update = function(dt, t)
		local head = getHead()
		if not head then return end
		updateRing(halo, head.Position + Vector3.new(0, 1.25 + math.sin(t * 2) * 0.08, 0), 0.8, t * 1.6, 0.12, t * 2)
	end,
})

local ringsA, ringsB = {}, {}
addModule({
	category = "Render", name = "Rings", desc = "Пульсирующие кольца под ногами",
	onEnable = function()
		ringsA = newRing(48, 0.16)
		ringsB = newRing(36, 0.1)
	end,
	onDisable = function()
		destroyParts(ringsA)
		destroyParts(ringsB)
	end,
	update = function(dt, t)
		local g = groundPos()
		if not g then return end
		updateRing(ringsA, g, 3.4 + math.sin(t * 2.2) * 0.35, t * 1.2, 0.16, t * 1.5)
		updateRing(ringsB, g, 2.2, -t * 1.8, 0.1, -t * 2)
	end,
})

local wings = {}
addModule({
	category = "Render", name = "Wings", desc = "Неоновые крылья за спиной",
	onEnable = function()
		for side = -1, 1, 2 do
			for i = 1, 5 do
				local len = 3.6 - (i - 1) * 0.5
				local p = Instance.new("Part")
				p.Anchored = true
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				p.CastShadow = false
				p.Material = Enum.Material.Neon
				p.Transparency = 0.1
				p.Size = Vector3.new(0.22, len, 0.08)
				p.Parent = fx
				table.insert(wings, { part = p, side = side, i = i, len = len })
			end
		end
	end,
	onDisable = function()
		for _, w in ipairs(wings) do w.part:Destroy() end
		table.clear(wings)
	end,
	update = function(dt, t)
		local torso = getTorso()
		if not torso then return end
		local flap = math.rad(16 + 12 * math.sin(t * 3))
		for _, w in ipairs(wings) do
			local base = torso.CFrame
				* CFrame.new(w.side * 0.4, 0.45, 0.55)
				* CFrame.Angles(math.rad(14), 0, 0)
				* CFrame.Angles(0, -w.side * flap, 0)
			local theta = math.rad(18 + (w.i - 1) * 17)
			w.part.CFrame = base * CFrame.Angles(0, 0, -w.side * theta) * CFrame.new(0, w.len / 2, 0)
			w.part.Color = themeColor((w.i - 1) / 4)
		end
	end,
})

local trail, trailA0, trailA1
local function destroyTrail()
	if trail then trail:Destroy() trail = nil end
	if trailA0 then trailA0:Destroy() trailA0 = nil end
	if trailA1 then trailA1:Destroy() trailA1 = nil end
end
local function buildTrail()
	destroyTrail()
	local root = getRoot()
	if not root then return end
	trailA0 = new("Attachment", { Position = Vector3.new(0, 1, 0), Parent = root })
	trailA1 = new("Attachment", { Position = Vector3.new(0, -1.5, 0), Parent = root })
	trail = new("Trail", {
		Attachment0 = trailA0,
		Attachment1 = trailA1,
		Lifetime = 0.7,
		LightEmission = 1,
		FaceCamera = true,
		Color = seq(),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Parent = root,
	})
end
table.insert(themeListeners, function()
	if trail then trail.Color = seq() end
end)
addModule({
	category = "Render", name = "Trail", desc = "Градиентный шлейф за персонажем",
	onEnable = buildTrail,
	onDisable = destroyTrail,
	onCharacter = buildTrail,
})

local glows, glowConns = {}, {}
local function glowFor(plr)
	if plr == player then return end
	local function apply(c)
		if glows[plr] then glows[plr]:Destroy() end
		glows[plr] = new("Highlight", {
			FillTransparency = 0.6,
			OutlineTransparency = 0,
			DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
			Parent = c,
		})
	end
	if plr.Character then apply(plr.Character) end
	table.insert(glowConns, plr.CharacterAdded:Connect(apply))
end
addModule({
	category = "Render", name = "Player Glow", desc = "Подсветка игроков сквозь стены",
	onEnable = function()
		for _, plr in ipairs(Players:GetPlayers()) do glowFor(plr) end
		table.insert(glowConns, Players.PlayerAdded:Connect(glowFor))
	end,
	onDisable = function()
		for _, c in ipairs(glowConns) do c:Disconnect() end
		table.clear(glowConns)
		for _, h in pairs(glows) do h:Destroy() end
		table.clear(glows)
	end,
	update = function(dt, t)
		local c = themeColor((math.sin(t * 2) + 1) / 2)
		for _, h in pairs(glows) do
			h.FillColor = c
			h.OutlineColor = c:Lerp(WHITE, 0.5)
		end
	end,
})

---------------------------------------------------------------- МОДУЛИ: HUD
local wmAcc = 1
addModule({
	category = "HUD", name = "Watermark", desc = "Название, ник, FPS и пинг",
	showInList = false,
	onEnable = function() watermark.Visible = true end,
	onDisable = function() watermark.Visible = false end,
	update = function(dt)
		wmAcc = wmAcc + dt
		if wmAcc < 0.25 then return end
		wmAcc = 0
		local text = string.format("%s  |  %s  |  %d fps  |  %d ms", CLIENT_NAME, shownName, math.floor(fpsAvg + 0.5), getPing())
		wmLabel.Text = text
		local w = TextService:GetTextSize(text, 13, Enum.Font.GothamMedium, Vector2.new(1000, 100)).X
		watermark.Size = UDim2.new(0, w + 22, 0, 26)
	end,
})

addModule({
	category = "HUD", name = "ArrayList", desc = "Список включённых модулей справа",
	showInList = false,
	onEnable = function() arrayFrame.Visible = true end,
	onDisable = function() arrayFrame.Visible = false end,
})

addModule({
	category = "HUD", name = "Keystrokes", desc = "Отображение нажатых клавиш",
	onEnable = function() keysFrame.Visible = true end,
	onDisable = function() keysFrame.Visible = false end,
})

---------------------------------------------------------------- МОДУЛИ: PLAYER
local origFov = 70
addModule({
	category = "Player", name = "FOV Changer", desc = "Увеличивает угол обзора камеры",
	onEnable = function() origFov = workspace.CurrentCamera.FieldOfView end,
	onDisable = function() tween(workspace.CurrentCamera, 0.3, { FieldOfView = origFov }) end,
	update = function(dt)
		local cam = workspace.CurrentCamera
		cam.FieldOfView = cam.FieldOfView + (100 - cam.FieldOfView) * math.min(dt * 8, 1)
	end,
})

local lightBackup
addModule({
	category = "Player", name = "Fullbright", desc = "Убирает темноту и туман",
	onEnable = function()
		lightBackup = {
			Brightness = Lighting.Brightness,
			ClockTime = Lighting.ClockTime,
			FogEnd = Lighting.FogEnd,
			GlobalShadows = Lighting.GlobalShadows,
			Ambient = Lighting.Ambient,
			OutdoorAmbient = Lighting.OutdoorAmbient,
		}
		Lighting.Brightness = 2
		Lighting.ClockTime = 14
		Lighting.FogEnd = 100000
		Lighting.GlobalShadows = false
		Lighting.Ambient = Color3.fromRGB(180, 180, 180)
		Lighting.OutdoorAmbient = Color3.fromRGB(180, 180, 180)
	end,
	onDisable = function()
		if not lightBackup then return end
		for k, v in pairs(lightBackup) do
			Lighting[k] = v
		end
	end,
})

---------------------------------------------------------------- ДОП. ФУНКЦИИ
local function neonPart(size, shape)
	local p = new("Part", {
		Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
		CastShadow = false, Material = Enum.Material.Neon,
	})
	if shape then p.Shape = shape end
	p.Size = size
	p.Parent = fx
	return p
end

local function getHum()
	local c = player.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

do -- Jump Circle
	local conn
	local list = {}
	local function hook()
		if conn then conn:Disconnect() conn = nil end
		local c = player.Character
		local hum = c and c:WaitForChild("Humanoid", 5)
		if not hum then return end
		conn = hum.StateChanged:Connect(function(_, state)
			if state == Enum.HumanoidStateType.Jumping then
				local g = groundPos()
				if g then table.insert(list, { parts = newRing(36, 0.14), pos = g, age = 0 }) end
			end
		end)
	end
	addModule({
		category = "Render", name = "Jump Circle", desc = "Круг на земле при прыжке",
		onEnable = hook,
		onCharacter = hook,
		onDisable = function()
			if conn then conn:Disconnect() conn = nil end
			for _, r in ipairs(list) do destroyParts(r.parts) end
			table.clear(list)
		end,
		update = function(dt)
			for i = #list, 1, -1 do
				local r = list[i]
				r.age = r.age + dt
				local k = r.age / 0.7
				if k >= 1 then
					destroyParts(r.parts)
					table.remove(list, i)
				else
					updateRing(r.parts, r.pos, 0.8 + 4 * k, r.age * 3, 0.16 * (1 - k) + 0.02, r.age * 6)
					for _, p in ipairs(r.parts) do p.Transparency = k end
				end
			end
		end,
	})
end

do -- Particles
	local stars = {}
	local rng = Random.new()
	addModule({
		category = "Render", name = "Particles", desc = "Светящиеся частицы вокруг",
		onEnable = function()
			for _ = 1, 70 do
				local d = rng:NextNumber(0.1, 0.3)
				table.insert(stars, { part = neonPart(Vector3.new(d, d, d), Enum.PartType.Ball), speed = rng:NextNumber(0.3, 1.5), mix = rng:NextNumber() })
			end
		end,
		onDisable = function()
			for _, st in ipairs(stars) do st.part:Destroy() end
			table.clear(stars)
		end,
		update = function(dt)
			local root = getRoot()
			if not root then return end
			for _, st in ipairs(stars) do
				if not st.pos or (st.pos - root.Position).Magnitude > 45 then
					st.pos = root.Position + Vector3.new(rng:NextNumber(-30, 30), rng:NextNumber(-2, 18), rng:NextNumber(-30, 30))
				end
				st.pos = st.pos + Vector3.new(0, st.speed * dt, 0)
				st.part.CFrame = CFrame.new(st.pos)
				st.part.Color = themeColor(st.mix)
			end
		end,
	})
end

do -- World Color
	local cc, atm
	addModule({
		category = "Render", name = "World Color", desc = "Красит мир в цвет темы",
		onEnable = function()
			cc = new("ColorCorrectionEffect", { Saturation = 0.15, Parent = Lighting })
			if not Lighting:FindFirstChildOfClass("Atmosphere") then
				atm = new("Atmosphere", { Density = 0.35, Haze = 2, Parent = Lighting })
			end
		end,
		onDisable = function()
			if cc then cc:Destroy() cc = nil end
			if atm then atm:Destroy() atm = nil end
		end,
		update = function()
			cc.TintColor = themeColor(0.3):Lerp(WHITE, 0.35)
			if atm then
				atm.Color = themeColor(0)
				atm.Decay = themeColor(1)
			end
		end,
	})
end

do -- Neko Mode
	local ears, tail = {}, {}
	local function clear()
		for _, p in ipairs(ears) do p.part:Destroy() end
		for _, p in ipairs(tail) do p:Destroy() end
		table.clear(ears)
		table.clear(tail)
	end
	addModule({
		category = "Render", name = "Neko Mode", desc = "Кошачьи ушки и хвост",
		onEnable = function()
			for side = -1, 1, 2 do
				for half = -1, 1, 2 do -- два клина = треугольное ухо
					local w = new("WedgePart", {
						Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
						CastShadow = false, Material = Enum.Material.Neon,
						Size = Vector3.new(0.12, 0.55, 0.28), Parent = fx,
					})
					table.insert(ears, { part = w, side = side, half = half })
				end
			end
			for _ = 1, 10 do
				table.insert(tail, neonPart(Vector3.new(0.3, 0.3, 0.3), Enum.PartType.Ball))
			end
		end,
		onDisable = clear,
		update = function(dt, t)
			local head, torso = getHead(), getTorso()
			if not head or not torso then return end
			for _, e in ipairs(ears) do
				local base = head.CFrame * CFrame.new(e.side * 0.38, 0.8, 0) * CFrame.Angles(0, 0, -e.side * math.rad(18))
				e.part.CFrame = base * CFrame.new(e.half * 0.14, 0, 0) * CFrame.Angles(0, -e.half * math.rad(90), 0)
				e.part.Color = themeColor(0.5)
			end
			for i, p in ipairs(tail) do
				local sway = math.sin(t * 3 - i * 0.35) * i * 0.09
				p.CFrame = torso.CFrame * CFrame.new(sway, -0.8 + (i * i) * 0.018, 0.55 + i * 0.22)
				p.Color = themeColor(i / #tail)
			end
		end,
	})
end

-- слой для линий скелета
local espLayer = new("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Parent = gui })

do -- Skeleton ESP
	local bones = {
		-- R15
		{ "Head", "UpperTorso" }, { "UpperTorso", "LowerTorso" },
		{ "UpperTorso", "LeftUpperArm" }, { "LeftUpperArm", "LeftLowerArm" }, { "LeftLowerArm", "LeftHand" },
		{ "UpperTorso", "RightUpperArm" }, { "RightUpperArm", "RightLowerArm" }, { "RightLowerArm", "RightHand" },
		{ "LowerTorso", "LeftUpperLeg" }, { "LeftUpperLeg", "LeftLowerLeg" }, { "LeftLowerLeg", "LeftFoot" },
		{ "LowerTorso", "RightUpperLeg" }, { "RightUpperLeg", "RightLowerLeg" }, { "RightLowerLeg", "RightFoot" },
		-- R6
		{ "Head", "Torso" }, { "Torso", "Left Arm" }, { "Torso", "Right Arm" }, { "Torso", "Left Leg" }, { "Torso", "Right Leg" },
	}
	local pool = {}
	addModule({
		category = "Render", name = "Skeleton ESP", desc = "Скелеты других игроков",
		onDisable = function()
			for _, l in ipairs(pool) do l:Destroy() end
			table.clear(pool)
		end,
		update = function()
			local cam = workspace.CurrentCamera
			local used = 0
			local color = themeColor(0.5)
			for _, plr in ipairs(Players:GetPlayers()) do
				local c = plr ~= player and plr.Character
				if c then
					for _, b in ipairs(bones) do
						local p0, p1 = c:FindFirstChild(b[1]), c:FindFirstChild(b[2])
						if p0 and p1 then
							local a = cam:WorldToViewportPoint(p0.Position)
							local z = cam:WorldToViewportPoint(p1.Position)
							if a.Z > 0 and z.Z > 0 then
								used = used + 1
								local line = pool[used]
								if not line then
									line = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0, Parent = espLayer })
									pool[used] = line
								end
								local dx, dy = z.X - a.X, z.Y - a.Y
								line.Position = UDim2.fromOffset((a.X + z.X) / 2, (a.Y + z.Y) / 2)
								line.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy), 2)
								line.Rotation = math.deg(math.atan2(dy, dx))
								line.BackgroundColor3 = color
								line.Visible = true
							end
						end
					end
				end
			end
			for i = used + 1, #pool do pool[i].Visible = false end
		end,
	})
end

do -- ESP (ники и дистанция)
	local tags = {}
	addModule({
		category = "Render", name = "ESP", desc = "Ники и дистанция над игроками",
		onDisable = function()
			for _, t in pairs(tags) do t:Destroy() end
			table.clear(tags)
		end,
		update = function()
			local root = getRoot()
			for _, plr in ipairs(Players:GetPlayers()) do
				local c = plr ~= player and plr.Character
				local head = c and c:FindFirstChild("Head")
				if head then
					local tag = tags[plr]
					if not tag or tag.Parent ~= head then
						if tag then tag:Destroy() end
						tag = new("BillboardGui", {
							Name = "NebulaTag", AlwaysOnTop = true,
							Size = UDim2.fromOffset(180, 18), StudsOffset = Vector3.new(0, 2, 0), Parent = head,
						})
						new("TextLabel", {
							Name = "L", Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
							Font = Enum.Font.GothamBold, TextSize = 13, TextStrokeTransparency = 0.4, Parent = tag,
						})
						tags[plr] = tag
					end
					local dist = root and math.floor((head.Position - root.Position).Magnitude) or 0
					tag.L.Text = plr.DisplayName .. " [" .. dist .. "m]"
					tag.L.TextColor3 = themeColor(0.5)
				end
			end
		end,
	})
end

do -- Frame Stretch (растянутый экран)
	local BIND = "NebulaStretch"
	pcall(function() RunService:UnbindFromRenderStep(BIND) end)
	addModule({
		category = "Render", name = "Frame Stretch", desc = "Растягивает картинку как 4:3",
		onEnable = function()
			RunService:BindToRenderStep(BIND, Enum.RenderPriority.Camera.Value + 1, function()
				local cam = workspace.CurrentCamera
				cam.CFrame = cam.CFrame * CFrame.new(0, 0, 0, 1, 0, 0, 0, 0.75, 0, 0, 0, 1)
			end)
		end,
		onDisable = function() RunService:UnbindFromRenderStep(BIND) end,
	})
end

do -- Name Protect
	local hum, oldType
	local function restore()
		if hum and oldType then hum.DisplayDistanceType = oldType end
		hum, oldType = nil, nil
	end
	local function hide()
		restore()
		shownName = "Protected"
		hum = getHum()
		if hum then
			oldType = hum.DisplayDistanceType
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end
	addModule({
		category = "Player", name = "Name Protect", desc = "Скрывает твой ник на экране",
		onEnable = hide,
		onCharacter = function()
			if player.Character:WaitForChild("Humanoid", 5) then hide() end
		end,
		onDisable = function()
			shownName = player.Name
			restore()
		end,
	})
end

do -- Target HUD
	local box = new("Frame", {
		Position = UDim2.new(0.5, 50, 0.5, 40), Size = UDim2.fromOffset(200, 56),
		BackgroundColor3 = PANEL, BackgroundTransparency = 0.1, BorderSizePixel = 0, Visible = false, Parent = gui,
	}, { corner(8) })
	local face = new("ImageLabel", { Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(40, 40), BackgroundColor3 = CARD_OFF, BorderSizePixel = 0, Parent = box }, { corner(6) })
	local nameL = new("TextLabel", { Position = UDim2.fromOffset(56, 8), Size = UDim2.fromOffset(136, 16), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = box })
	local infoL = new("TextLabel", { Position = UDim2.fromOffset(56, 24), Size = UDim2.fromOffset(136, 14), BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = GREY, TextXAlignment = Enum.TextXAlignment.Left, Parent = box })
	local bar = new("Frame", { Position = UDim2.fromOffset(56, 42), Size = UDim2.fromOffset(136, 6), BackgroundColor3 = CARD_HOVER, BorderSizePixel = 0, Parent = box }, { corner(3) })
	local fill = new("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = WHITE, BorderSizePixel = 0, Parent = bar }, { corner(3) })
	gradient(fill, 0)
	local enabled, currentId = false, nil
	addModule({
		category = "HUD", name = "Target HUD", desc = "Инфо об игроке в прицеле",
		onEnable = function() enabled = true end,
		onDisable = function() enabled = false box.Visible = false end,
		update = function(dt)
			local cam = workspace.CurrentCamera
			local root = getRoot()
			local center = cam.ViewportSize / 2
			local best, bestHum, bestDist, bestScore = nil, nil, 0, 160
			for _, plr in ipairs(Players:GetPlayers()) do
				local c = plr ~= player and plr.Character
				local head = c and c:FindFirstChild("Head")
				local h = c and c:FindFirstChildOfClass("Humanoid")
				if root and head and h and h.Health > 0 then
					local d = (head.Position - root.Position).Magnitude
					local v, on = cam:WorldToViewportPoint(head.Position)
					local score = (Vector2.new(v.X, v.Y) - center).Magnitude
					if on and d < 150 and score < bestScore then
						best, bestHum, bestDist, bestScore = plr, h, d, score
					end
				end
			end
			box.Visible = enabled and best ~= nil
			if not best then return end
			if currentId ~= best.UserId then
				currentId = best.UserId
				face.Image = ""
				local id = currentId
				task.spawn(function()
					local ok, img = pcall(function()
						return Players:GetUserThumbnailAsync(id, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
					end)
					if ok and currentId == id then face.Image = img end
				end)
			end
			nameL.Text = best.DisplayName
			infoL.Text = string.format("HP %d  |  %d m", math.floor(bestHum.Health), math.floor(bestDist))
			local k = math.clamp(bestHum.Health / math.max(bestHum.MaxHealth, 1), 0, 1)
			fill.Size = fill.Size:Lerp(UDim2.new(k, 0, 1, 0), math.min(dt * 10, 1))
		end,
	})
end

do -- Speed HUD
	local label = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, -140), Size = UDim2.fromOffset(90, 36),
		BackgroundColor3 = PANEL, BackgroundTransparency = 0.15, BorderSizePixel = 0,
		Font = Enum.Font.GothamBold, TextSize = 15, TextColor3 = WHITE, Text = "0.0", Visible = false, Parent = gui,
	}, { corner(8) })
	addModule({
		category = "HUD", name = "Speed HUD", desc = "Текущая скорость",
		onEnable = function() label.Visible = true end,
		onDisable = function() label.Visible = false end,
		update = function()
			local root = getRoot()
			if not root then return end
			local v = root.AssemblyLinearVelocity
			label.Text = string.format("%.1f st/s", Vector2.new(v.X, v.Z).Magnitude)
		end,
	})
end

do -- Minimap
	local SIZE, RANGE = 130, 120
	local map = new("Frame", {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12), Size = UDim2.fromOffset(SIZE, SIZE),
		BackgroundColor3 = PANEL, BackgroundTransparency = 0.1, BorderSizePixel = 0, Visible = false, Parent = gui,
	}, { corner(8), stroke(Color3.fromRGB(55, 55, 62), 0, 1) })
	local function dot(color)
		return new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = color, BorderSizePixel = 0, Parent = map }, { corner(3) })
	end
	local me = dot(WHITE)
	me.Position = UDim2.fromScale(0.5, 0.5)
	local compass = {}
	for letter, dir in pairs({ N = Vector3.new(0, 0, -1), E = Vector3.new(1, 0, 0), S = Vector3.new(0, 0, 1), W = Vector3.new(-1, 0, 0) }) do
		local l = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(14, 14), BackgroundTransparency = 1, Text = letter, Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = GREY, Parent = map })
		compass[l] = dir
	end
	local dots = {}
	addModule({
		category = "HUD", name = "Minimap", desc = "Радар с игроками",
		onEnable = function()
			map.Visible = true
			arrayFrame.Position = UDim2.new(1, -12, 0, SIZE + 20)
		end,
		onDisable = function()
			map.Visible = false
			arrayFrame.Position = UDim2.new(1, -12, 0, 12)
		end,
		update = function()
			local root = getRoot()
			if not root then return end
			local cam = workspace.CurrentCamera
			local right = cam.CFrame.RightVector
			right = Vector3.new(right.X, 0, right.Z).Unit
			local forward = Vector3.new(right.Z, 0, -right.X)
			local half = SIZE / 2
			for l, dir in pairs(compass) do
				l.Position = UDim2.fromOffset(half + dir:Dot(right) * (half - 10), half - dir:Dot(forward) * (half - 10))
			end
			local seen = {}
			for _, plr in ipairs(Players:GetPlayers()) do
				local c = plr ~= player and plr.Character
				local other = c and c:FindFirstChild("HumanoidRootPart")
				if other then
					seen[plr] = true
					dots[plr] = dots[plr] or dot(Color3.fromRGB(255, 60, 70))
					local rel = other.Position - root.Position
					local x = rel:Dot(right) / RANGE * half
					local y = -rel:Dot(forward) / RANGE * half
					dots[plr].Position = UDim2.fromOffset(half + math.clamp(x, -half + 5, half - 5), half + math.clamp(y, -half + 5, half - 5))
				end
			end
			for plr, d in pairs(dots) do
				if not seen[plr] then
					d:Destroy()
					dots[plr] = nil
				end
			end
		end,
	})
end

---------------------------------------------------------------- ОКНО
local W, H = 620, 390

local holder = new("Frame", {
	Name = "Window",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	Size = UDim2.new(0, W, 0, H),
	BackgroundTransparency = 1,
	Visible = false,
	Parent = gui,
})
local fitScale = new("UIScale", { Parent = holder })
local function fit()
	local vp = camera.ViewportSize
	fitScale.Scale = math.clamp(math.min(vp.X / (W + 40), vp.Y / (H + 40)), 0.5, 1.2)
end
fit()
camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

local main = new("Frame", {
	Name = "Main",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	Size = UDim2.new(1, 0, 1, 0),
	BackgroundColor3 = BG,
	BorderSizePixel = 0,
	Parent = holder,
}, { corner(12), stroke(Color3.fromRGB(45, 45, 52), 0, 1) })
local anim = new("UIScale", { Scale = 0.92, Parent = main })

-- сайдбар
local sidebar = new("Frame", {
	Size = UDim2.new(0, 150, 1, 0),
	BackgroundTransparency = 1,
	Parent = main,
})
new("Frame", {
	Position = UDim2.new(0, 150, 0, 0),
	Size = UDim2.new(0, 1, 1, 0),
	BackgroundColor3 = Color3.fromRGB(30, 30, 35),
	BorderSizePixel = 0,
	Parent = main,
})

local header = new("Frame", {
	Size = UDim2.new(1, 0, 0, 52),
	BackgroundTransparency = 1,
	Parent = sidebar,
})
local avatar = new("ImageLabel", {
	Position = UDim2.new(0, 12, 0, 11),
	Size = UDim2.new(0, 30, 0, 30),
	BackgroundColor3 = CARD_OFF,
	BorderSizePixel = 0,
	Parent = header,
}, { corner(8) })
new("TextLabel", {
	Position = UDim2.new(0, 50, 0, 0),
	Size = UDim2.new(1, -56, 1, 0),
	BackgroundTransparency = 1,
	Text = CLIENT_NAME,
	Font = Enum.Font.GothamBold,
	TextSize = 15,
	TextColor3 = WHITE,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = header,
})
task.spawn(function()
	local ok, img = pcall(function()
		return Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
	end)
	if ok then avatar.Image = img end
end)

local nav = new("Frame", {
	Position = UDim2.new(0, 10, 0, 58),
	Size = UDim2.new(1, -20, 1, -110),
	BackgroundTransparency = 1,
	Parent = sidebar,
}, {
	new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
})

-- контент
local content = new("Frame", {
	Position = UDim2.new(0, 162, 0, 0),
	Size = UDim2.new(1, -174, 1, 0),
	BackgroundTransparency = 1,
	Parent = main,
})
local searchBox = new("Frame", {
	Position = UDim2.new(0, 0, 0, 12),
	Size = UDim2.new(1, 0, 0, 30),
	BackgroundColor3 = CARD_OFF,
	BorderSizePixel = 0,
	Parent = content,
}, { corner(8) })
local search = new("TextBox", {
	Position = UDim2.new(0, 12, 0, 0),
	Size = UDim2.new(1, -24, 1, 0),
	BackgroundTransparency = 1,
	Text = "",
	PlaceholderText = "Поиск",
	PlaceholderColor3 = GREY,
	TextColor3 = WHITE,
	Font = Enum.Font.Gotham,
	TextSize = 13,
	TextXAlignment = Enum.TextXAlignment.Left,
	ClearTextOnFocus = false,
	Parent = searchBox,
})
local pagesFrame = new("Frame", {
	Position = UDim2.new(0, 0, 0, 54),
	Size = UDim2.new(1, 0, 1, -66),
	BackgroundTransparency = 1,
	Parent = content,
})

-- страницы
local pages, navButtons, cards = {}, {}, {}

local function createPage(name)
	local page = new("ScrollingFrame", {
		Name = name,
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 2,
		ScrollBarImageColor3 = Color3.fromRGB(70, 70, 80),
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Visible = false,
		Parent = pagesFrame,
	}, {
		new("UIGridLayout", {
			CellSize = UDim2.new(0.5, -4, 0, 44),
			CellPadding = UDim2.new(0, 8, 0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	pages[name] = page
	return page
end

local order = 0
local function nextOrder()
	order = order + 1
	return order
end

local function navLabel(text)
	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 18),
		BackgroundTransparency = 1,
		Text = text,
		Font = Enum.Font.GothamMedium,
		TextSize = 11,
		TextColor3 = Color3.fromRGB(110, 110, 120),
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = nextOrder(),
		Parent = nav,
	})
end

local function selectPage(name)
	for n, pgFrame in pairs(pages) do
		pgFrame.Visible = (n == name)
	end
	for n, b in pairs(navButtons) do
		local on = (n == name)
		tween(b.btn, 0.15, { BackgroundTransparency = on and 0 or 1 })
		tween(b.text, 0.15, { TextColor3 = on and WHITE or GREY })
		tween(b.icon, 0.15, { TextColor3 = on and WHITE or GREY })
	end
end

local function navButton(name, icon, label)
	local btn = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = nextOrder(),
		Parent = nav,
	}, { corner(7) })
	gradient(btn, 0)
	local ic = new("TextLabel", {
		Position = UDim2.new(0, 8, 0, 0),
		Size = UDim2.new(0, 18, 1, 0),
		BackgroundTransparency = 1,
		Text = icon,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = GREY,
		Parent = btn,
	})
	local tx = new("TextLabel", {
		Position = UDim2.new(0, 30, 0, 0),
		Size = UDim2.new(1, -34, 1, 0),
		BackgroundTransparency = 1,
		Text = label,
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		TextColor3 = GREY,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = btn,
	})
	navButtons[name] = { btn = btn, text = tx, icon = ic }
	btn.MouseButton1Click:Connect(function() selectPage(name) end)
end

navLabel("Основные")
createPage("Render"); navButton("Render", "◉", "Render")
createPage("HUD"); navButton("HUD", "▤", "HUD")
createPage("Player"); navButton("Player", "☺", "Player")
navLabel("Другие")
createPage("Themes"); navButton("Themes", "✦", "Темы")

-- карточки модулей
local function createCard(m)
	local card = new("TextButton", {
		Name = m.name,
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = CARD_OFF,
		BorderSizePixel = 0,
		Parent = pages[m.category],
	}, { corner(7) })
	gradient(card, 0)
	new("TextLabel", {
		Position = UDim2.new(0, 10, 0, 6),
		Size = UDim2.new(1, -20, 0, 16),
		BackgroundTransparency = 1,
		Text = m.name,
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = WHITE,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = card,
	})
	local desc = new("TextLabel", {
		Position = UDim2.new(0, 10, 0, 23),
		Size = UDim2.new(1, -20, 0, 14),
		BackgroundTransparency = 1,
		Text = m.desc,
		Font = Enum.Font.Gotham,
		TextSize = 10,
		TextColor3 = GREY,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = card,
	})
	m.setVisual = function(on)
		tween(card, 0.2, { BackgroundColor3 = on and WHITE or CARD_OFF })
		tween(desc, 0.2, { TextColor3 = on and Color3.fromRGB(235, 235, 240) or GREY })
	end
	card.MouseEnter:Connect(function()
		if not m.enabled then tween(card, 0.12, { BackgroundColor3 = CARD_HOVER }) end
	end)
	card.MouseLeave:Connect(function()
		if not m.enabled then tween(card, 0.12, { BackgroundColor3 = CARD_OFF }) end
	end)
	card.MouseButton1Click:Connect(function()
		setModule(m, not m.enabled)
	end)
	table.insert(cards, { card = card, name = string.lower(m.name) })
end

for _, m in ipairs(Modules) do
	createCard(m)
end

-- поиск
search:GetPropertyChangedSignal("Text"):Connect(function()
	local q = string.lower(search.Text)
	for _, c in ipairs(cards) do
		c.card.Visible = (q == "") or (string.find(c.name, q, 1, true) ~= nil)
	end
end)

-- страница тем
local themeCards = {}
local function refreshThemeMarks()
	for i, tc in ipairs(themeCards) do
		tc.stroke.Transparency = (Themes[i] == theme) and 0 or 1
	end
end
for i, th in ipairs(Themes) do
	local c = new("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
		Parent = pages.Themes,
	}, { corner(7) })
	new("UIGradient", { Color = ColorSequence.new(th.a, th.b), Parent = c })
	local st = stroke(WHITE, 1, 2)
	st.Parent = c
	new("TextLabel", {
		Position = UDim2.new(0, 12, 0, 0),
		Size = UDim2.new(1, -24, 1, 0),
		BackgroundTransparency = 1,
		Text = th.name,
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = WHITE,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = c,
	})
	c.MouseButton1Click:Connect(function()
		applyTheme(i)
		refreshThemeMarks()
	end)
	themeCards[i] = { stroke = st }
end
refreshThemeMarks()

-- кнопка "Выйти"
local open = false
local function setOpen(state)
	open = state
	if state then
		holder.Visible = true
		tween(anim, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
	else
		tween(anim, 0.15, { Scale = 0.92 })
		task.delay(0.15, function()
			if not open then holder.Visible = false end
		end)
	end
end

local exitBtn = new("TextButton", {
	Position = UDim2.new(0, 10, 1, -42),
	Size = UDim2.new(1, -20, 0, 30),
	BackgroundTransparency = 1,
	AutoButtonColor = false,
	Text = "",
	Parent = sidebar,
}, { corner(7) })
local exitIcon = new("TextLabel", {
	Position = UDim2.new(0, 8, 0, 0),
	Size = UDim2.new(0, 18, 1, 0),
	BackgroundTransparency = 1,
	Text = "×",
	Font = Enum.Font.GothamBold,
	TextSize = 20,
	TextColor3 = GREY,
	Parent = exitBtn,
})
local exitText = new("TextLabel", {
	Position = UDim2.new(0, 30, 0, 0),
	Size = UDim2.new(1, -34, 1, 0),
	BackgroundTransparency = 1,
	Text = "Выйти",
	Font = Enum.Font.GothamMedium,
	TextSize = 13,
	TextColor3 = GREY,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = exitBtn,
})
exitBtn.MouseEnter:Connect(function()
	tween(exitText, 0.1, { TextColor3 = WHITE })
	tween(exitIcon, 0.1, { TextColor3 = WHITE })
end)
exitBtn.MouseLeave:Connect(function()
	tween(exitText, 0.1, { TextColor3 = GREY })
	tween(exitIcon, 0.1, { TextColor3 = GREY })
end)
exitBtn.MouseButton1Click:Connect(function() setOpen(false) end)

-- кнопка меню для телефона
if UserInputService.TouchEnabled then
	local mb = new("TextButton", {
		Position = UDim2.new(0, 12, 0, 46),
		Size = UDim2.new(0, 70, 0, 26),
		BackgroundColor3 = PANEL,
		AutoButtonColor = false,
		Text = "Меню",
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = WHITE,
		Parent = gui,
	}, { corner(6) })
	mb.MouseButton1Click:Connect(function() setOpen(not open) end)
end

---------------------------------------------------------------- ПЕРЕТАСКИВАНИЕ (за шапку слева сверху)
local dragging, dragStart, startPos = false, nil, nil
header.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		startPos = holder.Position
	end
end)
UserInputService.InputChanged:Connect(function(input)
	if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local d = input.Position - dragStart
		local s = fitScale.Scale
		holder.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X / s, startPos.Y.Scale, startPos.Y.Offset + d.Y / s)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = false
	end
	local k = keyFrames[input.KeyCode]
	if k then
		tween(k, 0.1, { BackgroundColor3 = PANEL, BackgroundTransparency = 0.2 })
	end
end)

---------------------------------------------------------------- ВВОД
UserInputService.InputBegan:Connect(function(input, processed)
	if input.KeyCode == TOGGLE_KEY and not processed then
		setOpen(not open)
		return
	end
	local k = keyFrames[input.KeyCode]
	if k and not UserInputService:GetFocusedTextBox() then
		tween(k, 0.08, { BackgroundColor3 = themeColor(0.5), BackgroundTransparency = 0 })
	end
end)

---------------------------------------------------------------- ГЛАВНЫЙ ЦИКЛ
local startT = os.clock()
RunService.RenderStepped:Connect(function(dt)
	local t = os.clock() - startT
	if dt > 0 then
		fpsAvg = fpsAvg + (1 / dt - fpsAvg) * 0.1
	end
	for _, m in ipairs(Modules) do
		if m.enabled and m.update then
			local ok, err = pcall(m.update, dt, t)
			if not ok then
				warn("[" .. CLIENT_NAME .. "] " .. m.name .. ": " .. tostring(err))
				m.update = nil
			end
		end
	end
end)

player.CharacterAdded:Connect(function(c)
	c:WaitForChild("HumanoidRootPart", 5)
	for _, m in ipairs(Modules) do
		if m.enabled and m.onCharacter then
			pcall(m.onCharacter)
		end
	end
end)

---------------------------------------------------------------- СТАРТ
local function byName(n)
	for _, m in ipairs(Modules) do
		if m.name == n then return m end
	end
end
for _, n in ipairs({ "Watermark", "ArrayList", "Halo", "Rings", "Particles", "Jump Circle", "Minimap", "Speed HUD", "Target HUD" }) do
	local m = byName(n)
	if m then setModule(m, true) end
end

selectPage("Render")
setOpen(true)
