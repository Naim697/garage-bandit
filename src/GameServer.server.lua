-- GARAGE BANDIT — Script serveur principal
-- Carte de garages, caisses mystère, voitures conduisables, revenu passif,
-- vol de voitures entre joueurs, bouclier de défense et sauvegarde.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local DataStoreService = game:GetService("DataStoreService")
local Lighting = game:GetService("Lighting")

local RNG = Random.new()

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = ReplicatedStorage

local SyncEvent = Instance.new("RemoteEvent")
SyncEvent.Name = "SyncState"
SyncEvent.Parent = remotes

local NotifyEvent = Instance.new("RemoteEvent")
NotifyEvent.Name = "Notify"
NotifyEvent.Parent = remotes

local RARITIES = {
	{ name = "Commun",     color = Color3.fromRGB(170, 170, 180), broadcast = false },
	{ name = "Rare",       color = Color3.fromRGB(70, 130, 240),  broadcast = false },
	{ name = "Épique",     color = Color3.fromRGB(170, 80, 240),  broadcast = false },
	{ name = "Légendaire", color = Color3.fromRGB(255, 200, 60),  broadcast = true },
	{ name = "Mythique",   color = Color3.fromRGB(255, 80, 140),  broadcast = true },
}

local RARITY_BY_NAME = {}
for index, rarity in RARITIES do
	rarity.index = index
	RARITY_BY_NAME[rarity.name] = rarity
end

local CARS = {
	{ name = "Citadine Rouillée", rarity = "Commun",     income = 5,   speed = 45 },
	{ name = "Van Bricolage",     rarity = "Commun",     income = 7,   speed = 42 },
	{ name = "Berline Sport",     rarity = "Rare",       income = 16,  speed = 62 },
	{ name = "Pick-up Turbo",     rarity = "Rare",       income = 20,  speed = 58 },
	{ name = "Coupé Éclair",      rarity = "Épique",     income = 48,  speed = 82 },
	{ name = "Muscle V8",         rarity = "Épique",     income = 58,  speed = 78 },
	{ name = "Hypercar Or",       rarity = "Légendaire", income = 150, speed = 108 },
	{ name = "F1 Fantôme",        rarity = "Légendaire", income = 190, speed = 118 },
	{ name = "Voiture Arc-en-ciel", rarity = "Mythique", income = 520, speed = 132 },
}

local CAR_BY_NAME = {}
for _, car in CARS do
	CAR_BY_NAME[car.name] = car
end

local CRATES = {
	{ id = "simple",  name = "Caisse Simple",  cost = 100,  color = Color3.fromRGB(150, 150, 160), odds = { Commun = 70, Rare = 25, Épique = 5 } },
	{ id = "sport",   name = "Caisse Sport",   cost = 500,  color = Color3.fromRGB(70, 130, 240),  odds = { Rare = 60, Épique = 32, Légendaire = 8 } },
	{ id = "premium", name = "Caisse Premium", cost = 2500, color = Color3.fromRGB(255, 200, 60),  odds = { Épique = 55, Légendaire = 38, Mythique = 7 } },
}

local MAX_SPEED_LEVEL = 10
local SPEED_BONUS_PER_LEVEL = 0.08
local UPGRADE_BASE_COST = 150
local SHIELD_DURATION = 60
local SHIELD_COOLDOWN = 120
local SLOTS_PER_PLOT = 4
local INCOME_TICK = 30
local SAVE_STORE_NAME = "GarageBanditSave_v1"

local PLOT_POSITIONS = {
	{ center = Vector3.new(-135, 0, -45), facing = 1 },
	{ center = Vector3.new(-45, 0, -45),  facing = 1 },
	{ center = Vector3.new(45, 0, -45),   facing = 1 },
	{ center = Vector3.new(135, 0, -45),  facing = 1 },
	{ center = Vector3.new(-135, 0, 45),  facing = -1 },
	{ center = Vector3.new(-45, 0, 45),   facing = -1 },
	{ center = Vector3.new(45, 0, 45),    facing = -1 },
	{ center = Vector3.new(135, 0, 45),   facing = -1 },
}
local PLOT_HALF_X = 20
local PLOT_HALF_Z = 17

local carsFolder = Instance.new("Folder")
carsFolder.Name = "Cars"
carsFolder.Parent = workspace

local playerData = {}
local dataByUserId = {}
local nextCarId = 1

local addCoins
local handleCarEntered
local handleCarExited

local function notify(player, text)
	NotifyEvent:FireClient(player, text)
end

local function makeBillboard(parent, text, offsetY, textColor, textSize)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "InfoBillboard"
	billboard.Size = UDim2.new(0, 240, 0, 44)
	billboard.StudsOffset = Vector3.new(0, offsetY, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 120

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = textColor or Color3.fromRGB(255, 255, 255)
	label.TextStrokeTransparency = 0.35
	if textSize then
		label.TextSize = textSize
	end
	label.Parent = billboard

	billboard.Parent = parent
	return billboard
end

local function buildPart(props)
	local part = Instance.new("Part")
	part.Anchored = true
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in props do
		part[key] = value
	end
	return part
end

local plots = {}

local function buildPlots()
	for index, config in PLOT_POSITIONS do
		local center = config.center
		local facing = config.facing
		local yaw = facing > 0 and math.pi or 0

		local plot = {
			index = index,
			center = center,
			facing = facing,
			ownerUserId = nil,
			slots = {},
		}

		local slotOffsets = { Vector3.new(-8, 0, -8), Vector3.new(8, 0, -8), Vector3.new(-8, 0, 6), Vector3.new(8, 0, 6) }
		for slotIndex, offset in slotOffsets do
			local worldPos = center + Vector3.new(offset.X, 0, facing * offset.Z)
			plot.slots[slotIndex] = {
				cframe = CFrame.new(worldPos) * CFrame.Angles(0, yaw, 0),
				occupied = false,
			}
		end

		local pad = buildPart({
			Name = "Pad" .. index,
			Size = Vector3.new(40, 0.2, 34),
			Position = center + Vector3.new(0, 0.1, 0),
			Color = Color3.fromRGB(90, 90, 100),
			Material = Enum.Material.Concrete,
		})
		pad.Parent = workspace

		local backWall = buildPart({
			Name = "MurFond" .. index,
			Size = Vector3.new(34, 10, 1),
			Position = center + Vector3.new(0, 5, facing * -14),
			Color = Color3.fromRGB(60, 60, 75),
			Material = Enum.Material.Concrete,
		})
		backWall.Parent = workspace

		for _, side in { -1, 1 } do
			local sideWall = buildPart({
				Name = "MurCote" .. index .. side,
				Size = Vector3.new(1, 10, 24),
				Position = center + Vector3.new(side * 16, 5, facing * -4),
				Color = Color3.fromRGB(60, 60, 75),
				Material = Enum.Material.Concrete,
			})
			sideWall.Parent = workspace
		end

		local roof = buildPart({
			Name = "Toit" .. index,
			Size = Vector3.new(34, 1, 26),
			Position = center + Vector3.new(0, 10, facing * -4),
			Color = Color3.fromRGB(45, 45, 60),
			Material = Enum.Material.Metal,
		})
		roof.Parent = workspace

		local sign = buildPart({
			Name = "Panneau" .. index,
			Size = Vector3.new(10, 3, 1),
			Position = center + Vector3.new(0, 12.5, facing * -14),
			Color = Color3.fromRGB(220, 60, 60),
		})
		sign.Parent = workspace
		makeBillboard(sign, "GARAGE LIBRE", 3, Color3.fromRGB(255, 255, 255), 22)
		plot.sign = sign

		plots[index] = plot
	end
end

local function plotAtPosition(position)
	for _, plot in plots do
		local delta = position - plot.center
		if math.abs(delta.X) <= PLOT_HALF_X and math.abs(delta.Z) <= PLOT_HALF_Z then
			return plot
		end
	end
	return nil
end

local function getFreeSlot(plot)
	for slotIndex, slot in plot.slots do
		if not slot.occupied then
			return slotIndex, slot
		end
	end
	return nil, nil
end

local function countOwnedCars(userId)
	local count = 0
	for _, car in carsFolder:GetChildren() do
		if car:GetAttribute("OwnerUserId") == userId then
			count += 1
		end
	end
	return count
end

local function computeIncome(userId)
	local total = 0
	for _, car in carsFolder:GetChildren() do
		if car:GetAttribute("OwnerUserId") == userId then
			total += car:GetAttribute("Income") or 0
		end
	end
	return total
end

local function updatePlotSign(plot)
	if plot.sign then
		local billboard = plot.sign:FindFirstChild("InfoBillboard")
		if billboard and billboard:FindFirstChild("TextLabel") then
			if plot.ownerUserId then
				local ownerName = plot.ownerName or "Joueur"
				billboard.TextLabel.Text = "GARAGE DE " .. string.upper(ownerName)
				billboard.TextLabel.TextColor3 = Color3.fromRGB(140, 230, 150)
			else
				billboard.TextLabel.Text = "GARAGE LIBRE"
				billboard.TextLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
			end
		end
	end
end

local function syncPlayer(player)
	local data = playerData[player]
	if not data then
		return
	end

	local leaderstats = player:FindFirstChild("leaderstats")
	if leaderstats then
		local coinsStat = leaderstats:FindFirstChild("Pièces")
		if coinsStat then
			coinsStat.Value = math.floor(data.coins)
		end
		local carsStat = leaderstats:FindFirstChild("Voitures")
		if carsStat then
			carsStat.Value = countOwnedCars(player.UserId)
		end
	end

	local shieldRemaining = 0
	local now = os.clock()
	if data.shieldUntil > now then
		shieldRemaining = math.ceil(data.shieldUntil - now)
	end

	SyncEvent:FireClient(player, {
		coins = math.floor(data.coins),
		income = computeIncome(player.UserId),
		voitures = countOwnedCars(player.UserId),
		speedLevel = data.speedLevel,
		upgradeCost = UPGRADE_BASE_COST * (data.speedLevel + 1),
		shieldRemaining = shieldRemaining,
		shieldReady = now >= data.shieldCooldownUntil,
	})
end

local function dockCar(car, plot, slotIndex)
	local slot = plot.slots[slotIndex]
	if not slot then
		return
	end
	for _, other in plots do
		for _, otherSlot in other.slots do
			if otherSlot.car == car then
				otherSlot.occupied = false
				otherSlot.car = nil
			end
		end
	end
	slot.occupied = true
	slot.car = car
	car:SetAttribute("PlotIndex", plot.index)
	car:SetAttribute("SlotIndex", slotIndex)
	car:SetAttribute("Docked", true)
	local chassis = car.PrimaryPart
	if chassis then
		chassis.Anchored = true
		car:PivotTo(slot.cframe)
	end
end

local function undockCar(car)
	local plotIndex = car:GetAttribute("PlotIndex")
	local slotIndex = car:GetAttribute("SlotIndex")
	if plotIndex and slotIndex then
		local plot = plots[plotIndex]
		if plot then
			local slot = plot.slots[slotIndex]
			if slot and slot.car == car then
				slot.occupied = false
				slot.car = nil
			end
		end
	end
	car:SetAttribute("Docked", false)
	local chassis = car.PrimaryPart
	if chassis then
		chassis.Anchored = false
	end
end

local function parkInPlace(car)
	local chassis = car.PrimaryPart
	if not chassis then
		return
	end
	local look = chassis.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	chassis.Anchored = true
	chassis.CFrame = CFrame.new(chassis.Position) * CFrame.Angles(0, yaw, 0)
	car:SetAttribute("Docked", false)
end

local function buildCar(carDef, rarity, ownerUserId, plot, slotIndex)
	local rarityConfig = RARITY_BY_NAME[rarity]
	local id = nextCarId
	nextCarId += 1

	local model = Instance.new("Model")
	model.Name = "Voiture #" .. id

	local chassis = Instance.new("Part")
	chassis.Name = "Chassis"
	chassis.Size = Vector3.new(5, 1.2, 11)
	chassis.Color = rarityConfig.color
	chassis.Material = rarity.name == "Mythique" and Enum.Material.Neon or Enum.Material.Metal
	chassis.Anchored = true
	chassis.CanCollide = true
	chassis.TopSurface = Enum.SurfaceType.Smooth
	chassis.BottomSurface = Enum.SurfaceType.Smooth
	chassis.Parent = model
	model.PrimaryPart = chassis

	local slotCFrame = plot.slots[slotIndex].cframe
	chassis.CFrame = slotCFrame * CFrame.new(0, 1.1, 0)

	local function addWeldedPart(name, size, cframe, color, material)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.Color = color or rarityConfig.color
		part.Material = material or Enum.Material.SmoothPlastic
		part.CanCollide = false
		part.Massless = true
		part.Anchored = false
		part.CFrame = cframe
		part.Parent = model

		local weld = Instance.new("WeldConstraint")
		weld.Part0 = chassis
		weld.Part1 = part
		weld.Parent = part
		return part
	end

	addWeldedPart("Cabine", Vector3.new(4.4, 1.3, 4.6), chassis.CFrame * CFrame.new(0, 1.2, -0.6), Color3.fromRGB(35, 35, 45), Enum.Material.Glass)

	local seat = Instance.new("VehicleSeat")
	seat.Name = "Seat"
	seat.Size = Vector3.new(3, 0.6, 2)
	seat.Color = Color3.fromRGB(25, 25, 30)
	seat.HeadsUpDisplay = false
	seat.MaxSpeed = 0
	seat.Torque = 0
	seat.Massless = true
	seat.Anchored = false
	seat.CFrame = chassis.CFrame * CFrame.new(0, 1.05, 1.2)
	seat.Parent = model

	local seatWeld = Instance.new("WeldConstraint")
	seatWeld.Part0 = chassis
	seatWeld.Part1 = seat
	seatWeld.Parent = seat

	for _, side in { -1, 1 } do
		local wheel = addWeldedPart("Roue", Vector3.new(0.9, 2.2, 2.2), chassis.CFrame * CFrame.new(side * 2.5, -0.55, side > 0 and 3.6 or -3.6), Color3.fromRGB(25, 25, 28), Enum.Material.SmoothPlastic)
		wheel.Shape = Enum.PartType.Cylinder
	end

	if rarity.index >= 3 then
		addWeldedPart("Aileron", Vector3.new(4.6, 0.3, 1.2), chassis.CFrame * CFrame.new(0, 1.3, 5), Color3.fromRGB(30, 30, 35), Enum.Material.Metal)
	end

	for _, side in { -1, 1 } do
		addWeldedPart("Phare", Vector3.new(1, 0.4, 0.3), chassis.CFrame * CFrame.new(side * 1.6, 0.2, -5.4), Color3.fromRGB(255, 240, 180), Enum.Material.Neon)
	end

	model:SetAttribute("CarId", id)
	model:SetAttribute("OwnerUserId", ownerUserId)
	model:SetAttribute("DisplayName", carDef.name)
	model:SetAttribute("Rarity", rarity)
	model:SetAttribute("Income", carDef.income)
	model:SetAttribute("Speed", carDef.speed)
	model:SetAttribute("ThiefUserId", nil)

	model.Parent = carsFolder
	dockCar(model, plot, slotIndex)

	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local occupant = seat.Occupant
		if occupant then
			local player = Players:GetPlayerFromCharacter(occupant.Parent)
			if player then
				task.spawn(handleCarEntered, model, player)
			end
		else
			local lastDriver = model:GetAttribute("ThiefUserId") or model:GetAttribute("OwnerUserId")
			task.spawn(handleCarExited, model, lastDriver)
		end
	end)

	return model
end

function handleCarEntered(car, player)
	local data = playerData[player]
	if not data then
		return
	end
	local chassis = car.PrimaryPart
	if not chassis then
		return
	end

	local ownerId = car:GetAttribute("OwnerUserId")
	undockCar(car)

	if ownerId ~= player.UserId then
		local ownerData = dataByUserId[ownerId]
		if ownerData and ownerData.shieldUntil > os.clock() then
			local seat = car:FindFirstChild("Seat")
			local occupant = seat and seat.Occupant
			if occupant then
				occupant.Sit = false
			end
			notify(player, "🛡️ Cette voiture est protégée par un bouclier !")
			parkInPlace(car)
			return
		end

		car:SetAttribute("ThiefUserId", player.UserId)
		local displayName = car:GetAttribute("DisplayName")
		notify(player, "😈 Tu voles la " .. displayName .. " ! Ramène-la dans TON garage pour la garder.")
		local owner = Players:GetPlayerByUserId(ownerId)
		if owner then
			notify(owner, "🚨 " .. player.Name .. " est en train de voler ta " .. displayName .. " ! Poursuis-le !")
		end
		NotifyEvent:FireAllClients("🚨 " .. player.Name .. " vient de voler une voiture !")
	else
		car:SetAttribute("ThiefUserId", nil)
	end
end

function handleCarExited(car, lastDriverUserId)
	if not lastDriverUserId then
		parkInPlace(car)
		return
	end
	local chassis = car.PrimaryPart
	if not chassis then
		return
	end

	local plot = plotAtPosition(chassis.Position)
	local ownerId = car:GetAttribute("OwnerUserId")

	if plot and plot.ownerUserId == lastDriverUserId then
		local slotIndex = getFreeSlot(plot)
		if slotIndex then
			if ownerId ~= lastDriverUserId then
				local displayName = car:GetAttribute("DisplayName")
				local thiefData = dataByUserId[lastDriverUserId]
				local thiefName = thiefData and thiefData.name or "Un joueur"
				car:SetAttribute("OwnerUserId", lastDriverUserId)
				car:SetAttribute("ThiefUserId", nil)

				local oldOwner = Players:GetPlayerByUserId(ownerId)
				if oldOwner then
					notify(oldOwner, "😢 " .. thiefName .. " a volé ta " .. displayName .. " ! Vole-lui en une autre pour te venger.")
				end
				local thief = Players:GetPlayerByUserId(lastDriverUserId)
				if thief then
					notify(thief, "😈 Tu as volé la " .. displayName .. " ! Elle rapporte maintenant pour toi.")
				end
				local rarity = car:GetAttribute("Rarity")
				if RARITY_BY_NAME[rarity] and RARITY_BY_NAME[rarity].broadcast then
					NotifyEvent:FireAllClients("🏆 " .. thiefName .. " vient de voler une " .. displayName .. " (" .. rarity .. ") !")
				end
			end
			local updatedPlot = plot
			dockCar(car, updatedPlot, slotIndex)
			return
		end
	end

	parkInPlace(car)
end

local function driveCar(car, seat, chassis, dt)
	local throttle = seat.Throttle
	local steer = seat.Steer

	local ownerId = car:GetAttribute("OwnerUserId")
	local ownerData = dataByUserId[ownerId]
	local mult = 1 + SPEED_BONUS_PER_LEVEL * (ownerData and ownerData.speedLevel or 0)
	local speed = (car:GetAttribute("Speed") or 50) * mult

	local pos = chassis.Position
	local look = chassis.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.05 then
		flat = Vector3.new(0, 0, -1)
	else
		flat = flat.Unit
	end
	local yaw = math.atan2(-flat.X, -flat.Z)

	local newHorizontal
	if throttle ~= 0 then
		if steer ~= 0 then
			yaw -= math.rad(70 * dt) * steer * (throttle >= 0 and 1 or -1)
		end
		local dir = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
		local targetSpeed = speed * throttle
		if throttle < 0 then
			targetSpeed = targetSpeed * 0.5
		end
		newHorizontal = dir * targetSpeed
	else
		local vel = chassis.AssemblyLinearVelocity
		newHorizontal = Vector3.new(vel.X * 0.85, 0, vel.Z * 0.85)
	end

	chassis.CFrame = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)
	chassis.AssemblyLinearVelocity = newHorizontal + Vector3.new(0, chassis.AssemblyLinearVelocity.Y, 0)
end

RunService.Heartbeat:Connect(function(dt)
	for _, car in carsFolder:GetChildren() do
		local chassis = car.PrimaryPart
		local seat = car:FindFirstChild("Seat")
		if chassis and seat and seat.Occupant and not chassis.Anchored then
			local ok, err = pcall(driveCar, car, seat, chassis, dt)
			if not ok then
				warn("[GARAGE BANDIT] Erreur de conduite : " .. tostring(err))
			end
		end
	end
end)

local function buildRoadAndDecor()
	local ground = buildPart({
		Name = "Sol",
		Size = Vector3.new(900, 1, 900),
		Position = Vector3.new(0, -0.5, 0),
		Color = Color3.fromRGB(106, 148, 80),
		Material = Enum.Material.Grass,
	})
	ground.Parent = workspace

	local road = buildPart({
		Name = "Route",
		Size = Vector3.new(900, 0.2, 26),
		Position = Vector3.new(0, 0.05, 0),
		Color = Color3.fromRGB(55, 55, 60),
		Material = Enum.Material.Asphalt,
	})
	road.Parent = workspace

	for x = -420, 420, 40 do
		local stripe = buildPart({
			Name = "Bande",
			Size = Vector3.new(14, 0.1, 1.2),
			Position = Vector3.new(x, 0.16, 0),
			Color = Color3.fromRGB(240, 240, 230),
			CanCollide = false,
		})
		stripe.Parent = workspace
	end

	for _, side in { -1, 1 } do
		local connector = buildPart({
			Name = "Bretelle",
			Size = Vector3.new(26, 0.2, 70),
			Position = Vector3.new(0, 0.05, side * 40),
			Color = Color3.fromRGB(55, 55, 60),
			Material = Enum.Material.Asphalt,
		})
		connector.Parent = workspace
	end

	local spawnLocation = Instance.new("SpawnLocation")
	spawnLocation.Size = Vector3.new(14, 1, 14)
	spawnLocation.Position = Vector3.new(0, 0.5, 0)
	spawnLocation.Anchored = true
	spawnLocation.Neutral = true
	spawnLocation.Color = Color3.fromRGB(220, 60, 60)
	spawnLocation.Material = Enum.Material.Concrete
	spawnLocation.TopSurface = Enum.SurfaceType.Smooth
	spawnLocation.Parent = workspace

	local sign = buildPart({
		Name = "PanneauCentral",
		Size = Vector3.new(22, 7, 1),
		Position = Vector3.new(0, 12, -14),
		Color = Color3.fromRGB(30, 30, 40),
	})
	sign.Parent = workspace
	makeBillboard(sign, "🏎️ GARAGE BANDIT", 6, Color3.fromRGB(255, 120, 120), 26)

	local wallData = {
		{ pos = Vector3.new(0, 20, -450),   size = Vector3.new(904, 40, 4) },
		{ pos = Vector3.new(0, 20, 450),    size = Vector3.new(904, 40, 4) },
		{ pos = Vector3.new(-450, 20, 0),   size = Vector3.new(4, 40, 904) },
		{ pos = Vector3.new(450, 20, 0),    size = Vector3.new(4, 40, 904) },
	}
	for _, wall in wallData do
		local wallPart = buildPart({
			Name = "Mur",
			Size = wall.size,
			Position = wall.pos,
			Color = Color3.fromRGB(60, 60, 70),
			Transparency = 1,
		})
		wallPart.Parent = workspace
	end

	for i = 1, 30 do
		local angle = RNG:NextNumber() * math.pi * 2
		local distance = 180 + RNG:NextNumber() * 220
		local pos = Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
		if RNG:NextNumber() < 0.6 then
			local trunk = buildPart({
				Name = "Arbre",
				Size = Vector3.new(2.4, 9, 2.4),
				Position = pos + Vector3.new(0, 4.5, 0),
				Color = Color3.fromRGB(102, 74, 46),
				Material = Enum.Material.Wood,
			})
			trunk.Parent = workspace
			local leaves = buildPart({
				Name = "Feuillage",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(8, 8, 8),
				Position = pos + Vector3.new(0, 11, 0),
				Color = Color3.fromRGB(58, 125, 55),
				Material = Enum.Material.Grass,
			})
			leaves.Parent = workspace
		else
			local rock = buildPart({
				Name = "Rocher",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(4, 4, 4),
				Position = pos + Vector3.new(0, 1.5, 0),
				Color = Color3.fromRGB(130, 130, 135),
				Material = Enum.Material.Slate,
			})
			rock.Parent = workspace
		end
	end
end

local function buildPedestal(plot, offset, labelText, actionText, objectText, color, callback)
	local facing = plot.facing
	local position = plot.center + Vector3.new(offset.X, 0, facing * offset.Z)
	local pedestal = buildPart({
		Name = "Socle_" .. labelText,
		Size = Vector3.new(3.5, 3, 3.5),
		Position = position + Vector3.new(0, 1.6, 0),
		Color = color,
		Material = Enum.Material.Metal,
	})
	pedestal.Parent = workspace
	makeBillboard(pedestal, labelText, 3, color, 17)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = pedestal
	prompt.Triggered:Connect(function(player)
		local ok, err = pcall(callback, player)
		if not ok then
			warn("[GARAGE BANDIT] Erreur d'action : " .. tostring(err))
		end
	end)
	return pedestal
end

local function buyCrate(player, crate)
	local data = playerData[player]
	if not data then
		return
	end
	local plot = plots[data.plotIndex]
	if not plot or plot.ownerUserId ~= player.UserId then
		notify(player, "Tu n'as pas de garage !")
		return
	end
	if data.coins < crate.cost then
		notify(player, "❌ Il te manque " .. (crate.cost - math.floor(data.coins)) .. " pièces pour la " .. crate.name .. ".")
		return
	end
	local slotIndex = getFreeSlot(plot)
	if not slotIndex then
		notify(player, "❌ Garage plein ! Vole une voiture... ou attends une extension.")
		return
	end

	addCoins(player, data, -crate.cost)

	local roll = RNG:NextInteger(1, 100)
	local cumulative = 0
	local chosenRarity = "Commun"
	for rarityName, chance in crate.odds do
		cumulative += chance
		if roll <= cumulative then
			chosenRarity = rarityName
			break
		end
	end

	local pool = {}
	for _, carDef in CARS do
		if carDef.rarity == chosenRarity then
			table.insert(pool, carDef)
		end
	end
	local carDef = pool[RNG:NextInteger(1, #pool)]

	buildCar(carDef, chosenRarity, player.UserId, plot, slotIndex)
	syncPlayer(player)

	local rarityConfig = RARITY_BY_NAME[chosenRarity]
	if rarityConfig and rarityConfig.broadcast then
		NotifyEvent:FireAllClients("🏆 " .. player.Name .. " a obtenu " .. carDef.name .. " (" .. chosenRarity .. ") dans une " .. crate.name .. " !")
		notify(player, "🎉✨ " .. carDef.name .. " (" .. chosenRarity .. ") ! Bravo !")
	else
		notify(player, "🎉 " .. carDef.name .. " (" .. chosenRarity .. ") ! Elle rapporte +" .. carDef.income .. "/min.")
	end
end

function addCoins(player, data, amount)
	data.coins += amount
end

local function buildPlotStands(plot)
	local crateColors = { simple = Color3.fromRGB(150, 150, 160), sport = Color3.fromRGB(70, 130, 240), premium = Color3.fromRGB(255, 200, 60) }
	local offsets = { -14, -7, 0, 7, 14 }

	local simpleIndex = 1
	buildPedestal(plot, Vector3.new(offsets[simpleIndex], 0, 13), "Caisse Simple\n100 🪙", "Acheter", "Caisse Simple", crateColors.simple, function(player)
		buyCrate(player, CRATES[1])
	end)

	buildPedestal(plot, Vector3.new(offsets[2], 0, 13), "Caisse Sport\n500 🪙", "Acheter", "Caisse Sport", crateColors.sport, function(player)
		buyCrate(player, CRATES[2])
	end)

	buildPedestal(plot, Vector3.new(offsets[3], 0, 13), "Caisse Premium\n2500 🪙", "Acheter", "Caisse Premium", crateColors.premium, function(player)
		buyCrate(player, CRATES[3])
	end)

	buildPedestal(plot, Vector3.new(offsets[4], 0, 13), "🛡️ Bouclier\n60s (gratuit)", "Activer", "Bouclier", Color3.fromRGB(80, 200, 220), function(player)
		local data = playerData[player]
		if not data then
			return
		end
		local now = os.clock()
		if now < data.shieldCooldownUntil then
			notify(player, "⏳ Bouclier rechargé dans " .. math.ceil(data.shieldCooldownUntil - now) .. "s.")
			return
		end
		data.shieldUntil = now + SHIELD_DURATION
		data.shieldCooldownUntil = now + SHIELD_COOLDOWN
		notify(player, "🛡️ Bouclier actif " .. SHIELD_DURATION .. "s ! Tes voitures sont intouchables.")
		syncPlayer(player)
	end)

	buildPedestal(plot, Vector3.new(offsets[5], 0, 13), "⚙️ Vitesse +8%", "Améliorer", "Moteur", Color3.fromRGB(255, 140, 60), function(player)
		local data = playerData[player]
		if not data then
			return
		end
		if data.speedLevel >= MAX_SPEED_LEVEL then
			notify(player, "⚙️ Vitesse déjà au maximum !")
			return
		end
		local cost = UPGRADE_BASE_COST * (data.speedLevel + 1)
		if data.coins < cost then
			notify(player, "❌ Il te manque " .. (cost - math.floor(data.coins)) .. " pièces pour l'amélioration.")
			return
		end
		addCoins(player, data, -cost)
		data.speedLevel += 1
		notify(player, "⚙️ Vitesse niveau " .. data.speedLevel .. " ! Toutes tes voitures vont plus vite.")
		syncPlayer(player)
	end)
end

local function loadPlayerData(player)
	local data = {
		name = player.Name,
		coins = 0,
		speedLevel = 0,
		plotIndex = nil,
		shieldUntil = 0,
		shieldCooldownUntil = 0,
		cars = {},
	}

	local store
	local ok, err = pcall(function()
		store = DataStoreService:GetDataStore(SAVE_STORE_NAME)
	end)
	if ok and store then
		local saved
		local loadOk = pcall(function()
			saved = store:GetAsync("Player_" .. player.UserId)
		end)
		if loadOk and type(saved) == "table" then
			if type(saved.coins) == "number" then
				data.coins = saved.coins
			end
			if type(saved.speedLevel) == "number" then
				data.speedLevel = math.clamp(math.floor(saved.speedLevel), 0, MAX_SPEED_LEVEL)
			end
			if type(saved.cars) == "table" then
				for _, entry in saved.cars do
					if type(entry) == "table" and type(entry.name) == "string" and CAR_BY_NAME[entry.name] then
						table.insert(data.cars, { name = entry.name })
					end
				end
			end
		end
	else
		warn("[GARAGE BANDIT] DataStore indisponible (publie le jeu pour la sauvegarde) : " .. tostring(err))
	end

	return data
end

local function savePlayerData(player)
	local data = playerData[player]
	if not data then
		return
	end
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(SAVE_STORE_NAME)
	end)
	if not ok or not store then
		return
	end

	local cars = {}
	for _, car in carsFolder:GetChildren() do
		if car:GetAttribute("OwnerUserId") == player.UserId and #cars < SLOTS_PER_PLOT then
			table.insert(cars, { name = car:GetAttribute("DisplayName") })
		end
	end

	local payload = {
		coins = math.floor(data.coins),
		speedLevel = data.speedLevel,
		cars = cars,
	}
	pcall(function()
		store:SetAsync("Player_" .. player.UserId, payload)
	end)
end

Players.PlayerAdded:Connect(function(player)
	local data = loadPlayerData(player)
	playerData[player] = data
	dataByUserId[player.UserId] = data

	local plotIndex
	for index, plot in plots do
		if not plot.ownerUserId then
			plotIndex = index
			break
		end
	end
	if plotIndex then
		local plot = plots[plotIndex]
		plot.ownerUserId = player.UserId
		plot.ownerName = player.Name
		data.plotIndex = plotIndex
		updatePlotSign(plot)
	else
		warn("[GARAGE BANDIT] Plus de garage libre pour " .. player.Name)
	end

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"

	local coinsStat = Instance.new("IntValue")
	coinsStat.Name = "Pièces"
	coinsStat.Parent = leaderstats

	local carsStat = Instance.new("IntValue")
	carsStat.Name = "Voitures"
	carsStat.Parent = leaderstats

	leaderstats.Parent = player

	if data.plotIndex then
		local plot = plots[data.plotIndex]
		for _, entry in data.cars do
			local slotIndex = getFreeSlot(plot)
			if not slotIndex then
				break
			end
			local carDef = CAR_BY_NAME[entry.name]
			buildCar(carDef, carDef.rarity, player.UserId, plot, slotIndex)
		end
	end

	player.CharacterAdded:Connect(function()
		task.wait(1)
		syncPlayer(player)
		notify(player, "🏎️ Bienvenue au GARAGE BANDIT ! Marche jusqu'à ton garage rouge, achète une caisse avec E, et vole les voitures des autres !")
	end)

	syncPlayer(player)
end)

Players.PlayerRemoving:Connect(function(player)
	savePlayerData(player)
	local data = playerData[player]
	if data and data.plotIndex then
		local plot = plots[data.plotIndex]
		if plot then
			for _, car in carsFolder:GetChildren() do
				if car:GetAttribute("OwnerUserId") == player.UserId then
					car:Destroy()
				end
			end
			plot.ownerUserId = nil
			plot.ownerName = nil
			for _, slot in plot.slots do
				slot.occupied = false
				slot.car = nil
			end
			updatePlotSign(plot)
		end
	end
	playerData[player] = nil
	dataByUserId[player.UserId] = nil
end)

game:BindToClose(function()
	for _, player in Players:GetPlayers() do
		savePlayerData(player)
	end
	task.wait(1)
end)

task.spawn(function()
	while true do
		task.wait(INCOME_TICK)
		for _, player in Players:GetPlayers() do
			local data = playerData[player]
			if data then
				local income = computeIncome(player.UserId)
				if income > 0 then
					addCoins(player, data, income / 2)
					syncPlayer(player)
				end
			end
		end
	end
end)

buildRoadAndDecor()
buildPlots()
for _, plot in plots do
	buildPlotStands(plot)
end
