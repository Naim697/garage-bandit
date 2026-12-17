-- GARAGE BANDIT — Script client principal (version corrigée)
-- HUD (pièces, revenu, voitures, bouclier) et notifications.
--
-- CORRECTIONS :
-- 1. Le compte à rebours du bouclier défile en temps réel dans le HUD
--    (avant il restait figé entre deux synchronisations serveur).
-- 2. Maximum 6 notifications à l'écran : les plus anciennes disparaissent
--    au lieu de s'empiler hors du cadre.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local syncEvent = remotes:WaitForChild("SyncState")
local notifyEvent = remotes:WaitForChild("Notify")

local state = {
	coins = 0,
	income = 0,
	voitures = 0,
	speedLevel = 0,
	upgradeCost = 150,
	shieldRemaining = 0,
	shieldReady = true,
	parts = 0,
}

local playerGui = player:WaitForChild("PlayerGui")

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "GarageBanditHUD"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.Parent = playerGui

local function makeLabel(props)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextStrokeTransparency = 0.4
	label.TextScaled = true
	for key, value in props do
		label[key] = value
	end
	return label
end

local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.AnchorPoint = Vector2.new(0.5, 0)
topBar.Position = UDim2.new(0.5, 0, 0, 10)
topBar.Size = UDim2.new(0, 620, 0, 42)
topBar.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
topBar.BackgroundTransparency = 0.35
topBar.BorderSizePixel = 0
topBar.Parent = screenGui

local topCorner = Instance.new("UICorner")
topCorner.CornerRadius = UDim.new(0, 10)
topCorner.Parent = topBar

local coinsLabel = makeLabel({
	Name = "Coins",
	Position = UDim2.new(0, 10, 0, 0),
	Size = UDim2.new(0.34, 0, 1, 0),
	Text = "🪙 0",
	TextColor3 = Color3.fromRGB(255, 220, 120),
	TextXAlignment = Enum.TextXAlignment.Left,
})
coinsLabel.Parent = topBar

local incomeLabel = makeLabel({
	Name = "Income",
	Position = UDim2.new(0.36, 0, 0, 0),
	Size = UDim2.new(0.3, 0, 1, 0),
	Text = "+0/min",
	TextColor3 = Color3.fromRGB(140, 230, 150),
	TextXAlignment = Enum.TextXAlignment.Left,
})
incomeLabel.Parent = topBar

local carsLabel = makeLabel({
	Name = "Cars",
	Position = UDim2.new(0.67, 0, 0, 0),
	Size = UDim2.new(0.33, 0, 1, 0),
	Text = "🏎️ 0",
	TextXAlignment = Enum.TextXAlignment.Right,
})
carsLabel.Parent = topBar

local statusLabel = makeLabel({
	Name = "Status",
	Position = UDim2.new(0.5, 0, 0, 58),
	Size = UDim2.new(0, 480, 0, 22),
	Text = "",
	TextSize = 17,
	TextColor3 = Color3.fromRGB(200, 200, 210),
})
statusLabel.Parent = screenGui

local hintLabel = makeLabel({
	Name = "Hint",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -14),
	Size = UDim2.new(0, 820, 0, 24),
	Text = "E sur un socle : acheter  •  ZQSD en voiture  •  Vole les autres, évite leurs pièges, cherche les coffres 🔧 et répare au mécano !",
	TextSize = 17,
	TextColor3 = Color3.fromRGB(230, 230, 240),
})
hintLabel.Parent = screenGui

local notifyContainer = Instance.new("Frame")
notifyContainer.Name = "Notifications"
notifyContainer.AnchorPoint = Vector2.new(0.5, 0)
notifyContainer.Position = UDim2.new(0.5, 0, 0, 92)
notifyContainer.Size = UDim2.new(0, 640, 0, 240)
notifyContainer.BackgroundTransparency = 1
notifyContainer.Parent = screenGui

local notifyLayout = Instance.new("UIListLayout")
notifyLayout.FillDirection = Enum.FillDirection.Vertical
notifyLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
notifyLayout.Padding = UDim.new(0, 6)
notifyLayout.SortOrder = Enum.SortOrder.LayoutOrder
notifyLayout.Parent = notifyContainer

local MAX_TOASTS = 6
local activeToasts = {}

local function notify(text)
	local toast = Instance.new("TextLabel")
	toast.Size = UDim2.new(1, 0, 0, 30)
	toast.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
	toast.BackgroundTransparency = 0.25
	toast.Font = Enum.Font.GothamBold
	toast.Text = text
	toast.TextSize = 17
	toast.TextColor3 = Color3.fromRGB(255, 255, 255)
	toast.TextStrokeTransparency = 0.4
	toast.BorderSizePixel = 0
	toast.Parent = notifyContainer

	local toastCorner = Instance.new("UICorner")
	toastCorner.CornerRadius = UDim.new(0, 8)
	toastCorner.Parent = toast

	-- CORRECTION : au-delà de 6 toasts, le plus ancien est retiré immédiatement.
	table.insert(activeToasts, toast)
	if #activeToasts > MAX_TOASTS then
		local oldest = table.remove(activeToasts, 1)
		if oldest then
			oldest:Destroy()
		end
	end

	task.delay(3.5, function()
		local index = table.find(activeToasts, toast)
		if index then
			table.remove(activeToasts, index)
		end
		local fade = TweenService:Create(toast, TweenInfo.new(0.5), { TextTransparency = 1, BackgroundTransparency = 1 })
		fade:Play()
		fade.Completed:Wait()
		toast:Destroy()
	end)
end

local function updateHud()
	coinsLabel.Text = "🪙 " .. state.coins
	incomeLabel.Text = "+" .. state.income .. "/min"
	carsLabel.Text = "🏎️ " .. state.voitures

	local parts = {}
	if state.speedLevel > 0 then
		table.insert(parts, "⚙️ Vitesse niveau " .. state.speedLevel)
	end
	if state.parts > 0 then
		table.insert(parts, "🔧 " .. state.parts .. " pièce(s) mécanique(s)")
	end
	if state.shieldRemaining > 0 then
		table.insert(parts, "🛡️ Bouclier " .. state.shieldRemaining .. "s")
	elseif not state.shieldReady then
		table.insert(parts, "🛡️ Bouclier en recharge")
	end
	statusLabel.Text = table.concat(parts, "  •  ")
end

syncEvent.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then
		return
	end
	for key, value in payload do
		state[key] = value
	end
	updateHud()
end)

notifyEvent.OnClientEvent:Connect(function(text)
	if type(text) == "string" then
		notify(text)
	end
end)

-- CORRECTION : le bouclier défile seconde par seconde côté client.
task.spawn(function()
	while true do
		task.wait(1)
		if state.shieldRemaining > 0 then
			state.shieldRemaining = math.max(state.shieldRemaining - 1, 0)
			updateHud()
		end
	end
end)

updateHud()
