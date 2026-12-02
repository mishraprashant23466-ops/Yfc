-- SPACE FIGHT | Pure Luau | Mobile + PC | No external assets (no images/sounds needed)
-- Controls:
--   Mobile : drag finger anywhere to move the ship (auto-fire)
--   PC     : hold mouse and drag, OR use WASD / Arrow keys (auto-fire), P = pause

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

----------------------------------------------------------------
-- CLEANUP OLD RUN
----------------------------------------------------------------
local env = (getgenv and getgenv()) or _G
if env.__SpaceFightCleanup then
	pcall(env.__SpaceFightCleanup)
end

local conns = {}
local function connect(sig, fn)
	local c = sig:Connect(fn)
	table.insert(conns, c)
	return c
end

----------------------------------------------------------------
-- HELPERS
----------------------------------------------------------------
local CYAN = Color3.fromRGB(0, 255, 200)
local C = Vector2.new(0.5, 0.5)

local function new(class, props, par)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	if par then
		o.Parent = par
	end
	return o
end

local function round(o, r)
	new("UICorner", { CornerRadius = r or UDim.new(1, 0) }, o)
end

local function removeAt(list, i)
	local o = list[i]
	if o and o.f then
		o.f:Destroy()
	end
	table.remove(list, i)
end

local function aabb(ax, ay, ahw, ahh, bx, by, bhw, bhh)
	return math.abs(ax - bx) < ahw + bhw and math.abs(ay - by) < ahh + bhh
end

----------------------------------------------------------------
-- GUI ROOT
----------------------------------------------------------------
for _, old in ipairs({ "SpaceFightGui", "RuboBirdGui" }) do
	local o = playerGui:FindFirstChild(old)
	if o then
		o:Destroy()
	end
end

local gui = new("ScreenGui", {
	Name = "SpaceFightGui",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	IgnoreGuiInset = true,
	DisplayOrder = 999,
})
local okParent = pcall(function()
	gui.Parent = playerGui
end)
if not okParent or not gui.Parent then
	pcall(function()
		gui.Parent = gethui()
	end)
end

pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
end)

local bg = new("Frame", {
	Name = "Background",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(6, 8, 22),
	BorderSizePixel = 0,
	Active = true,
}, gui)

----------------------------------------------------------------
-- SCREEN SIZE / SCALE
----------------------------------------------------------------
local W, H, S = 800, 450, 1
local PHW, PHH = 10, 14 -- player hitbox half size

local function updateSize()
	local a = gui.AbsoluteSize
	if a.X <= 0 or a.Y <= 0 then
		local cam = workspace.CurrentCamera
		a = cam and cam.ViewportSize or Vector2.new(800, 450)
	end
	W, H = a.X, a.Y
	S = math.clamp(math.min(W, H) / 450, 0.8, 1.8)
	PHW, PHH = 10 * S, 14 * S
end
updateSize()
connect(gui:GetPropertyChangedSignal("AbsoluteSize"), updateSize)

----------------------------------------------------------------
-- STARS
----------------------------------------------------------------
local stars = {}
for _ = 1, 70 do
	local layer = math.random(1, 3)
	local f = new("Frame", {
		Size = UDim2.fromOffset(layer, layer),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 1 - layer * 0.25,
		BorderSizePixel = 0,
		ZIndex = 1,
	}, bg)
	table.insert(stars, { f = f, x = math.random() * W, y = math.random() * H, sp = layer * 35 })
end

----------------------------------------------------------------
-- HUD
----------------------------------------------------------------
local scoreLabel = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 44),
	Size = UDim2.fromOffset(240, 30),
	BackgroundTransparency = 1,
	Text = "SCORE 0",
	TextColor3 = CYAN,
	TextStrokeTransparency = 0.6,
	Font = Enum.Font.GothamBlack,
	TextSize = 24,
	ZIndex = 30,
}, bg)

local levelLabel = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 74),
	Size = UDim2.fromOffset(240, 20),
	BackgroundTransparency = 1,
	Text = "LEVEL 1",
	TextColor3 = Color3.fromRGB(180, 255, 230),
	Font = Enum.Font.GothamBold,
	TextSize = 15,
	ZIndex = 30,
}, bg)

local MAXHP = 5
local hpHolder = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 98),
	Size = UDim2.fromOffset(150, 12),
	BackgroundTransparency = 1,
	ZIndex = 30,
}, bg)
local hpSegs = {}
for i = 1, MAXHP do
	local seg = new("Frame", {
		Size = UDim2.new(0.18, 0, 1, 0),
		Position = UDim2.new((i - 1) * 0.205, 0, 0, 0),
		BackgroundColor3 = Color3.fromRGB(80, 255, 120),
		BorderSizePixel = 0,
	}, hpHolder)
	round(seg, UDim.new(0, 3))
	hpSegs[i] = seg
end

local bossBarBG = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 118),
	Size = UDim2.fromOffset(220, 10),
	BackgroundColor3 = Color3.fromRGB(40, 20, 30),
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 30,
}, bg)
round(bossBarBG, UDim.new(0, 4))
local bossFill = new("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(255, 70, 110),
	BorderSizePixel = 0,
}, bossBarBG)
round(bossFill, UDim.new(0, 4))

local pauseBtn = new("TextButton", {
	Position = UDim2.fromOffset(12, 50),
	Size = UDim2.fromOffset(44, 44),
	BackgroundColor3 = Color3.fromRGB(20, 30, 50),
	Text = "II",
	TextColor3 = CYAN,
	Font = Enum.Font.GothamBlack,
	TextSize = 20,
	ZIndex = 31,
}, bg)
round(pauseBtn, UDim.new(1, 0))
new("UIStroke", { Color = CYAN, Thickness = 1.5 }, pauseBtn)

local toastLabel = new("TextLabel", {
	AnchorPoint = C,
	Position = UDim2.fromScale(0.5, 0.32),
	Size = UDim2.fromOffset(320, 40),
	BackgroundTransparency = 1,
	Text = "",
	TextColor3 = CYAN,
	TextTransparency = 1,
	TextStrokeTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 30,
	ZIndex = 35,
}, bg)

local flash = new("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(255, 40, 60),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ZIndex = 40,
}, bg)

-- Panel (menu / pause / game over)
local panel = new("Frame", {
	AnchorPoint = C,
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(0.85, 0.55),
	BackgroundColor3 = Color3.fromRGB(10, 16, 34),
	BackgroundTransparency = 0.05,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 50,
}, bg)
round(panel, UDim.new(0, 16))
new("UIStroke", { Color = CYAN, Thickness = 2 }, panel)
new("UISizeConstraint", { MaxSize = Vector2.new(380, 300), MinSize = Vector2.new(240, 200) }, panel)

local panelTitle = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.05),
	Size = UDim2.fromScale(0.9, 0.2),
	BackgroundTransparency = 1,
	Text = "",
	TextColor3 = CYAN,
	Font = Enum.Font.GothamBlack,
	TextScaled = true,
}, panel)
new("UITextSizeConstraint", { MaxTextSize = 40 }, panelTitle)

local panelInfo = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.3),
	Size = UDim2.fromScale(0.9, 0.38),
	BackgroundTransparency = 1,
	Text = "",
	TextColor3 = Color3.fromRGB(200, 255, 240),
	Font = Enum.Font.Gotham,
	TextWrapped = true,
	TextScaled = true,
}, panel)
new("UITextSizeConstraint", { MaxTextSize = 22 }, panelInfo)

local panelBtn = new("TextButton", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.72),
	Size = UDim2.fromScale(0.6, 0.2),
	BackgroundColor3 = Color3.fromRGB(0, 200, 160),
	Text = "PLAY",
	TextColor3 = Color3.fromRGB(10, 15, 30),
	Font = Enum.Font.GothamBlack,
	TextScaled = true,
}, panel)
round(panelBtn, UDim.new(0, 10))
new("UITextSizeConstraint", { MaxTextSize = 28 }, panelBtn)

local function showPanel(title, info, btn)
	panelTitle.Text = title
	panelInfo.Text = info
	panelBtn.Text = btn
	panel.Visible = true
end

local function hidePanel()
	panel.Visible = false
end

----------------------------------------------------------------
-- STATE
----------------------------------------------------------------
local state = "menu" -- menu | play | paused | over
local best = 0
local score, hp, level = 0, MAXHP, 1
local px, py = W / 2, H * 0.8
local fireT = 0
local rapidT, tripleT, shieldT, invuln = 0, 0, 0, 0
local spawnT = 0
local bossAlive = false
local nextBoss = 1500
local enemies, bullets, ebullets, powerups = {}, {}, {}, {}

local ship, shipBody, shipFlame, shipShield

----------------------------------------------------------------
-- SHIP
----------------------------------------------------------------
local function buildShip()
	if ship then
		ship:Destroy()
	end
	local w, h = 44 * S, 54 * S
	ship = new("Frame", {
		Name = "Ship",
		AnchorPoint = C,
		Size = UDim2.fromOffset(w, h),
		BackgroundTransparency = 1,
		ZIndex = 10,
	}, bg)

	shipFlame = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.new(0.16, 0, 0.28, 0),
		Position = UDim2.new(0.5, 0, 0.82, 0),
		BackgroundColor3 = Color3.fromRGB(255, 150, 40),
		BorderSizePixel = 0,
		ZIndex = 1,
	}, ship)
	round(shipFlame)

	for _, d in ipairs({ { 0.17, -14 }, { 0.83, 14 } }) do
		local wing = new("Frame", {
			AnchorPoint = C,
			Size = UDim2.new(0.42, 0, 0.42, 0),
			Position = UDim2.new(d[1], 0, 0.72, 0),
			Rotation = d[2],
			BackgroundColor3 = Color3.fromRGB(0, 120, 255),
			BorderSizePixel = 0,
			ZIndex = 2,
		}, ship)
		round(wing, UDim.new(0, 4))
	end

	shipBody = new("Frame", {
		AnchorPoint = C,
		Size = UDim2.new(0.34, 0, 0.95, 0),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		BackgroundColor3 = Color3.fromRGB(0, 230, 190),
		BorderSizePixel = 0,
		ZIndex = 3,
	}, ship)
	round(shipBody)

	local cockpit = new("Frame", {
		AnchorPoint = C,
		Size = UDim2.new(0.16, 0, 0.22, 0),
		Position = UDim2.new(0.5, 0, 0.38, 0),
		BackgroundColor3 = Color3.fromRGB(220, 255, 255),
		BorderSizePixel = 0,
		ZIndex = 4,
	}, ship)
	round(cockpit)

	shipShield = new("Frame", {
		AnchorPoint = C,
		Size = UDim2.fromOffset(w * 1.7, w * 1.7),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		BackgroundColor3 = CYAN,
		BackgroundTransparency = 0.85,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 6,
	}, ship)
	round(shipShield)
	new("UIStroke", { Color = CYAN, Thickness = 2 }, shipShield)

	ship.Position = UDim2.fromOffset(px, py)
end

----------------------------------------------------------------
-- EFFECTS
----------------------------------------------------------------
local toastTween
local function toast(text, color)
	toastLabel.Text = text
	toastLabel.TextColor3 = color or CYAN
	toastLabel.TextTransparency = 0
	toastLabel.TextStrokeTransparency = 0.5
	if toastTween then
		toastTween:Cancel()
	end
	toastTween = TweenService:Create(
		toastLabel,
		TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ TextTransparency = 1, TextStrokeTransparency = 1 }
	)
	toastTween:Play()
end

local function flashRed()
	flash.BackgroundTransparency = 0.6
	TweenService:Create(flash, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
end

local function explode(x, y, size, color)
	local e = new("Frame", {
		AnchorPoint = C,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(size * 0.3, size * 0.3),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		ZIndex = 12,
	}, bg)
	round(e)
	TweenService:Create(
		e,
		TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1 }
	):Play()
	Debris:AddItem(e, 0.5)

	for i = 1, 6 do
		local a = math.rad(i * 60 + math.random(-15, 15))
		local d = size * (0.6 + math.random() * 0.5)
		local p = new("Frame", {
			AnchorPoint = C,
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(5 * S, 5 * S),
			BackgroundColor3 = Color3.fromRGB(255, 230, 150),
			BorderSizePixel = 0,
			ZIndex = 12,
		}, bg)
		TweenService:Create(
			p,
			TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Position = UDim2.fromOffset(x + math.cos(a) * d, y + math.sin(a) * d), BackgroundTransparency = 1 }
		):Play()
		Debris:AddItem(p, 0.6)
	end
end

local function refreshHud()
	scoreLabel.Text = "SCORE " .. score
	levelLabel.Text = "LEVEL " .. level
	for i, seg in ipairs(hpSegs) do
		seg.BackgroundColor3 = (i <= hp) and Color3.fromRGB(80, 255, 120) or Color3.fromRGB(50, 60, 80)
	end
end

----------------------------------------------------------------
-- SPAWNERS
----------------------------------------------------------------
local function playerBullet(x, y, vx)
	local w, h = 5 * S, 16 * S
	local vy = -700 * S
	local f = new("Frame", {
		AnchorPoint = C,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		Rotation = math.deg(math.atan2(vx, -vy)),
		BackgroundColor3 = Color3.fromRGB(255, 240, 90),
		BorderSizePixel = 0,
		ZIndex = 9,
	}, bg)
	round(f)
	table.insert(bullets, { f = f, x = x, y = y, vx = vx, vy = vy, hw = w / 2, hh = h / 2 })
end

local function enemyBullet(x, y, vx, vy)
	local d = 11 * S
	local f = new("Frame", {
		AnchorPoint = C,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(d, d),
		BackgroundColor3 = Color3.fromRGB(255, 70, 160),
		BorderSizePixel = 0,
		ZIndex = 9,
	}, bg)
	round(f)
	new("UIStroke", { Color = Color3.fromRGB(255, 200, 230), Thickness = 1 }, f)
	table.insert(ebullets, { f = f, x = x, y = y, vx = vx, vy = vy, hw = d * 0.4, hh = d * 0.4 })
end

local PU = {
	H = { Color3.fromRGB(80, 255, 120), "+" },
	S = { Color3.fromRGB(80, 200, 255), "S" },
	R = { Color3.fromRGB(255, 220, 60), "R" },
	T = { Color3.fromRGB(255, 120, 255), "3" },
}
local PU_KEYS = { "H", "S", "R", "T" }

local function spawnPower(x, y)
	local kind = PU_KEYS[math.random(#PU_KEYS)]
	local d = 28 * S
	local f = new("Frame", {
		AnchorPoint = C,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(d, d),
		BackgroundColor3 = PU[kind][1],
		BorderSizePixel = 0,
		ZIndex = 8,
	}, bg)
	round(f)
	new("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 2 }, f)
	new("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = PU[kind][2],
		TextColor3 = Color3.fromRGB(10, 15, 30),
		Font = Enum.Font.GothamBlack,
		TextScaled = true,
	}, f)
	table.insert(powerups, { f = f, x = x, y = y, kind = kind, vy = 90 * S, hw = d / 2, hh = d / 2 })
end

local ENEMY = {
	scout = { size = 34, hp = 1, speed = 120, score = 10, col = Color3.fromRGB(255, 70, 90) },
	zig = { size = 36, hp = 2, speed = 95, score = 20, col = Color3.fromRGB(255, 160, 40) },
	tank = { size = 54, hp = 6, speed = 65, score = 50, col = Color3.fromRGB(170, 80, 255) },
}

local function spawnEnemy(kind)
	local def = ENEMY[kind]
	local size = def.size * S
	local col = def.col

	local f = new("Frame", {
		AnchorPoint = C,
		Size = UDim2.fromOffset(size, size * 0.8),
		BackgroundTransparency = 1,
		ZIndex = 8,
	}, bg)
	local body = new("Frame", {
		Size = UDim2.fromScale(1, 0.6),
		Position = UDim2.fromScale(0, 0.2),
		BackgroundColor3 = col,
		BorderSizePixel = 0,
	}, f)
	round(body, UDim.new(0.4, 0))
	local dome = new("Frame", {
		AnchorPoint = C,
		Size = UDim2.fromScale(0.4, 0.5),
		Position = UDim2.fromScale(0.5, 0.2),
		BackgroundColor3 = col:Lerp(Color3.new(1, 1, 1), 0.5),
		BorderSizePixel = 0,
		ZIndex = 2,
	}, f)
	round(dome)
	for _, xx in ipairs({ 0.25, 0.75 }) do
		new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Size = UDim2.fromScale(0.1, 0.3),
			Position = UDim2.fromScale(xx, 0.75),
			BackgroundColor3 = Color3.fromRGB(40, 40, 60),
			BorderSizePixel = 0,
		}, f)
	end

	local hpv = def.hp + math.floor(level / 4)
	local x = math.random() * math.max(1, W - 2 * size) + size
	table.insert(enemies, {
		f = f,
		kind = kind,
		x = x,
		y = -size,
		baseX = x,
		amp = 70 * S,
		hw = size * 0.45,
		hh = size * 0.35,
		hp = hpv,
		maxhp = hpv,
		t = math.random() * 6,
		speed = def.speed * S * (1 + level * 0.06),
		shoot = 1 + math.random(),
		score = def.score,
		col = col,
	})
end

local function spawnBoss()
	bossAlive = true
	local w = 140 * S
	local f = new("Frame", {
		AnchorPoint = C,
		Size = UDim2.fromOffset(w, w * 0.6),
		BackgroundTransparency = 1,
		ZIndex = 8,
	}, bg)
	local body = new("Frame", {
		Size = UDim2.fromScale(1, 0.7),
		Position = UDim2.fromScale(0, 0.15),
		BackgroundColor3 = Color3.fromRGB(200, 40, 90),
		BorderSizePixel = 0,
	}, f)
	round(body, UDim.new(0.35, 0))
	local core = new("Frame", {
		AnchorPoint = C,
		Size = UDim2.fromScale(0.25, 0.4),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = Color3.fromRGB(255, 220, 80),
		BorderSizePixel = 0,
		ZIndex = 2,
	}, f)
	round(core)
	for _, xx in ipairs({ 0.12, 0.88 }) do
		new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Size = UDim2.fromScale(0.08, 0.35),
			Position = UDim2.fromScale(xx, 0.8),
			BackgroundColor3 = Color3.fromRGB(60, 60, 90),
			BorderSizePixel = 0,
		}, f)
	end

	local hpv = 60 + level * 15
	table.insert(enemies, {
		f = f,
		kind = "boss",
		x = W / 2,
		y = -w,
		hw = w * 0.5,
		hh = w * 0.25,
		hp = hpv,
		maxhp = hpv,
		t = 0,
		shoot = 1.5,
		volley = 0,
		score = 1000,
		col = Color3.fromRGB(255, 80, 120),
	})
	bossBarBG.Visible = true
	bossFill.Size = UDim2.fromScale(1, 1)
	toast("WARNING - BOSS!", Color3.fromRGB(255, 80, 120))
end

----------------------------------------------------------------
-- GAME FLOW
----------------------------------------------------------------
local gameOver

local function hurtPlayer()
	if invuln > 0 or state ~= "play" then
		return
	end
	if shieldT > 0 then
		shieldT = 0
		invuln = 0.6
		return
	end
	hp -= 1
	invuln = 1.3
	flashRed()
	refreshHud()
	if hp <= 0 then
		gameOver()
	end
end

gameOver = function()
	state = "over"
	explode(px, py, 90 * S, Color3.fromRGB(255, 160, 60))
	if ship then
		ship.Visible = false
	end
	bossBarBG.Visible = false
	if score > best then
		best = score
	end
	showPanel("GAME OVER", "SCORE: " .. score .. "\nBEST: " .. best, "PLAY AGAIN")
end

local function collect(kind)
	if kind == "H" then
		hp = math.min(MAXHP, hp + 1)
		toast("+1 HEALTH", Color3.fromRGB(80, 255, 120))
		refreshHud()
	elseif kind == "S" then
		shieldT = 8
		toast("SHIELD!", Color3.fromRGB(80, 200, 255))
	elseif kind == "R" then
		rapidT = 8
		toast("RAPID FIRE!", Color3.fromRGB(255, 220, 60))
	else
		tripleT = 10
		toast("TRIPLE SHOT!", Color3.fromRGB(255, 120, 255))
	end
end

local function clearAll()
	for _, l in ipairs({ enemies, bullets, ebullets, powerups }) do
		for i = #l, 1, -1 do
			if l[i].f then
				l[i].f:Destroy()
			end
			l[i] = nil
		end
	end
end

local function startGame()
	updateSize()
	clearAll()
	score, hp, level = 0, MAXHP, 1
	px, py = W / 2, H * 0.8
	fireT, rapidT, tripleT, shieldT, spawnT = 0, 0, 0, 0, 0.5
	invuln = 1
	bossAlive = false
	nextBoss = 1500
	bossBarBG.Visible = false
	buildShip()
	refreshHud()
	hidePanel()
	state = "play"
	toast("LEVEL 1")
end

local function setPaused(p)
	if p and state == "play" then
		state = "paused"
		showPanel("PAUSED", "Drag to move\nAuto-fire is ON", "RESUME")
	elseif (not p) and state == "paused" then
		state = "play"
		hidePanel()
	end
end

----------------------------------------------------------------
-- INPUT
----------------------------------------------------------------
local dragging, dragInput = false, nil
local dragStart, shipStart = Vector2.zero, Vector2.zero

connect(bg.InputBegan, function(input)
	if state ~= "play" or dragging then
		return
	end
	local t = input.UserInputType
	if t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1 then
		dragging = true
		dragInput = input
		dragStart = Vector2.new(input.Position.X, input.Position.Y)
		shipStart = Vector2.new(px, py)
	end
end)

connect(bg.InputChanged, function(input)
	if not dragging or state ~= "play" then
		return
	end
	local t = input.UserInputType
	if (t == Enum.UserInputType.Touch and input == dragInput) or t == Enum.UserInputType.MouseMovement then
		px = shipStart.X + (input.Position.X - dragStart.X) * 1.2
		py = shipStart.Y + (input.Position.Y - dragStart.Y) * 1.2
	end
end)

connect(UIS.InputEnded, function(input)
	if not dragging then
		return
	end
	if input == dragInput
		or (input.UserInputType == Enum.UserInputType.MouseButton1
			and dragInput
			and dragInput.UserInputType == Enum.UserInputType.MouseButton1) then
		dragging = false
	end
end)

connect(UIS.InputBegan, function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.P then
		setPaused(state == "play")
	end
end)

connect(pauseBtn.Activated, function()
	dragging = false
	setPaused(state == "play")
end)

connect(panelBtn.Activated, function()
	dragging = false
	if state == "paused" then
		setPaused(false)
	else
		startGame()
	end
end)

----------------------------------------------------------------
-- MAIN LOOP
----------------------------------------------------------------
connect(RunService.RenderStepped, function(dt)
	dt = math.min(dt, 1 / 20)

	-- stars (always animate)
	local mult = (state == "play") and 1 or 0.35
	for _, s in ipairs(stars) do
		s.y += s.sp * dt * mult
		if s.y > H then
			s.y = -3
			s.x = math.random() * W
		end
		s.f.Position = UDim2.fromOffset(s.x, s.y)
	end

	if state ~= "play" then
		return
	end

	-- keyboard movement
	local dx, dy = 0, 0
	if UIS:IsKeyDown(Enum.KeyCode.A) or UIS:IsKeyDown(Enum.KeyCode.Left) then dx -= 1 end
	if UIS:IsKeyDown(Enum.KeyCode.D) or UIS:IsKeyDown(Enum.KeyCode.Right) then dx += 1 end
	if UIS:IsKeyDown(Enum.KeyCode.W) or UIS:IsKeyDown(Enum.KeyCode.Up) then dy -= 1 end
	if UIS:IsKeyDown(Enum.KeyCode.S) or UIS:IsKeyDown(Enum.KeyCode.Down) then dy += 1 end
	if dx ~= 0 or dy ~= 0 then
		px += dx * 340 * S * dt
		py += dy * 340 * S * dt
		if dragging then
			shipStart = Vector2.new(px, py)
			dragStart = Vector2.new(dragInput.Position.X, dragInput.Position.Y)
		end
	end

	px = math.clamp(px, 24 * S, W - 24 * S)
	py = math.clamp(py, 120, H - 30 * S)

	-- ship visuals
	ship.Position = UDim2.fromOffset(px, py)
	invuln = math.max(0, invuln - dt)
	rapidT = math.max(0, rapidT - dt)
	tripleT = math.max(0, tripleT - dt)
	shieldT = math.max(0, shieldT - dt)
	ship.Visible = (invuln <= 0) or (math.floor(invuln * 12) % 2 == 0)
	shipShield.Visible = shieldT > 0
	shipFlame.Size = UDim2.new(0.16, 0, 0.2 + math.random() * 0.15, 0)

	-- auto fire
	fireT -= dt
	if fireT <= 0 then
		fireT = (rapidT > 0) and 0.11 or 0.22
		playerBullet(px, py - 26 * S, 0)
		if tripleT > 0 then
			playerBullet(px - 12 * S, py - 18 * S, -110 * S)
			playerBullet(px + 12 * S, py - 18 * S, 110 * S)
		end
	end

	-- level
	local newLevel = 1 + math.floor(score / 400)
	if newLevel > level then
		level = newLevel
		toast("LEVEL " .. level)
		refreshHud()
	end

	-- spawn
	spawnT -= dt
	if spawnT <= 0 then
		spawnT = math.max(0.3, 1.0 - level * 0.06) * (bossAlive and 2.5 or 1)
		local r = math.random()
		local kind = "scout"
		if level >= 2 and r > 0.6 then kind = "zig" end
		if level >= 3 and r > 0.85 then kind = "tank" end
		spawnEnemy(kind)
	end
	if not bossAlive and score >= nextBoss then
		spawnBoss()
	end

	-- player bullets
	for i = #bullets, 1, -1 do
		local b = bullets[i]
		b.x += b.vx * dt
		b.y += b.vy * dt
		if b.y < -30 or b.x < -30 or b.x > W + 30 then
			removeAt(bullets, i)
		else
			b.f.Position = UDim2.fromOffset(b.x, b.y)
		end
	end

	-- enemies
	for i = #enemies, 1, -1 do
		local e = enemies[i]
		e.t += dt

		if e.kind == "boss" then
			local ty = H * 0.2 + 40
			if e.y < ty then
				e.y += 70 * S * dt
			end
			e.x = W / 2 + math.sin(e.t * 0.9) * (W * 0.3)
			e.shoot -= dt
			if e.shoot <= 0 then
				e.shoot = 1.2
				e.volley += 1
				local base = 0
				if e.volley % 2 == 0 then
					base = math.atan2(px - e.x, py - e.y)
				end
				for k = -2, 2 do
					local a = base + k * 0.28
					enemyBullet(e.x, e.y + e.hh, math.sin(a) * 230 * S, math.cos(a) * 230 * S)
				end
			end
		else
			e.y += e.speed * dt
			if e.kind == "zig" then
				e.x = e.baseX + math.sin(e.t * 2.5) * e.amp
			end
			e.x = math.clamp(e.x, e.hw, W - e.hw)
			if e.kind ~= "scout" then
				e.shoot -= dt
				if e.shoot <= 0 then
					e.shoot = (e.kind == "tank") and 1.4 or 2.5
					local a = 0
					if e.kind == "tank" then
						a = math.atan2(px - e.x, py - e.y)
					end
					local spd = (200 + level * 6) * S
					enemyBullet(e.x, e.y + e.hh, math.sin(a) * spd, math.cos(a) * spd)
				end
			end
		end
		e.f.Position = UDim2.fromOffset(e.x, e.y)

		-- hit by player bullets
		local dead = false
		for j = #bullets, 1, -1 do
			local b = bullets[j]
			if aabb(b.x, b.y, b.hw, b.hh, e.x, e.y, e.hw, e.hh) then
				removeAt(bullets, j)
				e.hp -= 1
				if e.hp <= 0 then
					dead = true
					break
				end
			end
		end
		if e.kind == "boss" then
			bossFill.Size = UDim2.fromScale(math.max(0, e.hp) / e.maxhp, 1)
		end

		if dead then
			score += e.score
			explode(e.x, e.y, e.hw * 2.6, e.col)
			if e.kind == "boss" then
				bossAlive = false
				nextBoss = score + 2500
				bossBarBG.Visible = false
				toast("BOSS DEFEATED!", Color3.fromRGB(255, 220, 60))
				spawnPower(e.x - 30 * S, e.y)
				spawnPower(e.x + 30 * S, e.y)
			elseif math.random() < 0.12 then
				spawnPower(e.x, e.y)
			end
			removeAt(enemies, i)
			refreshHud()
		elseif aabb(px, py, PHW, PHH, e.x, e.y, e.hw, e.hh) then
			if e.kind ~= "boss" then
				explode(e.x, e.y, e.hw * 2.4, e.col)
				removeAt(enemies, i)
			end
			hurtPlayer()
		elseif e.y > H + e.hh + 20 then
			removeAt(enemies, i)
		end
	end

	if state ~= "play" then
		return
	end

	-- enemy bullets
	for i = #ebullets, 1, -1 do
		local b = ebullets[i]
		b.x += b.vx * dt
		b.y += b.vy * dt
		if b.y > H + 30 or b.y < -30 or b.x < -30 or b.x > W + 30 then
			removeAt(ebullets, i)
		elseif aabb(px, py, PHW, PHH, b.x, b.y, b.hw, b.hh) then
			removeAt(ebullets, i)
			hurtPlayer()
		else
			b.f.Position = UDim2.fromOffset(b.x, b.y)
		end
	end

	if state ~= "play" then
		return
	end

	-- power-ups
	for i = #powerups, 1, -1 do
		local p = powerups[i]
		p.y += p.vy * dt
		if p.y > H + 30 then
			removeAt(powerups, i)
		elseif aabb(px, py, PHW + 8 * S, PHH + 8 * S, p.x, p.y, p.hw, p.hh) then
			collect(p.kind)
			removeAt(powerups, i)
		else
			p.f.Position = UDim2.fromOffset(p.x, p.y)
		end
	end
end)

----------------------------------------------------------------
-- CLEANUP HOOK + START SCREEN
----------------------------------------------------------------
env.__SpaceFightCleanup = function()
	for _, c in ipairs(conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	pcall(function()
		gui:Destroy()
	end)
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, true)
	end)
end

buildShip()
ship.Visible = false
refreshHud()
showPanel(
	"SPACE FIGHT",
	"Drag to move - auto-fire is ON\nPC: WASD / Arrow keys also work\nGrab power-ups and beat the boss!",
	"PLAY"
)
print("SPACE FIGHT loaded - drag to move, auto-fire!")
