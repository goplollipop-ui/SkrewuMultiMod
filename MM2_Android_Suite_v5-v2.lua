-- MM2 Clean Utility (v5 - Android Touch & Joystick Edition)
-- Спокойный матовый интерфейс без неона, плавные анимации, ESP (Box / Skeleton / HP Bar), Aimbot, Teleport, Android Fly и Emotion.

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

if guiParent:FindFirstChild("MM2CleanUtilityV5") then
	guiParent.MM2CleanUtilityV5:Destroy()
end

-- Цветовая палитра (мягкий графит без кислотного неона)
local THEME = {
	Bg = Color3.fromRGB(18, 19, 22),
	Panel = Color3.fromRGB(25, 27, 31),
	Card = Color3.fromRGB(32, 35, 40),
	CardHover = Color3.fromRGB(38, 42, 48),
	Stroke = Color3.fromRGB(48, 52, 60),
	Text = Color3.fromRGB(236, 239, 244),
	Muted = Color3.fromRGB(146, 152, 162),
	Accent = Color3.fromRGB(94, 128, 182),
	ActiveGradA = Color3.fromRGB(82, 124, 194), -- первый оттенок синего для активного элемента
	ActiveGradB = Color3.fromRGB(118, 156, 214), -- второй оттенок синего для активного элемента
	Innocent = Color3.fromRGB(78, 156, 120),
	Sheriff = Color3.fromRGB(94, 128, 182),
	Murderer = Color3.fromRGB(182, 82, 82),
	GunDrop = Color3.fromRGB(204, 168, 76),
	White = Color3.fromRGB(245, 247, 250),
	Red = Color3.fromRGB(196, 86, 86),
	Green = Color3.fromRGB(82, 168, 124),
	Yellow = Color3.fromRGB(214, 178, 82),
}

local FOV_COLORS = {
	White = THEME.White,
	Blue = THEME.Accent,
	Red = THEME.Red,
	Green = THEME.Green,
	Yellow = THEME.Yellow,
}

local TWEEN_FAST = TweenInfo.new(0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local TWEEN_MED = TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

-- Всё выключено по умолчанию при запуске
local CONFIG = {
	ESP = {
		Enabled = false,
		ShowNames = false,
		ShowRole = false,
		ShowDistance = false,
		ShowTracers = false,
		ShowGunDrop = false,
		FilterMurderer = true,
		FilterSheriff = true,
		FilterInnocent = true,
		FillTransparency = 0.78,
		OutlineTransparency = 0.15,
		BoxEnabled = false,
		BoxStyle = "Full",
		BoxThickness = 1.5,
		HpBarEnabled = false,
		SkeletonEnabled = false,
		SkeletonThickness = 1.4,
	},
	Aimbot = {
		Enabled = false,
		HoldRightClick = false,
		TargetMode = "Murderer",
		HitPart = "Head",
		Smoothness = 0.22,
		FovRadius = 140,
		ShowFov = false,
		FovColorName = "White",
		FovThickness = 1.5,
		WallCheck = true,
		PredictMovement = true,
		PredictionLead = 0.12,
	},
	Teleport = {
		SafeOffsetY = 3.2,
		TweenSpeed = 0.22,
		AutoCollectCoins = false,
		CoinInterval = 0.25,
	},
	Fly = {
		Enabled = false,
		Speed = 42,
		VerticalSpeed = 36,
		Smoothness = 0.22,
		UseJoystick = true,
		ShowMobileButtons = true,
	},
	UI = {
		WindowWidth = 560,
		WindowHeight = 365,
		Minimized = false,
		ToggleKey = Enum.KeyCode.RightShift,
	},
}

Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	if Workspace.CurrentCamera then
		camera = Workspace.CurrentCamera
	end
end)

local drawingOk, DrawingLib = pcall(function()
	return Drawing
end)
local hasDrawing = drawingOk and type(DrawingLib) == "table" and type(DrawingLib.new) == "function"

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
-- ТЕЛЕПОРТАЦИЯ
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
-- FLY СИСТЕМА ДЛЯ АНДРОИДА (ДЖОЙСТИК + КНОПКА ПРЫЖКА/ВВЕРХ + СПУСК)
-- ==========================================
local flyVelocity = Vector3.zero
local flyBodyVel = nil
local flyBodyGyro = nil
local mobileUpHeld = false
local mobileDownHeld = false
local lastJumpTime = 0

local mobileFlyGui = Instance.new("ScreenGui")
mobileFlyGui.Name = "CleanAndroidFlyControls"
mobileFlyGui.ResetOnSpawn = false
mobileFlyGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
mobileFlyGui.Parent = guiParent

local mobileBtnHolder = Instance.new("Frame")
mobileBtnHolder.Size = UDim2.fromOffset(74, 152)
mobileBtnHolder.Position = UDim2.new(1, -92, 0.62, -76)
mobileBtnHolder.BackgroundTransparency = 1
mobileBtnHolder.Visible = false
mobileBtnHolder.Parent = mobileFlyGui

local function makeMobileFlyBtn(name, text, posY, onHoldChanged, onClickAction)
	local b = Instance.new("TextButton")
	b.Name = name
	b.Size = UDim2.fromOffset(68, 68)
	b.Position = UDim2.new(0.5, -34, 0, posY)
	b.BackgroundColor3 = THEME.Panel
	b.BackgroundTransparency = 0.12
	b.Text = text
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	b.TextColor3 = THEME.Text
	b.AutoButtonColor = false
	b.Parent = mobileBtnHolder

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = b

	local s = Instance.new("UIStroke")
	s.Color = THEME.ActiveGradB
	s.Thickness = 1.5
	s.Parent = b

	b.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			b.BackgroundColor3 = THEME.ActiveGradA
			if onHoldChanged then
				onHoldChanged(true)
			end
			if onClickAction then
				onClickAction()
			end
		end
	end)

	b.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			b.BackgroundColor3 = THEME.Panel
			if onHoldChanged then
				onHoldChanged(false)
			end
		end
	end)

	return b
end

-- Кнопка прыжка / набора высоты (в стиле кнопки прыжка на Android)
makeMobileFlyBtn("FlyJumpUpBtn", "JUMP /
UP", 0, function(held)
	mobileUpHeld = held
end, function()
	local now = os.clock()
	if (now - lastJumpTime) < 0.28 then
		local char = localPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.Jump = true
		end
	end
	lastJumpTime = now
end)

-- Кнопка плавного снижения
makeMobileFlyBtn("FlyDownBtn", "DOWN", 82, function(held)
	mobileDownHeld = held
end, nil)

-- Перехват стандартной кнопки прыжка Android (Humanoid.Jumping / JumpRequest)
local function hookMobileJump(char)
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	hum:GetPropertyChangedSignal("Jump"):Connect(function()
		if CONFIG.Fly.Enabled and hum.Jump then
			mobileUpHeld = true
			task.delay(0.22, function()
				mobileUpHeld = false
			end)
		end
	end)
	hum.StateChanged:Connect(function(_, newState)
		if CONFIG.Fly.Enabled and newState == Enum.HumanoidStateType.Jumping then
			mobileUpHeld = true
			task.delay(0.24, function()
				mobileUpHeld = false
			end)
		end
	end)
end

if localPlayer.Character then
	hookMobileJump(localPlayer.Character)
end
localPlayer.CharacterAdded:Connect(function(char)
	flyBodyVel = nil
	flyBodyGyro = nil
	flyVelocity = Vector3.zero
	mobileUpHeld = false
	mobileDownHeld = false
	task.defer(function()
		hookMobileJump(char)
	end)
end)

UserInputService.JumpRequest:Connect(function()
	if CONFIG.Fly.Enabled then
		mobileUpHeld = true
		task.delay(0.22, function()
			mobileUpHeld = false
		end)
	end
end)

local function stopFly()
	mobileUpHeld = false
	mobileDownHeld = false
	mobileBtnHolder.Visible = false
	if flyBodyVel then
		flyBodyVel:Destroy()
		flyBodyVel = nil
	end
	if flyBodyGyro then
		flyBodyGyro:Destroy()
		flyBodyGyro = nil
	end
	flyVelocity = Vector3.zero
	local char = localPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.PlatformStand = false
	end
end

local function ensureFlyRig(root, hum)
	if hum then
		hum.PlatformStand = true
	end

	if not flyBodyVel or flyBodyVel.Parent ~= root then
		if flyBodyVel then
			flyBodyVel:Destroy()
		end
		local bv = Instance.new("BodyVelocity")
		bv.Name = "CleanAndroidFly_Velocity"
		bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
		bv.Velocity = Vector3.zero
		bv.Parent = root
		flyBodyVel = bv
	end

	if not flyBodyGyro or flyBodyGyro.Parent ~= root then
		if flyBodyGyro then
			flyBodyGyro:Destroy()
		end
		local bg = Instance.new("BodyGyro")
		bg.Name = "CleanAndroidFly_Gyro"
		bg.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
		bg.P = 4500
		bg.CFrame = camera.CFrame
		bg.Parent = root
		flyBodyGyro = bg
	end
end

local function updateFly()
	local char = localPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")

	if not CONFIG.Fly.Enabled or not root then
		if mobileBtnHolder.Visible or flyBodyVel or flyBodyGyro then
			stopFly()
		end
		return
	end

	mobileBtnHolder.Visible = CONFIG.Fly.ShowMobileButtons
	ensureFlyRig(root, hum)

	local camCF = camera.CFrame
	local lookFlat = Vector3.new(camCF.LookVector.X, 0, camCF.LookVector.Z)
	if lookFlat.Magnitude > 1e-4 then
		lookFlat = lookFlat.Unit
	else
		lookFlat = Vector3.new(0, 0, -1)
	end
	local rightFlat = Vector3.new(camCF.RightVector.X, 0, camCF.RightVector.Z)
	if rightFlat.Magnitude > 1e-4 then
		rightFlat = rightFlat.Unit
	else
		rightFlat = Vector3.new(1, 0, 0)
	end

	local horizVel = Vector3.zero

	-- Управление виртуальным джойстиком Android (Humanoid.MoveDirection)
	if CONFIG.Fly.UseJoystick and hum and hum.MoveDirection.Magnitude > 0.03 then
		local md = hum.MoveDirection
		local forwardAmt = md:Dot(lookFlat)
		local rightAmt = md:Dot(rightFlat)
		local worldMove = (lookFlat * forwardAmt) + (rightFlat * rightAmt)
		if worldMove.Magnitude > 1 then
			worldMove = worldMove.Unit
		end
		horizVel = worldMove * (CONFIG.Fly.Speed * math.clamp(md.Magnitude, 0.15, 1))
	end

	-- Поддержка клавиатуры как запасной вариант
	local keyDir = Vector3.zero
	if UserInputService:IsKeyDown(Enum.KeyCode.W) then keyDir = keyDir + lookFlat end
	if UserInputService:IsKeyDown(Enum.KeyCode.S) then keyDir = keyDir - lookFlat end
	if UserInputService:IsKeyDown(Enum.KeyCode.D) then keyDir = keyDir + rightFlat end
	if UserInputService:IsKeyDown(Enum.KeyCode.A) then keyDir = keyDir - rightFlat end
	if keyDir.Magnitude > 1e-4 then
		horizVel = keyDir.Unit * CONFIG.Fly.Speed
	end

	-- Вертикальное движение по кнопке прыжка (или Space) и кнопке спуска (или Ctrl)
	local vertVel = 0
	local wantUp = mobileUpHeld or UserInputService:IsKeyDown(Enum.KeyCode.Space) or UserInputService:IsKeyDown(Enum.KeyCode.E) or (hum and hum.Jump)
	local wantDown = mobileDownHeld or UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.Q)

	if wantUp then
		vertVel = vertVel + CONFIG.Fly.VerticalSpeed
	end
	if wantDown then
		vertVel = vertVel - CONFIG.Fly.VerticalSpeed
	end

	local desiredVel = Vector3.new(horizVel.X, vertVel, horizVel.Z)
	local alpha = math.clamp(CONFIG.Fly.Smoothness, 0.04, 1)
	flyVelocity = flyVelocity:Lerp(desiredVel, alpha)

	if flyBodyVel then
		flyBodyVel.Velocity = flyVelocity
	end
	if flyBodyGyro then
		flyBodyGyro.CFrame = CFrame.lookAt(root.Position, root.Position + camCF.LookVector)
	end
end

-- ==========================================
-- ESP СИСТЕМА (HIGHLIGHT, BOX FULL/CORNER, HP BAR, SKELETON, TRACER)
-- ==========================================
local espEntries = {}
local gunBillboard = nil
local gunTracerLine = nil

local function makeLine(color, thickness)
	if not hasDrawing then
		return nil
	end
	local ok, line = pcall(function()
		local l = DrawingLib.new("Line")
		l.Visible = false
		l.Thickness = thickness or 1.5
		l.Transparency = 0.25
		l.Color = color or THEME.White
		return l
	end)
	return ok and line or nil
end

local function makeSquare(color, thickness, filled)
	if not hasDrawing then
		return nil
	end
	local ok, sq = pcall(function()
		local s = DrawingLib.new("Square")
		s.Visible = false
		s.Thickness = thickness or 1.5
		s.Filled = filled == true
		s.Transparency = filled and 0.85 or 0.2
		s.Color = color or THEME.White
		return s
	end)
	return ok and sq or nil
end

local function removeDrawingObj(obj)
	if obj then
		pcall(function()
			obj:Remove()
		end)
	end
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
	removeDrawingObj(entry.Tracer)

	if entry.BoxLines then
		for _, l in ipairs(entry.BoxLines) do
			removeDrawingObj(l)
		end
	end

	removeDrawingObj(entry.HpBg)
	removeDrawingObj(entry.HpFill)

	if entry.BoneLines then
		for _, l in ipairs(entry.BoneLines) do
			removeDrawingObj(l)
		end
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
	billboard.Size = UDim2.fromOffset(166, 44)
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

	local boxLines = {}
	for i = 1, 8 do
		boxLines[i] = makeLine(THEME.White, CONFIG.ESP.BoxThickness)
	end

	local hpBg = makeSquare(THEME.Bg, 1, true)
	local hpFill = makeSquare(THEME.Green, 1, true)

	local boneLines = {}
	for i = 1, 6 do
		boneLines[i] = makeLine(THEME.White, CONFIG.ESP.SkeletonThickness)
	end

	local entry = {
		Highlight = highlight,
		Billboard = billboard,
		TitleLabel = titleLbl,
		MetaLabel = metaLbl,
		Stroke = stroke,
		Tracer = makeLine(THEME.Text, 1.4),
		BoxLines = boxLines,
		HpBg = hpBg,
		HpFill = hpFill,
		BoneLines = boneLines,
	}
	espEntries[plr] = entry
	return entry
end

local function hidePlayerDrawings(entry)
	if entry.Tracer then
		entry.Tracer.Visible = false
	end
	if entry.BoxLines then
		for _, l in ipairs(entry.BoxLines) do
			l.Visible = false
		end
	end
	if entry.HpBg then
		entry.HpBg.Visible = false
	end
	if entry.HpFill then
		entry.HpFill.Visible = false
	end
	if entry.BoneLines then
		for _, l in ipairs(entry.BoneLines) do
			l.Visible = false
		end
	end
end

local function setSegment(line, a, b, color, thickness, visible)
	if not line then
		return
	end
	if not visible then
		line.Visible = false
		return
	end
	line.From = a
	line.To = b
	line.Color = color
	line.Thickness = thickness
	line.Visible = true
end

local function computeCharacterScreenBox(char, root)
	local cf, size = char:GetBoundingBox()
	if size.Magnitude < 0.2 then
		cf = root.CFrame
		size = Vector3.new(4, 5.5, 2)
	end

	local hx = size.X * 0.5
	local hy = size.Y * 0.5
	local hz = size.Z * 0.5

	local corners = {
		cf * Vector3.new(-hx, -hy, -hz),
		cf * Vector3.new(-hx, -hy, hz),
		cf * Vector3.new(-hx, hy, -hz),
		cf * Vector3.new(-hx, hy, hz),
		cf * Vector3.new(hx, -hy, -hz),
		cf * Vector3.new(hx, -hy, hz),
		cf * Vector3.new(hx, hy, -hz),
		cf * Vector3.new(hx, hy, hz),
	}

	local minX, minY = math.huge, math.huge
	local maxX, maxY = -math.huge, -math.huge
	local anyOnScreen = false

	for _, pt in ipairs(corners) do
		local sp, onScr = camera:WorldToViewportPoint(pt)
		if onScr and sp.Z > 0 then
			anyOnScreen = true
			if sp.X < minX then minX = sp.X end
			if sp.X > maxX then maxX = sp.X end
			if sp.Y < minY then minY = sp.Y end
			if sp.Y > maxY then maxY = sp.Y end
		end
	end

	if not anyOnScreen then
		return nil
	end

	local vp = camera.ViewportSize
	minX = math.clamp(minX, 0, vp.X)
	maxX = math.clamp(maxX, 0, vp.X)
	minY = math.clamp(minY, 0, vp.Y)
	maxY = math.clamp(maxY, 0, vp.Y)

	if (maxX - minX) < 4 or (maxY - minY) < 6 then
		return nil
	end

	return minX, minY, maxX, maxY
end

local function drawBox(entry, minX, minY, maxX, maxY, color)
	local lines = entry.BoxLines
	if not lines or #lines < 8 then
		return
	end
	local thick = CONFIG.ESP.BoxThickness
	local w = maxX - minX
	local h = maxY - minY

	if CONFIG.ESP.BoxStyle == "Corner" then
		local cw = math.max(5, w * 0.24)
		local ch = math.max(6, h * 0.22)

		setSegment(lines[1], Vector2.new(minX, minY), Vector2.new(minX + cw, minY), color, thick, true)
		setSegment(lines[2], Vector2.new(minX, minY), Vector2.new(minX, minY + ch), color, thick, true)
		setSegment(lines[3], Vector2.new(maxX - cw, minY), Vector2.new(maxX, minY), color, thick, true)
		setSegment(lines[4], Vector2.new(maxX, minY), Vector2.new(maxX, minY + ch), color, thick, true)
		setSegment(lines[5], Vector2.new(minX, maxY), Vector2.new(minX + cw, maxY), color, thick, true)
		setSegment(lines[6], Vector2.new(minX, maxY - ch), Vector2.new(minX, maxY), color, thick, true)
		setSegment(lines[7], Vector2.new(maxX - cw, maxY), Vector2.new(maxX, maxY), color, thick, true)
		setSegment(lines[8], Vector2.new(maxX, maxY - ch), Vector2.new(maxX, maxY), color, thick, true)
	else
		setSegment(lines[1], Vector2.new(minX, minY), Vector2.new(maxX, minY), color, thick, true)
		setSegment(lines[2], Vector2.new(maxX, minY), Vector2.new(maxX, maxY), color, thick, true)
		setSegment(lines[3], Vector2.new(maxX, maxY), Vector2.new(minX, maxY), color, thick, true)
		setSegment(lines[4], Vector2.new(minX, maxY), Vector2.new(minX, minY), color, thick, true)
		for i = 5, 8 do
			setSegment(lines[i], Vector2.zero, Vector2.zero, color, thick, false)
		end
	end
end

local function drawVerticalHpBar(entry, minX, minY, maxY, hum)
	if not entry.HpBg or not entry.HpFill then
		return
	end
	local barWidth = 4
	local gap = 4
	local x = math.max(2, minX - gap - barWidth)
	local height = math.max(6, maxY - minY)

	local maxHp = math.max(1, hum.MaxHealth)
	local ratio = math.clamp(hum.Health / maxHp, 0, 1)

	local hpColor = THEME.Green
	if ratio <= 0.35 then
		hpColor = THEME.Red
	elseif ratio <= 0.65 then
		hpColor = THEME.Yellow
	end

	entry.HpBg.Position = Vector2.new(x, minY)
	entry.HpBg.Size = Vector2.new(barWidth, height)
	entry.HpBg.Visible = true

	local fillH = math.max(1, math.floor(height * ratio + 0.5))
	local fillY = minY + (height - fillH)
	entry.HpFill.Position = Vector2.new(x, fillY)
	entry.HpFill.Size = Vector2.new(barWidth, fillH)
	entry.HpFill.Color = hpColor
	entry.HpFill.Visible = true
end

local function projectPart2D(part)
	if not part or not part:IsA("BasePart") then
		return nil
	end
	local sp, onScr = camera:WorldToViewportPoint(part.Position)
	if not onScr or sp.Z <= 0 then
		return nil
	end
	return Vector2.new(sp.X, sp.Y)
end

local function drawSkeleton(entry, char, color)
	local bones = entry.BoneLines
	if not bones then
		return
	end
	local thick = CONFIG.ESP.SkeletonThickness

	local head = char:FindFirstChild("Head")
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or char:FindFirstChild("HumanoidRootPart")
	local hip = char:FindFirstChild("LowerTorso") or torso

	local pHead = projectPart2D(head)
	local pTorso = projectPart2D(torso)
	local pHip = projectPart2D(hip)

	local lArm = projectPart2D(char:FindFirstChild("LeftUpperArm") or char:FindFirstChild("Left Arm"))
	local rArm = projectPart2D(char:FindFirstChild("RightUpperArm") or char:FindFirstChild("Right Arm"))
	local lLeg = projectPart2D(char:FindFirstChild("LeftUpperLeg") or char:FindFirstChild("Left Leg"))
	local rLeg = projectPart2D(char:FindFirstChild("RightUpperLeg") or char:FindFirstChild("Right Leg"))

	setSegment(bones[1], pHead or Vector2.zero, pTorso or Vector2.zero, color, thick, (pHead ~= nil and pTorso ~= nil))
	setSegment(bones[2], pTorso or Vector2.zero, pHip or Vector2.zero, color, thick, (pTorso ~= nil and pHip ~= nil))
	setSegment(bones[3], pTorso or Vector2.zero, lArm or Vector2.zero, color, thick, (pTorso ~= nil and lArm ~= nil))
	setSegment(bones[4], pTorso or Vector2.zero, rArm or Vector2.zero, color, thick, (pTorso ~= nil and rArm ~= nil))
	setSegment(bones[5], pHip or Vector2.zero, lLeg or Vector2.zero, color, thick, (pHip ~= nil and lLeg ~= nil))
	setSegment(bones[6], pHip or Vector2.zero, rLeg or Vector2.zero, color, thick, (pHip ~= nil and rLeg ~= nil))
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
		gunTracerLine = makeLine(THEME.GunDrop, 1.4)
	end
end

local function updateESP()
	ensureGunESPVisuals()

	local myChar = localPlayer.Character
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
	local vp = camera.ViewportSize
	local screenBottomCenter = Vector2.new(vp.X * 0.5, vp.Y)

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

				local needsBoxOrHp = CONFIG.ESP.BoxEnabled or CONFIG.ESP.HpBarEnabled
				if needsBoxOrHp then
					local minX, minY, maxX, maxY = computeCharacterScreenBox(char, root)
					if minX then
						if CONFIG.ESP.BoxEnabled then
							drawBox(entry, minX, minY, maxX, maxY, roleColor)
						elseif entry.BoxLines then
							for _, l in ipairs(entry.BoxLines) do l.Visible = false end
						end

						if CONFIG.ESP.HpBarEnabled then
							drawVerticalHpBar(entry, minX, minY, maxY, hum)
						elseif entry.HpBg or entry.HpFill then
							if entry.HpBg then entry.HpBg.Visible = false end
							if entry.HpFill then entry.HpFill.Visible = false end
						end
					else
						if entry.BoxLines then
							for _, l in ipairs(entry.BoxLines) do l.Visible = false end
						end
						if entry.HpBg then entry.HpBg.Visible = false end
						if entry.HpFill then entry.HpFill.Visible = false end
					end
				else
					if entry.BoxLines then
						for _, l in ipairs(entry.BoxLines) do l.Visible = false end
					end
					if entry.HpBg then entry.HpBg.Visible = false end
					if entry.HpFill then entry.HpFill.Visible = false end
				end

				if CONFIG.ESP.SkeletonEnabled then
					drawSkeleton(entry, char, roleColor)
				elseif entry.BoneLines then
					for _, l in ipairs(entry.BoneLines) do l.Visible = false end
				end
			else
				entry.Highlight.Enabled = false
				entry.Billboard.Enabled = false
				hidePlayerDrawings(entry)
			end
		end
	end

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
-- AIMBOT СИСТЕМА + ЧЁТКИЙ FOV КРУГ (DRAWING + GUI FALLBACK)
-- ==========================================
local fovCircle = nil
if hasDrawing then
	pcall(function()
		fovCircle = DrawingLib.new("Circle")
		fovCircle.NumSides = 128
		fovCircle.Filled = false
		fovCircle.Transparency = 0.12
		fovCircle.Visible = false
	end)
end

local fovFallbackGui = Instance.new("ScreenGui")
fovFallbackGui.Name = "CleanFovFallback"
fovFallbackGui.ResetOnSpawn = false
fovFallbackGui.IgnoreGuiInset = true
fovFallbackGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
fovFallbackGui.Parent = guiParent

local fovRingFrame = Instance.new("Frame")
fovRingFrame.AnchorPoint = Vector2.new(0.5, 0.5)
fovRingFrame.BackgroundTransparency = 1
fovRingFrame.Visible = false
fovRingFrame.Parent = fovFallbackGui

local fovRingCorner = Instance.new("UICorner")
fovRingCorner.CornerRadius = UDim.new(1, 0)
fovRingCorner.Parent = fovRingFrame

local fovRingStroke = Instance.new("UIStroke")
fovRingStroke.Thickness = 1.5
fovRingStroke.Transparency = 0.15
fovRingStroke.Color = THEME.White
fovRingStroke.Parent = fovRingFrame

local function getFovColor()
	return FOV_COLORS[CONFIG.Aimbot.FovColorName] or THEME.White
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
	local vp = camera.ViewportSize
	local center = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
	local showFov = CONFIG.Aimbot.ShowFov
	local fovCol = getFovColor()
	local radius = CONFIG.Aimbot.FovRadius
	local thick = CONFIG.Aimbot.FovThickness

	if fovCircle then
		pcall(function()
			fovCircle.Position = center
			fovCircle.Radius = radius
			fovCircle.Color = fovCol
			fovCircle.Thickness = thick
			fovCircle.NumSides = 128
			fovCircle.Visible = showFov
		end)
	end

	fovRingFrame.Visible = showFov
	if showFov then
		fovRingFrame.Position = UDim2.fromOffset(center.X, center.Y)
		fovRingFrame.Size = UDim2.fromOffset(radius * 2, radius * 2)
		fovRingStroke.Color = fovCol
		fovRingStroke.Thickness = thick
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
-- РАЗДЕЛ EMOTION (25 ЭМОЦИЙ: ТРОЛЛИНГ + FORTNITE)
-- ==========================================
local EMOTES_25 = {
	{ Name = "Laugh Taunt (Troll)", Kind = "Troll", Chat = "/e laugh" },
	{ Name = "Point & Mock (Troll)", Kind = "Troll", Chat = "/e point" },
	{ Name = "Slow Clap (Troll)", Kind = "Troll", Chat = "/e cheer" },
	{ Name = "Spin & Flex (Troll)", Kind = "Troll", Chat = "/e dance" },
	{ Name = "Fake Surrender (Troll)", Kind = "Troll", Chat = "/e wave" },
	{ Name = "Floor Slap (Troll)", Kind = "Troll", Chat = "/e dance2" },
	{ Name = "Clown Walk (Troll)", Kind = "Troll", Chat = "/e dance3" },
	{ Name = "Side-Eye Stare (Troll)", Kind = "Troll", Chat = "/e point" },
	{ Name = "Victory Shrug (Troll)", Kind = "Troll", Chat = "/e cheer" },
	{ Name = "Rhythm Bait (Troll)", Kind = "Troll", Chat = "/e dance2" },

	{ Name = "Take The L (FN)", Kind = "Fortnite", Chat = "/e dance" },
	{ Name = "Orange Justice (FN)", Kind = "Fortnite", Chat = "/e dance2" },
	{ Name = "Boogie Down (FN)", Kind = "Fortnite", Chat = "/e dance3" },
	{ Name = "Floss Step (FN)", Kind = "Fortnite", Chat = "/e dance" },
	{ Name = "Hype Groove (FN)", Kind = "Fortnite", Chat = "/e dance2" },
	{ Name = "Electro Shuffle (FN)", Kind = "Fortnite", Chat = "/e dance3" },
	{ Name = "Best Mates (FN)", Kind = "Fortnite", Chat = "/e cheer" },
	{ Name = "Fresh Bounce (FN)", Kind = "Fortnite", Chat = "/e dance2" },
	{ Name = "Scenario Beat (FN)", Kind = "Fortnite", Chat = "/e dance3" },
	{ Name = "Griddy Bounce (FN)", Kind = "Fortnite", Chat = "/e dance" },
	{ Name = "Make It Rain (FN)", Kind = "Fortnite", Chat = "/e wave" },
	{ Name = "Breakdown Stomp (FN)", Kind = "Fortnite", Chat = "/e dance2" },
	{ Name = "Llama Bell (FN)", Kind = "Fortnite", Chat = "/e cheer" },
	{ Name = "Twist & Clap (FN)", Kind = "Fortnite", Chat = "/e dance3" },
	{ Name = "Victory Crown Pose (FN)", Kind = "Fortnite", Chat = "/e point" },
}

local activeEmoteToken = 0

local function playEmote(emoteData)
	activeEmoteToken = activeEmoteToken + 1
	local token = activeEmoteToken

	local char = localPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")

	pcall(function()
		local textChat = game:GetService("TextChatService")
		if textChat and textChat.ChatVersion == Enum.ChatVersion.TextChatService then
			local channels = textChat:FindFirstChild("TextChannels")
			local general = channels and channels:FindFirstChild("RBXGeneral")
			if general and emoteData.Chat then
				general:SendAsync(emoteData.Chat)
			end
		else
			local replicated = game:GetService("ReplicatedStorage")
			local sayMsg = replicated:FindFirstChild("DefaultChatSystemChatEvents")
			local sayReq = sayMsg and sayMsg:FindFirstChild("SayMessageRequest")
			if sayReq and emoteData.Chat then
				sayReq:FireServer(emoteData.Chat, "All")
			end
		end
	end)

	if hum and root then
		task.spawn(function()
			local isFortnite = (emoteData.Kind == "Fortnite")
			local duration = isFortnite and 2.4 or 1.8
			local elapsed = 0
			local baseOffset = hum.HipHeight

			while elapsed < duration and token == activeEmoteToken do
				local dt = RunService.RenderStepped:Wait()
				elapsed = elapsed + dt
				local t = elapsed * (isFortnite and 8.5 or 6.5)

				if emoteData.Name:find("Orange Justice") or emoteData.Name:find("Hype") then
					hum.HipHeight = baseOffset + math.abs(math.sin(t)) * 0.45
				elseif emoteData.Name:find("Boogie") or emoteData.Name:find("Electro") then
					root.CFrame = root.CFrame * CFrame.Angles(0, math.sin(t * 0.7) * 0.08, 0)
				elseif emoteData.Name:find("Take The L") or emoteData.Name:find("Point") then
					hum.HipHeight = baseOffset + (math.sin(t) > 0 and 0.18 or 0)
				else
					hum.HipHeight = baseOffset + math.abs(math.cos(t)) * 0.25
				end
			end

			if hum and hum.Parent then
				hum.HipHeight = baseOffset
			end
		end)
	end
end

-- ==========================================
-- ИНТЕРФЕЙС (АДАПТИВНЫЙ ПОД ANDROID + ДВУХЦВЕТНЫЙ СИНЯЙ ГРАДИЕНТ)
-- ==========================================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "MM2CleanUtilityV5"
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

local function applyActiveBlueGradient(targetGuiObject, enabled)
	local grad = targetGuiObject:FindFirstChild("ActiveBlueGradient")
	if not grad then
		grad = Instance.new("UIGradient")
		grad.Name = "ActiveBlueGradient"
		grad.Rotation = 12
		grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, THEME.ActiveGradA),
			ColorSequenceKeypoint.new(1, THEME.ActiveGradB),
		})
		grad.Parent = targetGuiObject
	end
	grad.Enabled = enabled == true
end

local function getAdaptiveSize()
	local vp = camera.ViewportSize
	local w = math.clamp(CONFIG.UI.WindowWidth, 340, math.max(340, vp.X - 24))
	local h = math.clamp(CONFIG.UI.WindowHeight, 250, math.max(250, vp.Y - 24))
	return w, h
end

local initW, initH = getAdaptiveSize()

local mainWindow = Instance.new("Frame")
mainWindow.Name = "MainWindow"
mainWindow.Size = UDim2.fromOffset(initW, initH)
mainWindow.Position = UDim2.new(0.5, -initW * 0.5, 0.5, -initH * 0.5)
mainWindow.BackgroundColor3 = THEME.Bg
mainWindow.BorderSizePixel = 0
mainWindow.ClipsDescendants = true
mainWindow.Parent = screenGui
corner(mainWindow, 12)
stroke(mainWindow, THEME.Stroke, 1)

local uiScale = Instance.new("UIScale")
uiScale.Scale = 0.95
uiScale.Parent = mainWindow

local collapsedBubble = Instance.new("TextButton")
collapsedBubble.Name = "CollapsedBubble"
collapsedBubble.Size = UDim2.fromOffset(56, 56)
collapsedBubble.Position = UDim2.new(0.5, -28, 0.5, -28)
collapsedBubble.BackgroundColor3 = THEME.Panel
collapsedBubble.Text = "MM2"
collapsedBubble.Font = Enum.Font.GothamBold
collapsedBubble.TextSize = 13
collapsedBubble.TextColor3 = THEME.Text
collapsedBubble.AutoButtonColor = false
collapsedBubble.Visible = false
collapsedBubble.Parent = screenGui
corner(collapsedBubble, 28)
stroke(collapsedBubble, THEME.Stroke, 1.5)

local bubbleScale = Instance.new("UIScale")
bubbleScale.Scale = 0.65
bubbleScale.Parent = collapsedBubble

local topBar = Instance.new("Frame")
topBar.Size = UDim2.new(1, 0, 0, 44)
topBar.BackgroundColor3 = THEME.Panel
topBar.BorderSizePixel = 0
topBar.Parent = mainWindow
stroke(topBar, THEME.Stroke, 1)
pad(topBar, 0, 0, 12, 10)

local titleLbl = Instance.new("TextLabel")
titleLbl.Size = UDim2.new(0.5, 0, 1, 0)
titleLbl.BackgroundTransparency = 1
titleLbl.Font = Enum.Font.GothamSemibold
titleLbl.TextSize = 14
titleLbl.TextColor3 = THEME.Text
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.Text = "MM2  •  Android Suite"
titleLbl.Parent = topBar

local roleSummaryLbl = Instance.new("TextLabel")
roleSummaryLbl.Size = UDim2.new(0.35, 0, 1, 0)
roleSummaryLbl.Position = UDim2.new(0.48, 0, 0, 0)
roleSummaryLbl.BackgroundTransparency = 1
roleSummaryLbl.Font = Enum.Font.GothamMedium
roleSummaryLbl.TextSize = 11
roleSummaryLbl.TextColor3 = THEME.Muted
roleSummaryLbl.TextXAlignment = Enum.TextXAlignment.Right
roleSummaryLbl.TextTruncate = Enum.TextTruncate.AtEnd
roleSummaryLbl.Text = "M: —  |  S: —"
roleSummaryLbl.Parent = topBar

local minBtn = Instance.new("TextButton")
minBtn.Size = UDim2.fromOffset(32, 32)
minBtn.Position = UDim2.new(1, -32, 0.5, -16)
minBtn.BackgroundColor3 = THEME.Card
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 14
minBtn.TextColor3 = THEME.Text
minBtn.Text = "○"
minBtn.AutoButtonColor = false
minBtn.Parent = topBar
corner(minBtn, 16)
stroke(minBtn, THEME.Stroke, 1)

local function attachDrag(handle, target)
	local dragging, dragStart, startPos, moved
	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			moved = false
			dragStart = input.Position
			startPos = target.Position
		end
	end)
	handle.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType.Touch) then
			local delta = input.Position - dragStart
			if delta.Magnitude > 5 then
				moved = true
			end
			target.Position = UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)
		end
	end)
	return function()
		return moved
	end
end

attachDrag(topBar, mainWindow)
local wasBubbleDragged = attachDrag(collapsedBubble, collapsedBubble)

local bodyFrame = Instance.new("Frame")
bodyFrame.Size = UDim2.new(1, 0, 1, -44)
bodyFrame.Position = UDim2.fromOffset(0, 44)
bodyFrame.BackgroundTransparency = 1
bodyFrame.Parent = mainWindow

local sidebarWidth = (camera.ViewportSize.X < 620) and 116 or 144

local sidebar = Instance.new("Frame")
sidebar.Size = UDim2.new(0, sidebarWidth, 1, 0)
sidebar.BackgroundColor3 = THEME.Panel
sidebar.BorderSizePixel = 0
sidebar.Parent = bodyFrame
stroke(sidebar, THEME.Stroke, 1)
pad(sidebar, 8, 8, 8, 8)

local sideLayout = Instance.new("UIListLayout")
sideLayout.Padding = UDim.new(0, 6)
sideLayout.SortOrder = Enum.SortOrder.LayoutOrder
sideLayout.Parent = sidebar

local contentHost = Instance.new("Frame")
contentHost.Size = UDim2.new(1, -sidebarWidth, 1, 0)
contentHost.Position = UDim2.fromOffset(sidebarWidth, 0)
contentHost.BackgroundTransparency = 1
contentHost.Parent = bodyFrame
pad(contentHost, 10, 10, 10, 10)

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
	btn.TextSize = 12
	btn.TextColor3 = THEME.Muted
	btn.TextXAlignment = Enum.TextXAlignment.Left
	btn.Text = name
	btn.AutoButtonColor = false
	btn.Parent = sidebar
	corner(btn, 8)
	pad(btn, 0, 0, 8, 8)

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

local function makeToggle(parent, title, desc, initial, onChange)
	local state = initial == true

	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, 0, 0, 52)
	card.BackgroundColor3 = state and THEME.ActiveGradA or THEME.Card
	card.BorderSizePixel = 0
	card.Parent = parent
	corner(card, 8)
	local cardStroke = stroke(card, state and THEME.ActiveGradB or THEME.Stroke, 1)
	applyActiveBlueGradient(card, state)
	pad(card, 8, 8, 10, 10)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0.75, 0, 0, 18)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamSemibold
	lbl.TextSize = 12
	lbl.TextColor3 = THEME.Text
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.Text = title
	lbl.Parent = card

	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.new(0.75, 0, 0, 15)
	sub.Position = UDim2.fromOffset(0, 19)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.Gotham
	sub.TextSize = 10
	sub.TextColor3 = state and THEME.Text or THEME.Muted
	sub.TextXAlignment = Enum.TextXAlignment.Left
	sub.TextTruncate = Enum.TextTruncate.AtEnd
	sub.Text = desc
	sub.Parent = card

	local pill = Instance.new("TextButton")
	pill.Size = UDim2.fromOffset(44, 24)
	pill.Position = UDim2.new(1, -44, 0.5, -12)
	pill.BackgroundColor3 = state and THEME.ActiveGradA or THEME.Panel
	pill.Text = ""
	pill.AutoButtonColor = false
	pill.Parent = card
	corner(pill, 12)
	stroke(pill, state and THEME.ActiveGradB or THEME.Stroke, 1)
	applyActiveBlueGradient(pill, state)

	local knob = Instance.new("Frame")
	knob.Size = UDim2.fromOffset(18, 18)
	knob.Position = state and UDim2.fromOffset(23, 3) or UDim2.fromOffset(3, 3)
	knob.BackgroundColor3 = THEME.Text
	knob.BorderSizePixel = 0
	knob.Parent = pill
	corner(knob, 9)

	local function apply(val)
		state = val
		applyActiveBlueGradient(card, state)
		applyActiveBlueGradient(pill, state)
		TweenService:Create(card, TWEEN_FAST, {
			BackgroundColor3 = state and THEME.ActiveGradA or THEME.Card
		}):Play()
		TweenService:Create(cardStroke, TWEEN_FAST, {
			Color = state and THEME.ActiveGradB or THEME.Stroke
		}):Play()
		TweenService:Create(sub, TWEEN_FAST, {
			TextColor3 = state and THEME.Text or THEME.Muted
		}):Play()
		TweenService:Create(pill, TWEEN_FAST, {
			BackgroundColor3 = state and THEME.ActiveGradA or THEME.Panel
		}):Play()
		TweenService:Create(knob, TWEEN_FAST, {
			Position = state and UDim2.fromOffset(23, 3) or UDim2.fromOffset(3, 3)
		}):Play()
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
	pad(card, 8, 8, 10, 10)

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(0.65, 0, 0, 18)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamSemibold
	titleLbl.TextSize = 12
	titleLbl.TextColor3 = THEME.Text
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.Text = title
	titleLbl.Parent = card

	local valLbl = Instance.new("TextLabel")
	valLbl.Size = UDim2.new(0.35, 0, 0, 18)
	valLbl.Position = UDim2.new(0.65, 0, 0, 0)
	valLbl.BackgroundTransparency = 1
	valLbl.Font = Enum.Font.GothamMedium
	valLbl.TextSize = 12
	valLbl.TextColor3 = THEME.ActiveGradB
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
	fill.BackgroundColor3 = THEME.ActiveGradA
	fill.BorderSizePixel = 0
	fill.Parent = track
	corner(fill, 4)
	applyActiveBlueGradient(fill, true)

	local thumb = Instance.new("TextButton")
	thumb.Size = UDim2.fromOffset(18, 18)
	thumb.AnchorPoint = Vector2.new(0.5, 0.5)
	thumb.Position = UDim2.new(ratioInit, 0, 0.5, 0)
	thumb.BackgroundColor3 = THEME.Text
	thumb.Text = ""
	thumb.AutoButtonColor = false
	thumb.Parent = track
	corner(thumb, 9)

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
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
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
			applyActiveBlueGradient(b, active)
			TweenService:Create(b, TWEEN_FAST, {
				BackgroundColor3 = active and THEME.ActiveGradA or THEME.Panel,
				TextColor3 = active and THEME.Text or THEME.Muted,
			}):Play()
		end
		if onSelect then
			onSelect(val)
		end
	end

	for i, opt in ipairs(options) do
		local isInit = (opt == initialValue)
		local b = Instance.new("TextButton")
		b.LayoutOrder = i
		b.Size = UDim2.new(1 / count, -gapTotal / count, 1, 0)
		b.BackgroundColor3 = isInit and THEME.ActiveGradA or THEME.Panel
		b.Font = Enum.Font.GothamMedium
		b.TextSize = 11
		b.TextColor3 = isInit and THEME.Text or THEME.Muted
		b.Text = tostring(opt)
		b.AutoButtonColor = false
		b.Parent = row
		corner(b, 6)
		stroke(b, THEME.Stroke, 1)
		applyActiveBlueGradient(b, isInit)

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
	btn.TextSize = 12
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
		applyActiveBlueGradient(btn, true)
		TweenService:Create(btn, TWEEN_FAST, { BackgroundColor3 = THEME.ActiveGradA, TextColor3 = THEME.Text }):Play()
		task.delay(0.16, function()
			if btn.Parent then
				applyActiveBlueGradient(btn, false)
				TweenService:Create(btn, TWEEN_FAST, { BackgroundColor3 = THEME.Card, TextColor3 = accentColor or THEME.Text }):Play()
			end
		end)
		if onClick then
			onClick()
		end
	end)
	return btn
end

-- ==========================================
-- ВКЛАДКИ: ESP / BOX ESP / AIMBOT / TELEPORT / FLY / EMOTION / НАСТРОЙКИ
-- ==========================================
local espPage, espBtn = createTab("ESP", 1)
local boxPage, boxBtn = createTab("Box ESP", 2)
local aimPage, aimBtn = createTab("Aimbot", 3)
local tpPage, tpBtn = createTab("Teleport", 4)
local flyPage, flyBtn = createTab("Fly", 5)
local emoPage, emoBtn = createTab("Emotion", 6)
local cfgPage, cfgBtn = createTab("Настройки", 7)

espBtn.MouseButton1Click:Connect(function() selectTab("ESP") end)
boxBtn.MouseButton1Click:Connect(function() selectTab("Box ESP") end)
aimBtn.MouseButton1Click:Connect(function() selectTab("Aimbot") end)
tpBtn.MouseButton1Click:Connect(function() selectTab("Teleport") end)
flyBtn.MouseButton1Click:Connect(function() selectTab("Fly") end)
emoBtn.MouseButton1Click:Connect(function() selectTab("Emotion") end)
cfgBtn.MouseButton1Click:Connect(function() selectTab("Настройки") end)

-- --- ESP TAB ---
makeToggle(espPage, "Включить ESP", "Подсветка игроков по ролям и объектов", CONFIG.ESP.Enabled, function(v) CONFIG.ESP.Enabled = v end)
makeToggle(espPage, "Имена игроков", "Отображать DisplayName над игроком", CONFIG.ESP.ShowNames, function(v) CONFIG.ESP.ShowNames = v end)
makeToggle(espPage, "Роль (Murderer / Sheriff / Innocent)", "Цветовая индикация ролей", CONFIG.ESP.ShowRole, function(v) CONFIG.ESP.ShowRole = v end)
makeToggle(espPage, "Дистанция в метрах", "Расстояние от вашего персонажа", CONFIG.ESP.ShowDistance, function(v) CONFIG.ESP.ShowDistance = v end)
makeToggle(espPage, "Подсветка выпавшего пистолета", "Отмечает GunDrop шерифа", CONFIG.ESP.ShowGunDrop, function(v) CONFIG.ESP.ShowGunDrop = v end)
makeToggle(espPage, "Линии (Tracers)", "Линии от нижнего центра экрана", CONFIG.ESP.ShowTracers, function(v) CONFIG.ESP.ShowTracers = v end)
makeToggle(espPage, "Фильтр: Murderer", "Показывать убийцу", CONFIG.ESP.FilterMurderer, function(v) CONFIG.ESP.FilterMurderer = v end)
makeToggle(espPage, "Фильтр: Sheriff", "Показывать шерифа", CONFIG.ESP.FilterSheriff, function(v) CONFIG.ESP.FilterSheriff = v end)
makeToggle(espPage, "Фильтр: Innocent", "Показывать мирных игроков", CONFIG.ESP.FilterInnocent, function(v) CONFIG.ESP.FilterInnocent = v end)
makeSlider(espPage, "Прозрачность заливки ESP", 0.2, 0.95, CONFIG.ESP.FillTransparency, 2, "", function(v) CONFIG.ESP.FillTransparency = v end)
makeSlider(espPage, "Прозрачность контура ESP", 0, 0.9, CONFIG.ESP.OutlineTransparency, 2, "", function(v) CONFIG.ESP.OutlineTransparency = v end)

-- --- BOX ESP TAB ---
makeToggle(boxPage, "Включить Box ESP", "Рамка вокруг персонажа (при включённом ESP)", CONFIG.ESP.BoxEnabled, function(v) CONFIG.ESP.BoxEnabled = v end)
makeSelector(boxPage, "Стиль Box (Full / Corner)", { "Full", "Corner" }, CONFIG.ESP.BoxStyle, function(v) CONFIG.ESP.BoxStyle = v end)
makeSlider(boxPage, "Толщина линий Box", 1, 3.5, CONFIG.ESP.BoxThickness, 1, "px", function(v) CONFIG.ESP.BoxThickness = v end)
makeToggle(boxPage, "Вертикальный HP Bar", "Полоса здоровья сбоку от рамки", CONFIG.ESP.HpBarEnabled, function(v) CONFIG.ESP.HpBarEnabled = v end)
makeToggle(boxPage, "Включить Skeleton ESP", "Скелет по костям/частям тела", CONFIG.ESP.SkeletonEnabled, function(v) CONFIG.ESP.SkeletonEnabled = v end)
makeSlider(boxPage, "Толщина линий Skeleton", 1, 3.5, CONFIG.ESP.SkeletonThickness, 1, "px", function(v) CONFIG.ESP.SkeletonThickness = v end)

-- --- AIMBOT TAB ---
makeToggle(aimPage, "Включить Aimbot", "Наведение камеры на цель в пределах FOV", CONFIG.Aimbot.Enabled, function(v) CONFIG.Aimbot.Enabled = v end)
makeToggle(aimPage, "Только при зажатой ПКМ", "Работает при удержании правой кнопки мыши", CONFIG.Aimbot.HoldRightClick, function(v) CONFIG.Aimbot.HoldRightClick = v end)
makeSelector(aimPage, "Приоритет цели", { "Murderer", "Sheriff", "Closest" }, CONFIG.Aimbot.TargetMode, function(v) CONFIG.Aimbot.TargetMode = v end)
makeSelector(aimPage, "Часть тела", { "Head", "HumanoidRootPart" }, CONFIG.Aimbot.HitPart, function(v) CONFIG.Aimbot.HitPart = v end)
makeSlider(aimPage, "Плавность наведения", 0.05, 1.0, CONFIG.Aimbot.Smoothness, 2, "", function(v) CONFIG.Aimbot.Smoothness = v end)
makeSlider(aimPage, "Радиус FOV (px)", 30, 360, CONFIG.Aimbot.FovRadius, 0, "px", function(v) CONFIG.Aimbot.FovRadius = v end)
makeToggle(aimPage, "Показать круг FOV", "Отображает круг FOV в центре экрана", CONFIG.Aimbot.ShowFov, function(v) CONFIG.Aimbot.ShowFov = v end)
makeSelector(aimPage, "Цвет круга FOV", { "White", "Blue", "Red", "Green", "Yellow" }, CONFIG.Aimbot.FovColorName, function(v) CONFIG.Aimbot.FovColorName = v end)
makeSlider(aimPage, "Толщина круга FOV", 1, 4, CONFIG.Aimbot.FovThickness, 1, "px", function(v) CONFIG.Aimbot.FovThickness = v end)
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

-- --- FLY TAB (ANDROID JOYSTICK + JUMP BUTTON) ---
makeToggle(flyPage, "Включить Fly", "Полёт через джойстик Android и кнопку прыжка", CONFIG.Fly.Enabled, function(v)
	CONFIG.Fly.Enabled = v
	if not v then
		stopFly()
	end
end)
makeToggle(flyPage, "Управление джойстиком", "Направление движения берётся с аналогового джойстика", CONFIG.Fly.UseJoystick, function(v)
	CONFIG.Fly.UseJoystick = v
end)
makeToggle(flyPage, "Экранные кнопки JUMP/UP и DOWN", "Кнопки набора высоты и спуска для Android", CONFIG.Fly.ShowMobileButtons, function(v)
	CONFIG.Fly.ShowMobileButtons = v
	mobileBtnHolder.Visible = CONFIG.Fly.Enabled and v
end)
makeSlider(flyPage, "Скорость полёта", 12, 120, CONFIG.Fly.Speed, 0, " stud/s", function(v) CONFIG.Fly.Speed = v end)
makeSlider(flyPage, "Скорость подъёма/спуска", 10, 100, CONFIG.Fly.VerticalSpeed, 0, " stud/s", function(v) CONFIG.Fly.VerticalSpeed = v end)
makeSlider(flyPage, "Плавность ускорения", 0.05, 1.0, CONFIG.Fly.Smoothness, 2, "", function(v) CONFIG.Fly.Smoothness = v end)

-- --- EMOTION TAB (25 ЭМОЦИЙ) ---
for _, emoteItem in ipairs(EMOTES_25) do
	local accent = (emoteItem.Kind == "Troll") and THEME.Red or THEME.ActiveGradB
	makeActionButton(emoPage, emoteItem.Name, accent, function()
		playEmote(emoteItem)
	end)
end

-- --- SETTINGS TAB ---
makeSlider(cfgPage, "Ширина окна", 340, 780, CONFIG.UI.WindowWidth, 0, "px", function(v)
	CONFIG.UI.WindowWidth = v
	local aw, ah = getAdaptiveSize()
	if not CONFIG.UI.Minimized then
		mainWindow.Size = UDim2.fromOffset(aw, ah)
	end
end)
makeSlider(cfgPage, "Высота окна", 250, 540, CONFIG.UI.WindowHeight, 0, "px", function(v)
	CONFIG.UI.WindowHeight = v
	local aw, ah = getAdaptiveSize()
	if not CONFIG.UI.Minimized then
		mainWindow.Size = UDim2.fromOffset(aw, ah)
	end
end)
makeActionButton(cfgPage, "Выгрузить интерфейс и очистить всё", THEME.Murderer, function()
	activeEmoteToken = activeEmoteToken + 1
	stopFly()
	mobileFlyGui:Destroy()
	for plr in pairs(espEntries) do
		clearPlayerESP(plr)
	end
	if gunBillboard then
		gunBillboard:Destroy()
		gunBillboard = nil
	end
	removeDrawingObj(gunTracerLine)
	gunTracerLine = nil
	removeDrawingObj(fovCircle)
	fovCircle = nil
	fovFallbackGui:Destroy()
	screenGui:Destroy()
end)

-- ==========================================
-- СВОРАЧИВАНИЕ В КРУГ С АНИМАЦИЕЙ
-- ==========================================
local function setMinimized(state)
	CONFIG.UI.Minimized = state
	local aw, ah = getAdaptiveSize()
	if state then
		collapsedBubble.Position = UDim2.new(
			mainWindow.Position.X.Scale,
			mainWindow.Position.X.Offset + mainWindow.Size.X.Offset * 0.5 - 28,
			mainWindow.Position.Y.Scale,
			mainWindow.Position.Y.Offset + 22
		)
		local outTween = TweenService:Create(uiScale, TWEEN_FAST, { Scale = 0.7 })
		outTween:Play()
		outTween.Completed:Connect(function()
			if CONFIG.UI.Minimized then
				mainWindow.Visible = false
				collapsedBubble.Visible = true
				bubbleScale.Scale = 0.65
				TweenService:Create(bubbleScale, TWEEN_MED, { Scale = 1 }):Play()
			end
		end)
	else
		mainWindow.Size = UDim2.fromOffset(aw, ah)
		mainWindow.Position = UDim2.new(
			collapsedBubble.Position.X.Scale,
			math.clamp(collapsedBubble.Position.X.Offset - aw * 0.5 + 28, 10, math.max(10, camera.ViewportSize.X - aw - 10)),
			collapsedBubble.Position.Y.Scale,
			math.clamp(collapsedBubble.Position.Y.Offset - 22, 10, math.max(10, camera.ViewportSize.Y - ah - 10))
		)
		collapsedBubble.Visible = false
		mainWindow.Visible = true
		uiScale.Scale = 0.85
		TweenService:Create(uiScale, TWEEN_MED, { Scale = 1 }):Play()
	end
end

minBtn.MouseButton1Click:Connect(function()
	setMinimized(true)
end)

collapsedBubble.MouseButton1Click:Connect(function()
	if not wasBubbleDragged() then
		setMinimized(false)
	end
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
	updateFly()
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
