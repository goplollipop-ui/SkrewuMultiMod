-- MM2 Clean Utility (v3)
-- Спокойный матовый интерфейс без неона, плавные анимации, ESP, Aimbot и Teleport с гибкой настройкой.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local camera = Workspace.CurrentCamera

local function getGuiParent()
	local ok, coreGui = pcall(function()
		return game:GetService("CoreGui")
	end)
	if ok and coreGui then
		local testOk = pcall(function()
			local f = Instance.new("Folder")
			f.Name = "__Probe"
			f.Parent = coreGui
			f:Destroy()
		end)
		if testOk then
			return coreGui
		end
	end
	return localPlayer:WaitForChild("PlayerGui")
end

local guiParent = getGuiParent()

if guiParent:FindFirstChild("MM2CleanUtilityV3") then
	guiParent.MM2CleanUtilityV3:Destroy()
end

-- Цветовая палитра (мягкий графит без кислотного неона)
local THEME = {
	Bg = Color3.fromRGB(18, 19, 22),
	Panel = Color3.fromRGB(25, 27, 31),
	Card = Color3.fromRGB(32, 35, 40),
	CardHover = Color3.fromRGB(38, 42, 48),
	Stroke = Color3.fromRGB(48, 52, 60),
	StrokeAccent = Color3.fromRGB(94, 128, 182),
	Text = Color3.fromRGB(236, 239, 244),
	Muted = Color3.fromRGB(146, 152, 162),
	Accent = Color3.fromRGB(94, 128, 182),
	Innocent = Color3.fromRGB(78, 156, 120),
	Sheriff = Color3.fromRGB(94, 128, 182),
	Murderer = Color3.fromRGB(182, 82, 82),
	GunDrop = Color3.fromRGB(204, 168, 76),
}

local TWEEN_FAST = TweenInfo.new(0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local TWEEN_MED = TweenInfo.new(0.26, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

-- Состояние функций и настроек
local CONFIG = {
	ESP = {
		Enabled = false,
		ShowNames = true,
		ShowRole = true,
		ShowDistance = true,
		ShowTracers = false,
		ShowGunDrop = true,
		FilterMurderer = true,
		FilterSheriff = true,
		FilterInnocent = true,
		FillTransparency = 0.78,
		OutlineTransparency = 0.15,
	},
	Aimbot = {
		Enabled = false,
		HoldRightClick = false,
		TargetMode = "Murderer", -- "Murderer" | "Sheriff" | "Closest"
		HitPart = "Head", -- "Head" | "HumanoidRootPart"
		Smoothness = 0.22, -- 0.05 (плавно) .. 1.0 (мгновенно)
		FovRadius = 140,
		ShowFov = true,
		WallCheck = true,
		PredictMovement = true,
		PredictionLead = 0.12,
	},
	Teleport = {
		SafeOffsetY = 3.2,
		TweenSpeed = 0.22, -- 0 = мгновенно, > 0 = плавный подлёт
		AutoCollectCoins = false,
		CoinInterval = 0.25,
	},
	UI = {
		WindowWidth = 560,
		WindowHeight = 370,
		Minimized = false,
		ToggleKey = Enum.KeyCode.RightShift,
	},
}

Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	if Workspace.CurrentCamera then
		camera = Workspace.CurrentCamera
	end
end)

-- ==========================================
-- ОПРЕДЕЛЕНИЕ РОЛЕЙ И ПОИСК ОБЪЕКТОВ MM2
-- ==========================================
local function containerHasKnife(container)
	if not container then
		return false
	end
	for _, item in ipairs(container:GetChildren()) do
		if item:IsA("Tool") then
			local n = item.Name:lower()
			if n == "knife" or n:find("knife", 1, true) then
				return true
			end
		end
	end
	return false
end

local function containerHasGun(container)
	if not container then
		return false
	end
	for _, item in ipairs(container:GetChildren()) do
		if item:IsA("Tool") then
			local n = item.Name:lower()
			if n == "gun" or n == "revolver" or n:find("gun", 1, true) then
				return true
			end
		end
	end
	return false
end

local function getPlayerRole(plr)
	local backpack = plr:FindFirstChildOfClass("Backpack")
	local char = plr.Character

	if containerHasKnife(backpack) or containerHasKnife(char) then
		return "Murderer", THEME.Murderer
	elseif containerHasGun(backpack) or containerHasGun(char) then
		return "Sheriff", THEME.Sheriff
	end
	return "Innocent", THEME.Innocent
end

local function findRolePlayer(targetRole)
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= localPlayer and plr.Character then
			local hum = plr.Character:FindFirstChildOfClass("Humanoid")
			local root = plr.Character:FindFirstChild("HumanoidRootPart")
			if hum and hum.Health > 0 and root then
				local role = getPlayerRole(plr)
				if role == targetRole then
					return plr
				end
			end
		end
	end
	return nil
end

local function findDroppedGunPart()
	-- В MM2 выпавший пистолет шерифа обычно называется "GunDrop"
	local gunDrop = Workspace:FindFirstChild("GunDrop", true)
	if gunDrop then
		if gunDrop:IsA("BasePart") then
			return gunDrop
		end
		if gunDrop:IsA("Model") then
			return gunDrop.PrimaryPart or gunDrop:FindFirstChildWhichIsA("BasePart")
		end
		local part = gunDrop:FindFirstChildWhichIsA("BasePart")
		if part then
			return part
		end
	end

	for _, obj in ipairs(Workspace:GetDescendants()) do
		if obj:IsA("BasePart") and obj.Name:lower():find("gundrop", 1, true) then
			return obj
		end
	end
	return nil
end

local function findNearestCoinPart()
	local char = localPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end

	local coinContainer = Workspace:FindFirstChild("CoinContainer", true)
	local searchRoot = coinContainer or Workspace

	local bestPart, bestDist = nil, math.huge
	for _, item in ipairs(searchRoot:GetChildren()) do
		local n = item.Name:lower()
		if coinContainer or n:find("coin", 1, true) or n:find("token", 1, true) or n:find("candy", 1, true) then
			local part = item:IsA("BasePart") and item or item:FindFirstChildWhichIsA("BasePart")
			if part and part.Parent then
				local dist = (part.Position - root.Position).Magnitude
				if dist < bestDist then
					bestDist = dist
					bestPart = part
				end
			end
		end
	end
	return bestPart
end

-- ==========================================
-- ТЕЛЕПОРТАЦИЯ (ПЛАВНАЯ И МГНОВЕННАЯ)
-- ==========================================
local activeTeleportTween = nil

local function teleportToCFrame(targetCFrame)
	local char = localPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end

	if activeTeleportTween then
		activeTeleportTween:Cancel()
		activeTeleportTween = nil
	end

	local finalCF = targetCFrame + Vector3.new(0, CONFIG.Teleport.SafeOffsetY, 0)
	if CONFIG.Teleport.TweenSpeed <= 0.01 then
		root.CFrame = finalCF
		return true
	else
		local info = TweenInfo.new(CONFIG.Teleport.TweenSpeed, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		activeTeleportTween = TweenService:Create(root, info, { CFrame = finalCF })
		activeTeleportTween:Play()
		return true
	end
end

local function teleportToPlayer(targetPlr)
	if not targetPlr or not targetPlr.Character then
		return false
	end
	local root = targetPlr.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end
	return teleportToCFrame(root.CFrame * CFrame.new(0, 0, -2.5))
end

local function teleportToGunDrop()
	local gunPart = findDroppedGunPart()
	if not gunPart then
		return false
	end
	return teleportToCFrame(gunPart.CFrame)
end

-- ==========================================
-- ESP СИСТЕМА (HIGHLIGHT + BILLBOARD + TRACER)
-- ==========================================
local espEntries = {}
local gunBillboard = nil
local gunTracerLine = nil

local drawingOk, DrawingLib = pcall(function()
	return Drawing
end)
local hasDrawing = drawingOk and type(DrawingLib) == "table" and type(DrawingLib.new) == "function"

local function createTracerLine(color)
	if not hasDrawing then
		return nil
	end
	local ok, line = pcall(function()
		local l = DrawingLib.new("Line")
		l.Visible = false
		l.Thickness = 1.4
		l.Transparency = 0.35
		l.Color = color or THEME.Text
		return l
	end)
	return ok and line or nil
end

local function clearPlayerESP(plr)
	local entry = espEntries[plr]
	if not entry then
		return
	end
	if entry.Highlight then
		entry.Highlight:Destroy()
	end
	if entry.Billboard then
		entry.Billboard:Destroy()
	end
	if entry.Tracer then
		pcall(function()
			entry.Tracer:Remove()
		end)
	end
	espEntries[plr] = nil
end

local function ensurePlayerESP(plr)
	if plr == localPlayer then
		return nil
	end
	if espEntries[plr] then
		return espEntries[plr]
	end

	local highlight = Instance.new("Highlight")
	highlight.Name = "CleanESP_Highlight"
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.FillTransparency = CONFIG.ESP.FillTransparency
	highlight.OutlineTransparency = CONFIG.ESP.OutlineTransparency
	highlight.Enabled = false
	highlight.Parent = guiParent

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "CleanESP_Tag"
	billboard.AlwaysOnTop = true
	billboard.Size = UDim2.fromOffset(160, 44)
	billboard.StudsOffset = Vector3.new(0, 2.8, 0)
	billboard.Enabled = false
	billboard.Parent = guiParent

	local tagFrame = Instance.new("Frame")
	tagFrame.Size = UDim2.fromScale(1, 1)
	tagFrame.BackgroundColor3 = THEME.Bg
	tagFrame.BackgroundTransparency = 0.25
	tagFrame.BorderSizePixel = 0
	tagFrame.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = tagFrame

	local stroke = Instance.new("UIStroke")
	stroke.Color = THEME.Stroke
	stroke.Thickness = 1
	stroke.Parent = tagFrame

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(1, -8, 0, 20)
	titleLbl.Position = UDim2.fromOffset(4, 2)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamSemibold
	titleLbl.TextSize = 12
	titleLbl.TextColor3 = THEME.Text
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.Parent = tagFrame

	local metaLbl = Instance.new("TextLabel")
	metaLbl.Size = UDim2.new(1, -8, 0, 16)
	metaLbl.Position = UDim2.fromOffset(4, 22)
	metaLbl.BackgroundTransparency = 1
	metaLbl.Font = Enum.Font.Gotham
	metaLbl.TextSize = 11
	metaLbl.TextColor3 = THEME.Muted
	metaLbl.Parent = tagFrame

	local tracer = createTracerLine(THEME.Text)

	local entry = {
		Highlight = highlight,
		Billboard = billboard,
		TitleLabel = titleLbl,
		MetaLabel = metaLbl,
		Stroke = stroke,
		Tracer = tracer,
	}
	espEntries[plr] = entry
	return entry
end

local function isRoleAllowedInESP(role)
	if role == "Murderer" then
		return CONFIG.ESP.FilterMurderer
	elseif role == "Sheriff" then
		return CONFIG.ESP.FilterSheriff
	else
		return CONFIG.ESP.FilterInnocent
	end
end

local function ensureGunESPVisuals()
	if not gunBillboard then
		gunBillboard = Instance.new("BillboardGui")
		gunBillboard.Name = "CleanESP_GunDrop"
		gunBillboard.AlwaysOnTop = true
		gunBillboard.Size = UDim2.fromOffset(120, 24)
		gunBillboard.StudsOffset = Vector3.new(0, 1.5, 0)
		gunBillboard.Enabled = false
		gunBillboard.Parent = guiParent

		local lbl = Instance.new("TextLabel")
		lbl.Name = "GunLabel"
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundColor3 = THEME.Bg
		lbl.BackgroundTransparency = 0.25
		lbl.Font = Enum.Font.GothamSemibold
		lbl.TextSize = 11
		lbl.TextColor3 = THEME.GunDrop
		lbl.Text = "Sheriff Gun"
		lbl.Parent = gunBillboard

		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 5)
		c.Parent = lbl

		local s = Instance.new("UIStroke")
		s.Color = THEME.GunDrop
		s.Thickness = 1
		s.Parent = lbl
	end

	if not gunTracerLine then
		gunTracerLine = createTracerLine(THEME.GunDrop)
	end
end

local function updateESP()
	ensureGunESPVisuals()

	local myChar = localPlayer.Character
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
	local screenBottomCenter = Vector2.new(camera.ViewportSize.X * 0.5, camera.ViewportSize.Y)

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= localPlayer then
			local entry = ensurePlayerESP(plr)
			local char = plr.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local head = char and char:FindFirstChild("Head")

			local role, roleColor = getPlayerRole(plr)
			local allowed = CONFIG.ESP.Enabled
				and char ~= nil
				and hum ~= nil
				and hum.Health > 0
				and root ~= nil
				and isRoleAllowedInESP(role)

			if allowed then
				entry.Highlight.Adornee = char
				entry.Highlight.FillColor = roleColor
				entry.Highlight.OutlineColor = roleColor
				entry.Highlight.FillTransparency = CONFIG.ESP.FillTransparency
				entry.Highlight.OutlineTransparency = CONFIG.ESP.OutlineTransparency
				entry.Highlight.Enabled = true

				entry.Billboard.Adornee = head or root
				entry.Billboard.Enabled = CONFIG.ESP.ShowNames or CONFIG.ESP.ShowRole or CONFIG.ESP.ShowDistance
				entry.Stroke.Color = roleColor

				local topParts = {}
				if CONFIG.ESP.ShowNames then
					table.insert(topParts, plr.DisplayName)
				end
				if CONFIG.ESP.ShowRole then
					table.insert(topParts, "[" .. role .. "]")
				end
				entry.TitleLabel.Text = #topParts > 0 and table.concat(topParts, " ") or ""
				entry.TitleLabel.TextColor3 = roleColor
				entry.TitleLabel.Visible = #topParts > 0

				local distText = ""
				if CONFIG.ESP.ShowDistance and myRoot then
					local studs = math.floor((root.Position - myRoot.Position).Magnitude + 0.5)
					distText = tostring(studs) .. "m"
				end
				entry.MetaLabel.Text = distText
				entry.MetaLabel.Visible = distText ~= ""

				local rowHeight = (entry.TitleLabel.Visible and 20 or 0) + (entry.MetaLabel.Visible and 16 or 0) + 6
				entry.Billboard.Size = UDim2.fromOffset(166, math.max(22, rowHeight))

				if entry.Tracer then
					if CONFIG.ESP.ShowTracers then
						local screenPos, onScreen = camera:WorldToViewportPoint(root.Position)
						if onScreen and screenPos.Z > 0 then
							entry.Tracer.From = screenBottomCenter
							entry.Tracer.To = Vector2.new(screenPos.X, screenPos.Y)
							entry.Tracer.Color = roleColor
							entry.Tracer.Visible = true
						else
							entry.Tracer.Visible = false
						end
					else
						entry.Tracer.Visible = false
					end
				end
			else
				entry.Highlight.Enabled = false
				entry.Billboard.Enabled = false
				if entry.Tracer then
					entry.Tracer.Visible = false
				end
			end
		end
	end

	-- Подсветка выпавшего пистолета шерифа
	local gunPart = findDroppedGunPart()
	if CONFIG.ESP.Enabled and CONFIG.ESP.ShowGunDrop and gunPart then
		gunBillboard.Adornee = gunPart
		gunBillboard.Enabled = true
		if myRoot then
			local d = math.floor((gunPart.Position - myRoot.Position).Magnitude + 0.5)
			gunBillboard.GunLabel.Text = "GunDrop (" .. tostring(d) .. "m)"
		else
			gunBillboard.GunLabel.Text = "GunDrop"
		end

		if gunTracerLine and CONFIG.ESP.ShowTracers then
			local sp, onScr = camera:WorldToViewportPoint(gunPart.Position)
			if onScr and sp.Z > 0 then
				gunTracerLine.From = screenBottomCenter
				gunTracerLine.To = Vector2.new(sp.X, sp.Y)
				gunTracerLine.Visible = true
			else
				gunTracerLine.Visible = false
			end
		elseif gunTracerLine then
			gunTracerLine.Visible = false
		end
	else
		if gunBillboard then
			gunBillboard.Enabled = false
		end
		if gunTracerLine then
			gunTracerLine.Visible = false
		end
	end
end

Players.PlayerRemoving:Connect(clearPlayerESP)

-- ==========================================
-- AIMBOT СИСТЕМА (FOV, WALLCHECK, PREDICTION, SMOOTH)
-- ==========================================
local fovCircle = nil
if hasDrawing then
	pcall(function()
		fovCircle = DrawingLib.new("Circle")
		fovCircle.Thickness = 1.3
		fovCircle.NumSides = 64
		fovCircle.Filled = false
		fovCircle.Transparency = 0.45
		fovCircle.Color = THEME.Accent
		fovCircle.Visible = false
	end)
end

local function isTargetVisible(fromPos, targetPart, targetChar)
	if not CONFIG.Aimbot.WallCheck then
		return true
	end
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	local ignoreList = {}
	if localPlayer.Character then
		table.insert(ignoreList, localPlayer.Character)
	end
	if targetChar then
		table.insert(ignoreList, targetChar)
	end
	rayParams.FilterDescendantsInstances = ignoreList

	local dir = targetPart.Position - fromPos
	local result = Workspace:Raycast(fromPos, dir, rayParams)
	return result == nil
end

local function isAimbotActive()
	if not CONFIG.Aimbot.Enabled then
		return false
	end
	if CONFIG.Aimbot.HoldRightClick then
		return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
	end
	return true
end

local function getBestAimTarget()
	local center = Vector2.new(camera.ViewportSize.X * 0.5, camera.ViewportSize.Y * 0.5)
	local myChar = localPlayer.Character
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
	local camPos = camera.CFrame.Position

	local bestPart = nil
	local bestScore = math.huge

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= localPlayer and plr.Character then
			local hum = plr.Character:FindFirstChildOfClass("Humanoid")
			local root = plr.Character:FindFirstChild("HumanoidRootPart")
			local part = plr.Character:FindFirstChild(CONFIG.Aimbot.HitPart) or root

			if hum and hum.Health > 0 and root and part then
				local role = getPlayerRole(plr)
				local roleMatches = true
				if CONFIG.Aimbot.TargetMode == "Murderer" then
					roleMatches = (role == "Murderer")
				elseif CONFIG.Aimbot.TargetMode == "Sheriff" then
					roleMatches = (role == "Sheriff")
				end

				if roleMatches then
					local aimPos = part.Position
					if CONFIG.Aimbot.PredictMovement then
						aimPos = aimPos + (root.AssemblyLinearVelocity * CONFIG.Aimbot.PredictionLead)
					end

					local screenPos, onScreen = camera:WorldToViewportPoint(aimPos)
					if onScreen and screenPos.Z > 0 then
						local screenDist = (Vector2.new(screenPos.X, screenPos.Y) - center).Magnitude
						if screenDist <= CONFIG.Aimbot.FovRadius then
							if isTargetVisible(camPos, part, plr.Character) then
								local metric = screenDist
								if CONFIG.Aimbot.TargetMode == "Closest" and myRoot then
									metric = (root.Position - myRoot.Position).Magnitude
								end
								if metric < bestScore then
									bestScore = metric
									bestPart = { Position = aimPos }
								end
							end
						end
					end
				end
			end
		end
	end

	return bestPart
end

local function updateAimbot()
	local center = Vector2.new(camera.ViewportSize.X * 0.5, camera.ViewportSize.Y * 0.5)
	if fovCircle then
		fovCircle.Position = center
		fovCircle.Radius = CONFIG.Aimbot.FovRadius
		fovCircle.Visible = CONFIG.Aimbot.Enabled and CONFIG.Aimbot.ShowFov
	end

	if not isAimbotActive() then
		return
	end

	local target = getBestAimTarget()
	if not target then
		return
	end

	local currentCF = camera.CFrame
	local desiredCF = CFrame.lookAt(currentCF.Position, target.Position)
	local alpha = math.clamp(CONFIG.Aimbot.Smoothness, 0.03, 1)
	camera.CFrame = currentCF:Lerp(desiredCF, alpha)
end

-- ==========================================
-- ПОСТРОЕНИЕ ПРИЯТНОГО ИНТЕРФЕЙСА (БЕЗ НЕОНА)
-- ==========================================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "MM2CleanUtilityV3"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = guiParent

local function corner(parent, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 8)
	c.Parent = parent
	return c
end

local function stroke(parent, col, thick)
	local s = Instance.new("UIStroke")
	s.Color = col or THEME.Stroke
	s.Thickness = thick or 1
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function pad(parent, t, b, l, r)
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, t or 8)
	p.PaddingBottom = UDim.new(0, b or t or 8)
	p.PaddingLeft = UDim.new(0, l or t or 8)
	p.PaddingRight = UDim.new(0, r or t or 8)
	p.Parent = parent
	return p
end

local mainWindow = Instance.new("Frame")
mainWindow.Name = "MainWindow"
mainWindow.Size = UDim2.fromOffset(CONFIG.UI.WindowWidth, CONFIG.UI.WindowHeight)
mainWindow.Position = UDim2.new(0.5, -CONFIG.UI.WindowWidth * 0.5, 0.5, -CONFIG.UI.WindowHeight * 0.5)
mainWindow.BackgroundColor3 = THEME.Bg
mainWindow.BorderSizePixel = 0
mainWindow.ClipsDescendants = true
mainWindow.Parent = screenGui
corner(mainWindow, 12)
stroke(mainWindow, THEME.Stroke, 1)

local uiScale = Instance.new("UIScale")
uiScale.Scale = 0.95
uiScale.Parent = mainWindow

-- Верхняя панель
local topBar = Instance.new("Frame")
topBar.Size = UDim2.new(1, 0, 0, 44)
topBar.BackgroundColor3 = THEME.Panel
topBar.BorderSizePixel = 0
topBar.Parent = mainWindow
stroke(topBar, THEME.Stroke, 1)
pad(topBar, 0, 0, 14, 12)

local titleLbl = Instance.new("TextLabel")
titleLbl.Size = UDim2.new(0.55, 0, 1, 0)
titleLbl.BackgroundTransparency = 1
titleLbl.Font = Enum.Font.GothamSemibold
titleLbl.TextSize = 15
titleLbl.TextColor3 = THEME.Text
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.Text = "MM2  •  Clean Suite"
titleLbl.Parent = topBar

local roleSummaryLbl = Instance.new("TextLabel")
roleSummaryLbl.Size = UDim2.new(0.32, 0, 1, 0)
roleSummaryLbl.Position = UDim2.new(0.54, 0, 0, 0)
roleSummaryLbl.BackgroundTransparency = 1
roleSummaryLbl.Font = Enum.Font.GothamMedium
roleSummaryLbl.TextSize = 11
roleSummaryLbl.TextColor3 = THEME.Muted
roleSummaryLbl.TextXAlignment = Enum.TextXAlignment.Right
roleSummaryLbl.TextTruncate = Enum.TextTruncate.AtEnd
roleSummaryLbl.Text = "M: —  |  S: —"
roleSummaryLbl.Parent = topBar

local minBtn = Instance.new("TextButton")
minBtn.Size = UDim2.fromOffset(68, 26)
minBtn.Position = UDim2.new(1, -68, 0.5, -13)
minBtn.BackgroundColor3 = THEME.Card
minBtn.Font = Enum.Font.GothamMedium
minBtn.TextSize = 12
minBtn.TextColor3 = THEME.Muted
minBtn.Text = "Свернуть"
minBtn.AutoButtonColor = false
minBtn.Parent = topBar
corner(minBtn, 6)
stroke(minBtn, THEME.Stroke, 1)

-- Перетаскивание окна за шапку
do
	local dragging, dragStart, startPos
	topBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = mainWindow.Position
		end
	end)
	topBar.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			mainWindow.Position = UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)
		end
	end)
end

-- Тело окна
local bodyFrame = Instance.new("Frame")
bodyFrame.Size = UDim2.new(1, 0, 1, -44)
bodyFrame.Position = UDim2.fromOffset(0, 44)
bodyFrame.BackgroundTransparency = 1
bodyFrame.Parent = mainWindow

local sidebar = Instance.new("Frame")
sidebar.Size = UDim2.new(0, 142, 1, 0)
sidebar.BackgroundColor3 = THEME.Panel
sidebar.BorderSizePixel = 0
sidebar.Parent = bodyFrame
stroke(sidebar, THEME.Stroke, 1)
pad(sidebar, 10, 10, 10, 10)

local sideLayout = Instance.new("UIListLayout")
sideLayout.Padding = UDim.new(0, 6)
sideLayout.SortOrder = Enum.SortOrder.LayoutOrder
sideLayout.Parent = sidebar

local contentHost = Instance.new("Frame")
contentHost.Size = UDim2.new(1, -142, 1, 0)
contentHost.Position = UDim2.fromOffset(142, 0)
contentHost.BackgroundTransparency = 1
contentHost.Parent = bodyFrame
pad(contentHost, 12, 12, 12, 12)

local pages = {}
local tabButtons = {}

local function createTab(name, order)
	local page = Instance.new("ScrollingFrame")
	page.Name = name
	page.Size = UDim2.fromScale(1, 1)
	page.BackgroundTransparency = 1
	page.ScrollBarThickness = 3
	page.ScrollBarImageColor3 = THEME.Stroke
	page.CanvasSize = UDim2.new(0, 0, 0, 0)
	page.AutomaticCanvasSize = Enum.AutomaticSize.Y
	page.Visible = false
	page.Parent = contentHost

	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 8)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = page

	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 36)
	btn.LayoutOrder = order
	btn.BackgroundColor3 = THEME.Panel
	btn.Font = Enum.Font.GothamMedium
	btn.TextSize = 13
	btn.TextColor3 = THEME.Muted
	btn.TextXAlignment = Enum.TextXAlignment.Left
	btn.Text = name
	btn.AutoButtonColor = false
	btn.Parent = sidebar
	corner(btn, 8)
	pad(btn, 0, 0, 10, 10)

	btn.MouseEnter:Connect(function()
		if pages[name] and not pages[name].Visible then
			TweenService:Create(btn, TWEEN_FAST, { BackgroundColor3 = THEME.CardHover, TextColor3 = THEME.Text }):Play()
		end
	end)
	btn.MouseLeave:Connect(function()
		if pages[name] and not pages[name].Visible then
			TweenService:Create(btn, TWEEN_FAST, { BackgroundColor3 = THEME.Panel, TextColor3 = THEME.Muted }):Play()
		end
	end)

	pages[name] = page
	tabButtons[name] = btn
	return page, btn
end

local function selectTab(name)
	for tabName, page in pairs(pages) do
		local btn = tabButtons[tabName]
		local isActive = (tabName == name)
		page.Visible = isActive
		TweenService:Create(btn, TWEEN_FAST, {
			BackgroundColor3 = isActive and THEME.Card or THEME.Panel,
			TextColor3 = isActive and THEME.Text or THEME.Muted,
		}):Play()
	end
end

-- Компоненты гибкой настройки: Toggle, Slider, Segmented Selector, Action Button
local function makeToggle(parent, title, desc, initial, onChange)
	local state = initial == true

	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, 0, 0, 52)
	card.BackgroundColor3 = THEME.Card
	card.BorderSizePixel = 0
	card.Parent = parent
	corner(card, 8)
	stroke(card, THEME.Stroke, 1)
	pad(card, 8, 8, 12, 12)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0.76, 0, 0, 18)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamSemibold
	lbl.TextSize = 13
	lbl.TextColor3 = THEME.Text
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Text = title
	lbl.Parent = card

	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.new(0.76, 0, 0, 15)
	sub.Position = UDim2.fromOffset(0, 19)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.Gotham
	sub.TextSize = 11
	sub.TextColor3 = THEME.Muted
	sub.TextXAlignment = Enum.TextXAlignment.Left
	sub.Text = desc
	sub.Parent = card

	local pill = Instance.new("TextButton")
	pill.Size = UDim2.fromOffset(44, 24)
	pill.Position = UDim2.new(1, -44, 0.5, -12)
	pill.BackgroundColor3 = state and THEME.Accent or THEME.Panel
	pill.Text = ""
	pill.AutoButtonColor = false
	pill.Parent = card
	corner(pill, 12)
	stroke(pill, THEME.Stroke, 1)

	local knob = Instance.new("Frame")
	knob.Size = UDim2.fromOffset(18, 18)
	knob.Position = state and UDim2.fromOffset(23, 3) or UDim2.fromOffset(3, 3)
	knob.BackgroundColor3 = THEME.Text
	knob.BorderSizePixel = 0
	knob.Parent = pill
	corner(knob, 9)

	local function apply(val)
		state = val
		TweenService:Create(pill, TWEEN_FAST, { BackgroundColor3 = state and THEME.Accent or THEME.Panel }):Play()
		TweenService:Create(knob, TWEEN_FAST, { Position = state and UDim2.fromOffset(23, 3) or UDim2.fromOffset(3, 3) }):Play()
		if onChange then
			onChange(state)
		end
	end

	pill.MouseButton1Click:Connect(function()
		apply(not state)
	end)

	return apply
end

local function makeSlider(parent, title, minVal, maxVal, defaultVal, decimals, suffix, onChange)
	local dec = decimals or 2
	local mult = 10 ^ dec
	local current = math.clamp(defaultVal, minVal, maxVal)

	local function fmt(v)
		local rounded = math.floor(v * mult + 0.5) / mult
		return tostring(rounded) .. (suffix or "")
	end

	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, 0, 0, 56)
	card.BackgroundColor3 = THEME.Card
	card.BorderSizePixel = 0
	card.Parent = parent
	corner(card, 8)
	stroke(card, THEME.Stroke, 1)
	pad(card, 8, 8, 12, 12)

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(0.65, 0, 0, 18)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamSemibold
	titleLbl.TextSize = 12
	titleLbl.TextColor3 = THEME.Text
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.Text = title
	titleLbl.Parent = card

	local valLbl = Instance.new("TextLabel")
	valLbl.Size = UDim2.new(0.35, 0, 0, 18)
	valLbl.Position = UDim2.new(0.65, 0, 0, 0)
	valLbl.BackgroundTransparency = 1
	valLbl.Font = Enum.Font.GothamMedium
	valLbl.TextSize = 12
	valLbl.TextColor3 = THEME.Accent
	valLbl.TextXAlignment = Enum.TextXAlignment.Right
	valLbl.Text = fmt(current)
	valLbl.Parent = card

	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, 0, 0, 8)
	track.Position = UDim2.fromOffset(0, 28)
	track.BackgroundColor3 = THEME.Panel
	track.BorderSizePixel = 0
	track.Parent = card
	corner(track, 4)
	stroke(track, THEME.Stroke, 1)

	local ratioInit = (current - minVal) / math.max(1e-6, (maxVal - minVal))
	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(ratioInit, 0, 1, 0)
	fill.BackgroundColor3 = THEME.Accent
	fill.BorderSizePixel = 0
	fill.Parent = track
	corner(fill, 4)

	local thumb = Instance.new("TextButton")
	thumb.Size = UDim2.fromOffset(16, 16)
	thumb.AnchorPoint = Vector2.new(0.5, 0.5)
	thumb.Position = UDim2.new(ratioInit, 0, 0.5, 0)
	thumb.BackgroundColor3 = THEME.Text
	thumb.Text = ""
	thumb.AutoButtonColor = false
	thumb.Parent = track
	corner(thumb, 8)

	local sliding = false

	local function updateFromX(absX)
		local rel = math.clamp((absX - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
		local rawVal = minVal + (maxVal - minVal) * rel
		local snapped = math.floor(rawVal * mult + 0.5) / mult
		current = math.clamp(snapped, minVal, maxVal)
		local norm = (current - minVal) / math.max(1e-6, (maxVal - minVal))

		valLbl.Text = fmt(current)
		TweenService:Create(fill, TWEEN_FAST, { Size = UDim2.new(norm, 0, 1, 0) }):Play()
		TweenService:Create(thumb, TWEEN_FAST, { Position = UDim2.new(norm, 0, 0.5, 0) }):Play()

		if onChange then
			onChange(current)
		end
	end

	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			sliding = true
			updateFromX(input.Position.X)
		end
	end)

	thumb.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			sliding = true
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			sliding = false
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if sliding and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			updateFromX(input.Position.X)
		end
	end)
end

local function makeSelector(parent, title, options, initialValue, onSelect)
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, 0, 0, 62)
	card.BackgroundColor3 = THEME.Card
	card.BorderSizePixel = 0
	card.Parent = parent
	corner(card, 8)
	stroke(card, THEME.Stroke, 1)
	pad(card, 8, 8, 10, 10)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 0, 16)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamSemibold
	lbl.TextSize = 12
	lbl.TextColor3 = THEME.Text
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Text = title
	lbl.Parent = card

	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 26)
	row.Position = UDim2.fromOffset(0, 20)
	row.BackgroundTransparency = 1
	row.Parent = card

	local hLayout = Instance.new("UIListLayout")
	hLayout.FillDirection = Enum.FillDirection.Horizontal
	hLayout.Padding = UDim.new(0, 6)
	hLayout.SortOrder = Enum.SortOrder.LayoutOrder
	hLayout.Parent = row

	local buttons = {}
	local count = math.max(1, #options)
	local gapTotal = 6 * (count - 1)

	local function setOption(val)
		for opt, b in pairs(buttons) do
			local active = (opt == val)
			TweenService:Create(b, TWEEN_FAST, {
				BackgroundColor3 = active and THEME.Accent or THEME.Panel,
				TextColor3 = active and THEME.Text or THEME.Muted,
			}):Play()
		end
		if onSelect then
			onSelect(val)
		end
	end

	for i, opt in ipairs(options) do
		local b = Instance.new("TextButton")
		b.LayoutOrder = i
		b.Size = UDim2.new(1 / count, -gapTotal / count, 1, 0)
		b.BackgroundColor3 = (opt == initialValue) and THEME.Accent or THEME.Panel
		b.Font = Enum.Font.GothamMedium
		b.TextSize = 11
		b.TextColor3 = (opt == initialValue) and THEME.Text or THEME.Muted
		b.Text = tostring(opt)
		b.AutoButtonColor = false
		b.Parent = row
		corner(b, 6)
		stroke(b, THEME.Stroke, 1)

		b.MouseButton1Click:Connect(function()
			setOption(opt)
		end)
		buttons[opt] = b
	end
end

local function makeActionButton(parent, title, accentColor, onClick)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 38)
	btn.BackgroundColor3 = THEME.Card
	btn.Font = Enum.Font.GothamSemibold
	btn.TextSize = 13
	btn.TextColor3 = accentColor or THEME.Text
	btn.Text = title
	btn.AutoButtonColor = false
	btn.Parent = parent
	corner(btn, 8)
	stroke(btn, accentColor or THEME.Stroke, 1)

	btn.MouseEnter:Connect(function()
		TweenService:Create(btn, TWEEN_FAST, { BackgroundColor3 = THEME.CardHover }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(btn, TWEEN_FAST, { BackgroundColor3 = THEME.Card }):Play()
	end)
	btn.MouseButton1Click:Connect(function()
		TweenService:Create(btn, TWEEN_FAST, { BackgroundColor3 = THEME.Panel }):Play()
		task.delay(0.12, function()
			if btn.Parent then
				TweenService:Create(btn, TWEEN_FAST, { BackgroundColor3 = THEME.Card }):Play()
			end
		end)
		if onClick then
			onClick()
		end
	end)
	return btn
end

-- ==========================================
-- ВКЛАДКИ: ESP / AIMBOT / TELEPORT / НАСТРОЙКИ
-- ==========================================
local espPage, espBtn = createTab("ESP", 1)
local aimPage, aimBtn = createTab("Aimbot", 2)
local tpPage, tpBtn = createTab("Teleport", 3)
local cfgPage, cfgBtn = createTab("Настройки", 4)

espBtn.MouseButton1Click:Connect(function() selectTab("ESP") end)
aimBtn.MouseButton1Click:Connect(function() selectTab("Aimbot") end)
tpBtn.MouseButton1Click:Connect(function() selectTab("Teleport") end)
cfgBtn.MouseButton1Click:Connect(function() selectTab("Настройки") end)

-- --- ESP TAB ---
makeToggle(espPage, "Включить ESP", "Подсветка игроков по ролям и объектов", CONFIG.ESP.Enabled, function(v) CONFIG.ESP.Enabled = v end)
makeToggle(espPage, "Имена игроков", "Отображать DisplayName над игроком", CONFIG.ESP.ShowNames, function(v) CONFIG.ESP.ShowNames = v end)
makeToggle(espPage, "Роль (Murderer / Sheriff / Innocent)", "Цветовая индикация ролей", CONFIG.ESP.ShowRole, function(v) CONFIG.ESP.ShowRole = v end)
makeToggle(espPage, "Дистанция в метрах", "Расстояние от вашего персонажа", CONFIG.ESP.ShowDistance, function(v) CONFIG.ESP.ShowDistance = v end)
makeToggle(espPage, "Подсветка выпавшего пистолета", "Отмечает GunDrop шерифа", CONFIG.ESP.ShowGunDrop, function(v) CONFIG.ESP.ShowGunDrop = v end)
makeToggle(espPage, "Линии (Tracers)", "Линии от нижнего центра экрана (Drawing API)", CONFIG.ESP.ShowTracers, function(v) CONFIG.ESP.ShowTracers = v end)
makeToggle(espPage, "Фильтр: Murderer", "Показывать убийцу", CONFIG.ESP.FilterMurderer, function(v) CONFIG.ESP.FilterMurderer = v end)
makeToggle(espPage, "Фильтр: Sheriff", "Показывать шерифа", CONFIG.ESP.FilterSheriff, function(v) CONFIG.ESP.FilterSheriff = v end)
makeToggle(espPage, "Фильтр: Innocent", "Показывать мирных игроков", CONFIG.ESP.FilterInnocent, function(v) CONFIG.ESP.FilterInnocent = v end)
makeSlider(espPage, "Прозрачность заливки ESP", 0.2, 0.95, CONFIG.ESP.FillTransparency, 2, "", function(v) CONFIG.ESP.FillTransparency = v end)
makeSlider(espPage, "Прозрачность контура ESP", 0, 0.9, CONFIG.ESP.OutlineTransparency, 2, "", function(v) CONFIG.ESP.OutlineTransparency = v end)

-- --- AIMBOT TAB ---
makeToggle(aimPage, "Включить Aimbot", "Плавное наведение камеры на цель в пределах FOV", CONFIG.Aimbot.Enabled, function(v) CONFIG.Aimbot.Enabled = v end)
makeToggle(aimPage, "Наводить только при зажатой ПКМ", "Работает при удержании правой кнопки мыши", CONFIG.Aimbot.HoldRightClick, function(v) CONFIG.Aimbot.HoldRightClick = v end)
makeSelector(aimPage, "Приоритет цели", { "Murderer", "Sheriff", "Closest" }, CONFIG.Aimbot.TargetMode, function(v) CONFIG.Aimbot.TargetMode = v end)
makeSelector(aimPage, "Часть тела", { "Head", "HumanoidRootPart" }, CONFIG.Aimbot.HitPart, function(v) CONFIG.Aimbot.HitPart = v end)
makeSlider(aimPage, "Плавность наведения", 0.05, 1.0, CONFIG.Aimbot.Smoothness, 2, "", function(v) CONFIG.Aimbot.Smoothness = v end)
makeSlider(aimPage, "Радиус FOV (px)", 30, 360, CONFIG.Aimbot.FovRadius, 0, "px", function(v) CONFIG.Aimbot.FovRadius = v end)
makeToggle(aimPage, "Показать круг FOV", "Отображает область захвата в центре экрана", CONFIG.Aimbot.ShowFov, function(v) CONFIG.Aimbot.ShowFov = v end)
makeToggle(aimPage, "Проверка стен (WallCheck)", "Не наводит на цели за препятствиями", CONFIG.Aimbot.WallCheck, function(v) CONFIG.Aimbot.WallCheck = v end)
makeToggle(aimPage, "Упреждение движения", "Компенсирует скорость перемещения цели", CONFIG.Aimbot.PredictMovement, function(v) CONFIG.Aimbot.PredictMovement = v end)
makeSlider(aimPage, "Коэффициент упреждения", 0.02, 0.35, CONFIG.Aimbot.PredictionLead, 2, "s", function(v) CONFIG.Aimbot.PredictionLead = v end)

-- --- TELEPORT TAB ---
makeActionButton(tpPage, "Телепорт к Murderer", THEME.Murderer, function()
	teleportToPlayer(findRolePlayer("Murderer"))
end)
makeActionButton(tpPage, "Телепорт к Sheriff", THEME.Sheriff, function()
	teleportToPlayer(findRolePlayer("Sheriff"))
end)
makeActionButton(tpPage, "Подобрать выпавший пистолет (GunDrop)", THEME.GunDrop, function()
	teleportToGunDrop()
end)
makeActionButton(tpPage, "Телепорт к ближайшей монете", THEME.Innocent, function()
	local coin = findNearestCoinPart()
	if coin then
		teleportToCFrame(coin.CFrame)
	end
end)
makeSlider(tpPage, "Безопасный отступ по высоте", 1.0, 8.0, CONFIG.Teleport.SafeOffsetY, 1, " stud", function(v) CONFIG.Teleport.SafeOffsetY = v end)
makeSlider(tpPage, "Длительность подлёта (0 = мгновенно)", 0, 0.8, CONFIG.Teleport.TweenSpeed, 2, "s", function(v) CONFIG.Teleport.TweenSpeed = v end)
makeToggle(tpPage, "Авто-сбор монет", "Периодически перемещает к ближайшей монете", CONFIG.Teleport.AutoCollectCoins, function(v) CONFIG.Teleport.AutoCollectCoins = v end)
makeSlider(tpPage, "Интервал авто-сбора монет", 0.1, 1.5, CONFIG.Teleport.CoinInterval, 2, "s", function(v) CONFIG.Teleport.CoinInterval = v end)

-- --- SETTINGS TAB ---
makeSlider(cfgPage, "Ширина окна", 460, 760, CONFIG.UI.WindowWidth, 0, "px", function(v)
	CONFIG.UI.WindowWidth = v
	if not CONFIG.UI.Minimized then
		mainWindow.Size = UDim2.fromOffset(CONFIG.UI.WindowWidth, CONFIG.UI.WindowHeight)
	end
end)
makeSlider(cfgPage, "Высота окна", 290, 520, CONFIG.UI.WindowHeight, 0, "px", function(v)
	CONFIG.UI.WindowHeight = v
	if not CONFIG.UI.Minimized then
		mainWindow.Size = UDim2.fromOffset(CONFIG.UI.WindowWidth, CONFIG.UI.WindowHeight)
	end
end)
makeActionButton(cfgPage, "Выгрузить интерфейс и очистить ESP", THEME.Murderer, function()
	for plr in pairs(espEntries) do
		clearPlayerESP(plr)
	end
	if gunBillboard then
		gunBillboard:Destroy()
		gunBillboard = nil
	end
	if gunTracerLine then
		pcall(function() gunTracerLine:Remove() end)
		gunTracerLine = nil
	end
	if fovCircle then
		pcall(function() fovCircle:Remove() end)
		fovCircle = nil
	end
	screenGui:Destroy()
end)

-- ==========================================
-- СВОРАЧИВАНИЕ И ГОРЯЧАЯ КЛАВИША
-- ==========================================
local function setMinimized(state)
	CONFIG.UI.Minimized = state
	minBtn.Text = state and "Открыть" or "Свернуть"
	local targetSize = state and UDim2.fromOffset(CONFIG.UI.WindowWidth, 44) or UDim2.fromOffset(CONFIG.UI.WindowWidth, CONFIG.UI.WindowHeight)
	TweenService:Create(mainWindow, TWEEN_MED, { Size = targetSize }):Play()
end

minBtn.MouseButton1Click:Connect(function()
	setMinimized(not CONFIG.UI.Minimized)
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == CONFIG.UI.ToggleKey then
		setMinimized(not CONFIG.UI.Minimized)
	end
end)

-- ==========================================
-- ЦИКЛЫ ОБНОВЛЕНИЯ
-- ==========================================
RunService.RenderStepped:Connect(function()
	updateESP()
	updateAimbot()
end)

task.spawn(function()
	while screenGui.Parent do
		local mPlr = findRolePlayer("Murderer")
		local sPlr = findRolePlayer("Sheriff")
		roleSummaryLbl.Text = string.format("M: %s  |  S: %s", mPlr and mPlr.DisplayName or "—", sPlr and sPlr.DisplayName or "—")
		task.wait(0.8)
	end
end)

task.spawn(function()
	while screenGui.Parent do
		if CONFIG.Teleport.AutoCollectCoins then
			local coin = findNearestCoinPart()
			if coin then
				teleportToCFrame(coin.CFrame)
			end
		end
		task.wait(CONFIG.Teleport.CoinInterval)
	end
end)

selectTab("ESP")
TweenService:Create(uiScale, TWEEN_MED, { Scale = 1 }):Play()
