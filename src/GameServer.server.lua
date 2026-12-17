-- GARAGE BANDIT — Script serveur principal (version corrigée)
-- Carte de garages, caisses mystère, voitures conduisables, revenu passif,
-- vol de voitures entre joueurs, bouclier de défense et sauvegarde.
--
-- CORRECTIONS :
-- 1. Les épaves ne sont plus ancrées : on peut les pousser jusqu'au mécano.
-- 2. Le bouclier est vérifié AVANT de décrocher la voiture de son emplacement.
-- 3. Les pièges se déclenchent selon le CONDUCTEUR (un voleur qui fuit avec
--    ta voiture déclenche ton piège) et les 2 pièges d'un garage sont posés
--    à des positions différentes.
-- 4. Impossible de voler une épave : elle reste à son propriétaire.
-- 5. Une voiture tombée de la carte est ramenée au garage de son propriétaire.
-- 6. Les pièges d'un joueur sont supprimés quand il quitte la partie.
-- 7. Le HUD est resynchronisé après un vol réussi et après une épave.
-- 8. Construction anti-doublons : les parts déjà présentes dans le lieu
--    (sauvegardées par Studio) ne sont plus recréées.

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
	{ name = "Commun",     color = Color3.fromRGB(170, 170, 180), broadcast = false, hp = 80 },
	{ name = "Rare",       color = Color3.fromRGB(70, 130, 240),  broadcast = false, hp = 100 },
	{ name = "Épique",     color = Color3.fromRGB(170, 80, 240),  broadcast = false, hp = 120 },
	{ name = "Légendaire", color = Color3.fromRGB(255, 200, 60),  broadcast = true,  hp = 150 },
	{ name = "Mythique",   color = Color3.fromRGB(255, 80, 140),  broadcast = true,  hp = 200 },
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
local TRAP_COST = 300
local TRAPS_PER_PLOT = 2
local TRAP_SLOW_SECONDS = 15
local TRAP_DAMAGE = 15
local TOW_PARTS_COST = 2
local CHEST_MAX = 5
local CHEST_RESPAWN_SECONDS = 20
local MECANO_CENTER = Vector3.new(0, 0, -75)
local REPAIR_COST = { Commun = 50, Rare = 150, Épique = 400, Légendaire = 1000, Mythique = 2500 }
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

local trapsFolder = Instance.new("Folder")
trapsFolder.Name = "Traps"
trapsFolder.Parent = workspace

local chestsFolder = Instance.new("Folder")
chestsFolder.Name = "Chests"
chestsFolder.Parent = workspace

local playerData = {}
local dataByUserId = {}
local nextCarId = 1

local addCoins
local handleCarEntered
local handleCarExited
local applyDamage
local wreckCar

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

-- Retrouve une part déjà construite (sauvegardée dans le lieu) par son nom,
-- près d'une position donnée.
local function findExistingPart(name, position, tolerance)
	for _, child in workspace:GetChildren() do
		if child:IsA("BasePart") and child.Name == name then
			if not position or (child.Position - position).Magnitude <= (tolerance or 1) then
				return child
			end
		end
	end
	return nil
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

		-- Les parts du garage ne sont (re)construites que si elles n'existent pas déjà.
		if not workspace:FindFirstChild("Pad" .. index) then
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
		end

		plot.sign = workspace:FindFirstChild("Panneau" .. index)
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
		if car:GetAttribute("OwnerUserId") == userId and not car:GetAttribute("Wrecked") then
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
		parts = data.parts,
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
	if car:GetAttribute("Wrecked") then
		-- CORRECTION : une épave reste libre pour pouvoir être poussée jusqu'au mécano.
		car:SetAttribute("Docked", false)
		return
	end
	local look = chassis.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	chassis.Anchored = true
	chassis.CFrame = CFrame.new(chassis.Position) * CFrame.Angles(0, yaw, 0)
	car:SetAttribute("Docked", false)
end

-- CORRECTION : une voiture tombée de la carte est ramenée au garage de son
-- propriétaire (ou au mécano si son garage est plein).
local function recoverCar(car, chassis)
	local seat = car:FindFirstChild("Seat")
	local occupant = seat and seat.Occupant

	local ownerId = car:GetAttribute("OwnerUserId")
	local ownerData = dataByUserId[ownerId]
	local plot = ownerData and ownerData.plotIndex and plots[ownerData.plotIndex]
	local docked = false
	if plot then
		local slotIndex = getFreeSlot(plot)
		if slotIndex then
			dockCar(car, plot, slotIndex)
			docked = true
		end
	end
	if not docked then
		car:PivotTo(CFrame.new(MECANO_CENTER + Vector3.new(0, 2, 10)))
		chassis.Anchored = true
		car:SetAttribute("Docked", false)
	end

	if occupant then
		occupant.Sit = false
	end

	local driverId = car:GetAttribute("ThiefUserId") or ownerId
	local driver = Players:GetPlayerByUserId(driverId)
	if driver then
		notify(driver, "🌪️ Une voiture est tombée de la carte : elle a été ramenée.")
	end
end

local function updateCarBillboard(model)
	local chassis = model.PrimaryPart
	if not chassis then
		return
	end
	local billboard = chassis:FindFirstChild("InfoBillboard")
	local label = billboard and billboard:FindFirstChild("TextLabel")
	if not label then
		return
	end
	local name = model:GetAttribute("DisplayName")
	local rarity = model:GetAttribute("Rarity")
	local income = model:GetAttribute("Income")
	local health = model:GetAttribute("Health") or 100
	local maxHealth = model:GetAttribute("MaxHealth") or 100
	local pct = math.floor(health / maxHealth * 100 + 0.5)
	local incomeText = model:GetAttribute("Wrecked") and "ÉPAVE" or ("+" .. income .. "/min")
	label.Text = name .. " (" .. rarity .. ") • " .. incomeText .. " • ❤️ " .. pct .. "%"
	local rarityConfig = RARITY_BY_NAME[rarity]
	if rarityConfig then
		label.TextColor3 = rarityConfig.color
	end
end

local function setSmoke(model, level)
	local chassis = model.PrimaryPart
	if not chassis then
		return
	end
	local existing = chassis:FindFirstChild("SmokeEmitter")
	if level <= 0 then
		if existing then
			existing:Destroy()
		end
		return
	end
	if not existing then
		existing = Instance.new("ParticleEmitter")
		existing.Name = "SmokeEmitter"
		existing.Rate = 8
		existing.Lifetime = NumberRange.new(1, 2)
		existing.Speed = NumberRange.new(2, 4)
		existing.SpreadAngle = Vector2.new(25, 25)
		existing.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.8),
			NumberSequenceKeypoint.new(1, 2.5),
		})
		existing.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.4),
			NumberSequenceKeypoint.new(1, 1),
		})
		existing.Parent = chassis
	end
	if level >= 2 then
		existing.Color = ColorSequence.new(Color3.fromRGB(40, 40, 40))
		existing.Rate = 25
	else
		existing.Color = ColorSequence.new(Color3.fromRGB(150, 150, 150))
		existing.Rate = 8
	end
end

applyDamage = function(model, amount)
	if model:GetAttribute("Wrecked") then
		return
	end
	local maxHealth = model:GetAttribute("MaxHealth") or 100
	local health = math.max((model:GetAttribute("Health") or maxHealth) - amount, 0)
	model:SetAttribute("Health", health)
	updateCarBillboard(model)

	local owner = Players:GetPlayerByUserId(model:GetAttribute("OwnerUserId"))
	if health <= 0 then
		wreckCar(model)
	elseif health < maxHealth * 0.4 then
		setSmoke(model, 2)
		-- CORRECTION : le message d'alerte n'est envoyé qu'une fois par panne,
		-- au lieu d'à chaque nouveau coup sous 40% de vie.
		if owner and not model:GetAttribute("LowHealthNotified") then
			model:SetAttribute("LowHealthNotified", true)
			notify(owner, "🔥 " .. model:GetAttribute("DisplayName") .. " est très abîmée ! Répare-la au mécano avant la panne.")
		end
	else
		setSmoke(model, 1)
	end
end

wreckCar = function(model)
	model:SetAttribute("Wrecked", true)
	model:SetAttribute("Health", 0)
	model:SetAttribute("ThiefUserId", nil)
	model:SetAttribute("LowHealthNotified", false)
	setSmoke(model, 2)

	local seat = model:FindFirstChild("Seat")
	local occupant = seat and seat.Occupant
	if occupant then
		occupant.Sit = false
	end

	updateCarBillboard(model)
	local chassis = model.PrimaryPart
	if chassis then
		chassis.AssemblyLinearVelocity = Vector3.zero
		-- CORRECTION : le châssis n'est pas ancré, l'épave peut être poussée.
		chassis.Anchored = false
	end

	local displayName = model:GetAttribute("DisplayName")
	local owner = Players:GetPlayerByUserId(model:GetAttribute("OwnerUserId"))
	if owner then
		notify(owner, "💥 Ta " .. displayName .. " est une ÉPAVE ! Elle ne rapporte plus rien. Emmène-la au mécano (centre de la carte) ou appelle la dépanneuse (" .. TOW_PARTS_COST .. " pièces mécaniques).")
		syncPlayer(owner)
	end
end

local function repairCar(model)
	local maxHealth = model:GetAttribute("MaxHealth") or 100
	model:SetAttribute("Wrecked", false)
	model:SetAttribute("Health", maxHealth)
	model:SetAttribute("LowHealthNotified", false)
	setSmoke(model, 0)
	updateCarBillboard(model)
	local displayName = model:GetAttribute("DisplayName")
	local owner = Players:GetPlayerByUserId(model:GetAttribute("OwnerUserId"))
	if owner then
		notify(owner, "🔧 " .. displayName .. " est réparée ! Elle rapporte à nouveau.")
		syncPlayer(owner)
	end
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
	model:SetAttribute("MaxHealth", rarityConfig.hp)
	model:SetAttribute("Health", rarityConfig.hp)
	model:SetAttribute("Wrecked", false)
	model:SetAttribute("LowHealthNotified", false)

	model.Parent = carsFolder
	dockCar(model, plot, slotIndex)

	local billboard = makeBillboard(chassis, carDef.name .. " (" .. rarity .. ") • +" .. carDef.income .. "/min", 4, rarityConfig.color, 16)
	billboard.MaxDistance = 300
	updateCarBillboard(model)

	chassis.Touched:Connect(function(hit)
		if hit and hit:IsDescendantOf(model) then
			return
		end
		local now = os.clock()
		if now < (model:GetAttribute("DamageCooldown") or 0) then
			return
		end
		local vel = chassis.AssemblyLinearVelocity
		local impactSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
		if impactSpeed < 35 then
			return
		end
		model:SetAttribute("DamageCooldown", now + 0.6)
		applyDamage(model, (impactSpeed - 35) * 1.2)
	end)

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

	if car:GetAttribute("Wrecked") then
		local seat = car:FindFirstChild("Seat")
		local occupant = seat and seat.Occupant
		if occupant then
			occupant.Sit = false
		end
		notify(player, "💥 Cette voiture est une épave ! Emmène-la au mécano (pousse-la) ou appelle la dépanneuse.")
		return
	end

	local ownerId = car:GetAttribute("OwnerUserId")

	-- CORRECTION : le bouclier est vérifié AVANT de décroquer la voiture,
	-- sinon elle quittait son emplacement même quand le vol était bloqué.
	if ownerId ~= player.UserId then
		local ownerData = dataByUserId[ownerId]
		if ownerData and ownerData.shieldUntil > os.clock() then
			local seat = car:FindFirstChild("Seat")
			local occupant = seat and seat.Occupant
			if occupant then
				occupant.Sit = false
			end
			notify(player, "🛡️ Cette voiture est protégée par un bouclier !")
			return
		end
	end

	undockCar(car)

	if ownerId ~= player.UserId then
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
	local chassis = car.PrimaryPart
	if not lastDriverUserId or not chassis then
		parkInPlace(car)
		return
	end

	-- La voiture est toujours garée dans un emplacement enregistré
	-- (éjection par bouclier, récupération après une chute...) : on n'y touche pas.
	if car:GetAttribute("Docked") then
		local plotIndex = car:GetAttribute("PlotIndex")
		local slotIndex = car:GetAttribute("SlotIndex")
		local plot = plots[plotIndex]
		local slot = plot and plot.slots[slotIndex]
		if slot and slot.car == car then
			return
		end
		parkInPlace(car)
		return
	end

	local plot = plotAtPosition(chassis.Position)
	local ownerId = car:GetAttribute("OwnerUserId")

	if plot and plot.ownerUserId == lastDriverUserId then
		local slotIndex = getFreeSlot(plot)
		if slotIndex then
			if ownerId ~= lastDriverUserId then
				-- CORRECTION : une épave ne change pas de propriétaire.
				if car:GetAttribute("Wrecked") then
					local thief = Players:GetPlayerByUserId(lastDriverUserId)
					if thief then
						notify(thief, "💥 Une épave ne se vole pas ! Elle reste à son propriétaire.")
					end
					parkInPlace(car)
					return
				end

				local displayName = car:GetAttribute("DisplayName")
				local thiefData = dataByUserId[lastDriverUserId]
				local thiefName = thiefData and thiefData.name or "Un joueur"
				car:SetAttribute("OwnerUserId", lastDriverUserId)
				car:SetAttribute("ThiefUserId", nil)

				local oldOwner = Players:GetPlayerByUserId(ownerId)
				if oldOwner then
					notify(oldOwner, "😢 " .. thiefName .. " a volé ta " .. displayName .. " ! Vole-lui en une autre pour te venger.")
					syncPlayer(oldOwner)
				end
				local thief = Players:GetPlayerByUserId(lastDriverUserId)
				if thief then
					notify(thief, "😈 Tu as volé la " .. displayName .. " ! Elle rapporte maintenant pour toi.")
					syncPlayer(thief)
				end
				local rarity = car:GetAttribute("Rarity")
				if RARITY_BY_NAME[rarity] and RARITY_BY_NAME[rarity].broadcast then
					NotifyEvent:FireAllClients("🏆 " .. thiefName .. " vient de voler une " .. displayName .. " (" .. rarity .. ") !")
				end
			end
			dockCar(car, plot, slotIndex)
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

	local slowUntil = car:GetAttribute("SlowUntil") or 0
	if os.clock() < slowUntil then
		speed = speed * 0.5
	end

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
	local now = os.clock()
	for _, car in carsFolder:GetChildren() do
		local chassis = car.PrimaryPart
		local seat = car:FindFirstChild("Seat")
		local driving = chassis and seat and seat.Occupant and not chassis.Anchored

		if driving then
			local ok, err = pcall(driveCar, car, seat, chassis, dt)
			if not ok then
				warn("[GARAGE BANDIT] Erreur de conduite : " .. tostring(err))
			end
		end

		-- CORRECTION : sécurité anti-chute dans le vide.
		if chassis and chassis.Position.Y < -20 then
			local ok, err = pcall(recoverCar, car, chassis)
			if not ok then
				warn("[GARAGE BANDIT] Erreur de récupération : " .. tostring(err))
			end
		end

		if driving and not car:GetAttribute("Wrecked") then
			-- CORRECTION : on compare le piège au CONDUCTEUR (voleur ou propriétaire)
			-- et non au propriétaire de la voiture. Un voleur qui fuit avec ta
			-- voiture déclenche donc bien TON piège.
			local driverId = car:GetAttribute("ThiefUserId") or car:GetAttribute("OwnerUserId")
			local vel = chassis.AssemblyLinearVelocity
			if Vector3.new(vel.X, 0, vel.Z).Magnitude > 10 then
				for _, trap in trapsFolder:GetChildren() do
					if trap:GetAttribute("PlotOwnerId") ~= driverId then
						local tpos = trap.Position
						local cpos = chassis.Position
						if math.abs(cpos.X - tpos.X) <= 6 and math.abs(cpos.Z - tpos.Z) <= 2.5 and cpos.Y < 8 then
							if now > (trap:GetAttribute("ReadyAt") or 0) then
								trap:SetAttribute("ReadyAt", now + 10)
								car:SetAttribute("SlowUntil", now + TRAP_SLOW_SECONDS)
								applyDamage(car, TRAP_DAMAGE)
								local driver = Players:GetPlayerByUserId(driverId)
								if driver then
									notify(driver, "⚠️ Piégé ! Bande de clous : vitesse réduite " .. TRAP_SLOW_SECONDS .. "s !")
								end
							end
						end
					end
				end
			end
		end
	end
end)

local function buildRoadAndDecor()
	if not workspace:FindFirstChild("Sol") then
		local ground = buildPart({
			Name = "Sol",
			Size = Vector3.new(900, 1, 900),
			Position = Vector3.new(0, -0.5, 0),
			Color = Color3.fromRGB(106, 148, 80),
			Material = Enum.Material.Grass,
		})
		ground.Parent = workspace
	end

	-- CORRECTION anti-doublons : tout ce qui est déterministe n'est construit
	-- que s'il n'existe pas déjà dans le lieu.
	if not workspace:FindFirstChild("Route") then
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
	end

	if not workspace:FindFirstChildOfClass("SpawnLocation") then
		local spawnLocation = Instance.new("SpawnLocation")
		spawnLocation.Size = Vector3.new(14, 1, 14)
		spawnLocation.Position = Vector3.new(0, 0.5, 0)
		spawnLocation.Anchored = true
		spawnLocation.Neutral = true
		spawnLocation.Color = Color3.fromRGB(220, 60, 60)
		spawnLocation.Material = Enum.Material.Concrete
		spawnLocation.TopSurface = Enum.SurfaceType.Smooth
		spawnLocation.Parent = workspace
	end

	if not workspace:FindFirstChild("PanneauCentral") then
		local sign = buildPart({
			Name = "PanneauCentral",
			Size = Vector3.new(22, 7, 1),
			Position = Vector3.new(0, 12, -14),
			Color = Color3.fromRGB(30, 30, 40),
		})
		sign.Parent = workspace
		makeBillboard(sign, "🏎️ GARAGE BANDIT", 6, Color3.fromRGB(255, 120, 120), 26)
	end

	-- Les murs invisibles ont des noms uniques (MurBord1 à 4) pour pouvoir
	-- être retrouvés s'ils sont déjà présents dans le lieu.
	if not workspace:FindFirstChild("MurBord1") then
		local wallData = {
			{ pos = Vector3.new(0, 20, -450),   size = Vector3.new(904, 40, 4),  name = "MurBord1" },
			{ pos = Vector3.new(0, 20, 450),    size = Vector3.new(904, 40, 4),  name = "MurBord2" },
			{ pos = Vector3.new(-450, 20, 0),   size = Vector3.new(4, 40, 904),  name = "MurBord3" },
			{ pos = Vector3.new(450, 20, 0),    size = Vector3.new(4, 40, 904),  name = "MurBord4" },
		}
		for _, wall in wallData do
			local wallPart = buildPart({
				Name = wall.name,
				Size = wall.size,
				Position = wall.pos,
				Color = Color3.fromRGB(60, 60, 70),
				Transparency = 1,
			})
			wallPart.Parent = workspace
		end
	end

	-- Les arbres et rochers vont dans un dossier dédié, recréé seulement s'il est vide.
	local decor = workspace:FindFirstChild("Decor")
	if not decor then
		decor = Instance.new("Folder")
		decor.Name = "Decor"
		decor.Parent = workspace
	end
	if #decor:GetChildren() == 0 then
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
				trunk.Parent = decor
				local leaves = buildPart({
					Name = "Feuillage",
					Shape = Enum.PartType.Ball,
					Size = Vector3.new(8, 8, 8),
					Position = pos + Vector3.new(0, 11, 0),
					Color = Color3.fromRGB(58, 125, 55),
					Material = Enum.Material.Grass,
				})
				leaves.Parent = decor
			else
				local rock = buildPart({
					Name = "Rocher",
					Shape = Enum.PartType.Ball,
					Size = Vector3.new(4, 4, 4),
					Position = pos + Vector3.new(0, 1.5, 0),
					Color = Color3.fromRGB(130, 130, 135),
					Material = Enum.Material.Slate,
				})
				rock.Parent = decor
			end
		end
	end
end

-- Crée (ou réutilise) un socle d'action et y branche son ProximityPrompt.
local function makePedestal(position, labelText, actionText, objectText, color, callback)
	local center = position + Vector3.new(0, 1.6, 0)
	local pedestal = findExistingPart("Socle_" .. labelText, center)
	if not pedestal then
		pedestal = buildPart({
			Name = "Socle_" .. labelText,
			Size = Vector3.new(3.5, 3, 3.5),
			Position = center,
			Color = color,
			Material = Enum.Material.Metal,
		})
		pedestal.Parent = workspace
		makeBillboard(pedestal, labelText, 3, color, 17)
	end

	local prompt = pedestal:FindFirstChildOfClass("ProximityPrompt")
	if not prompt then
		prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = actionText
		prompt.ObjectText = objectText
		prompt.HoldDuration = 0.4
		prompt.MaxActivationDistance = 12
		prompt.RequiresLineOfSight = false
		prompt.Parent = pedestal
	end
	prompt.Triggered:Connect(function(player)
		local ok, err = pcall(callback, player)
		if not ok then
			warn("[GARAGE BANDIT] Erreur d'action : " .. tostring(err))
		end
	end)
	return pedestal
end

local function buildPedestal(plot, offset, labelText, actionText, objectText, color, callback)
	local facing = plot.facing
	local position = plot.center + Vector3.new(offset.X, 0, facing * offset.Z)
	return makePedestal(position, labelText, actionText, objectText, color, callback)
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

	buildPedestal(plot, Vector3.new(12, 0, -12), "⚠️ Piège\n" .. TRAP_COST .. " 🪙", "Poser", "Bande de clous", Color3.fromRGB(200, 60, 60), function(player)
		local data = playerData[player]
		if not data then
			return
		end
		local plot = plots[data.plotIndex]
		if not plot or plot.ownerUserId ~= player.UserId then
			notify(player, "Tu n'as pas de garage !")
			return
		end
		plot.trapCount = plot.trapCount or 0
		if plot.trapCount >= TRAPS_PER_PLOT then
			notify(player, "❌ Maximum " .. TRAPS_PER_PLOT .. " pièges par garage !")
			return
		end
		if data.coins < TRAP_COST then
			notify(player, "❌ Il te manque " .. (TRAP_COST - math.floor(data.coins)) .. " pièces pour le piège.")
			return
		end
		addCoins(player, data, -TRAP_COST)
		plot.trapCount += 1

		-- CORRECTION : les 2 pièges d'un garage sont posés à des positions
		-- différentes (avant ils s'empilaient au même endroit).
		local trapOffsets = { Vector3.new(-10, 0.3, 10), Vector3.new(10, 0.3, 10) }
		local trapOffset = trapOffsets[plot.trapCount] or Vector3.new(0, 0.3, 10)
		local facing = plot.facing
		local trap = buildPart({
			Name = "Piege",
			Size = Vector3.new(10, 0.25, 2),
			Position = plot.center + Vector3.new(trapOffset.X, trapOffset.Y, facing * trapOffset.Z),
			Color = Color3.fromRGB(180, 40, 40),
			Material = Enum.Material.DiamondPlate,
			CanCollide = false,
		})
		trap.Parent = trapsFolder
		trap:SetAttribute("PlotOwnerId", player.UserId)
		makeBillboard(trap, "⚠️ Piège", 2, Color3.fromRGB(255, 120, 120), 15)
		notify(player, "⚠️ Piège posé devant ton garage (" .. plot.trapCount .. "/" .. TRAPS_PER_PLOT .. ") ! Les voleurs vont souffrir.")
		syncPlayer(player)
	end)
end

local function findOwnedWreckNear(userId, position, radius)
	for _, car in carsFolder:GetChildren() do
		if car:GetAttribute("OwnerUserId") == userId and car:GetAttribute("Wrecked") and car.PrimaryPart then
			if (car.PrimaryPart.Position - position).Magnitude <= radius then
				return car
			end
		end
	end
	return nil
end

local function findOwnedWreckAnywhere(userId)
	for _, car in carsFolder:GetChildren() do
		if car:GetAttribute("OwnerUserId") == userId and car:GetAttribute("Wrecked") then
			return car
		end
	end
	return nil
end

local function buildMechanic()
	-- CORRECTION anti-doublons : les parts du mécano ne sont recréées que si besoin.
	if not workspace:FindFirstChild("PadMecano") then
		local pad = buildPart({
			Name = "PadMecano",
			Size = Vector3.new(30, 0.2, 24),
			Position = MECANO_CENTER + Vector3.new(0, 0.1, 0),
			Color = Color3.fromRGB(240, 170, 60),
			Material = Enum.Material.Concrete,
		})
		pad.Parent = workspace

		local garage = buildPart({
			Name = "AtelierMecano",
			Size = Vector3.new(24, 9, 6),
			Position = MECANO_CENTER + Vector3.new(0, 4.5, -12),
			Color = Color3.fromRGB(60, 70, 90),
			Material = Enum.Material.Metal,
		})
		garage.Parent = workspace

		local sign = buildPart({
			Name = "PanneauMecano",
			Size = Vector3.new(14, 4, 1),
			Position = MECANO_CENTER + Vector3.new(0, 11, -12),
			Color = Color3.fromRGB(240, 170, 60),
		})
		sign.Parent = workspace
		makeBillboard(sign, "🔧 MÉCANO", 4, Color3.fromRGB(255, 220, 120), 26)
	end

	makePedestal(Vector3.new(MECANO_CENTER.X - 7, 0, MECANO_CENTER.Z + 6), "🔧 Réparer l'épave", "Réparer", "Mécano", Color3.fromRGB(240, 170, 60), function(player)
		local data = playerData[player]
		if not data then
			return
		end
		local wreck = findOwnedWreckNear(player.UserId, MECANO_CENTER, 25)
		if not wreck then
			notify(player, "❌ Aucune de tes épaves n'est ici ! Amène-la (pousse-la ou appelle la dépanneuse).")
			return
		end
		local rarity = wreck:GetAttribute("Rarity")
		local cost = REPAIR_COST[rarity] or 200
		if data.coins < cost then
			notify(player, "❌ Réparation : " .. cost .. " pièces. Il t'en manque " .. (cost - math.floor(data.coins)) .. ".")
			return
		end
		addCoins(player, data, -cost)
		repairCar(wreck)
		syncPlayer(player)
	end)

	makePedestal(Vector3.new(MECANO_CENTER.X + 7, 0, MECANO_CENTER.Z + 6), "🚛 Dépanneuse\n" .. TOW_PARTS_COST .. " 🔧", "Appeler", "Dépanneuse", Color3.fromRGB(220, 80, 80), function(player)
		local data = playerData[player]
		if not data then
			return
		end
		local wreck = findOwnedWreckAnywhere(player.UserId)
		if not wreck then
			notify(player, "❌ Tu n'as aucune épave à dépanner !")
			return
		end
		if (data.parts or 0) < TOW_PARTS_COST then
			notify(player, "❌ Il te faut " .. TOW_PARTS_COST .. " pièces mécaniques 🔧 (trouve des coffres cachés sur la carte !).")
			return
		end
		data.parts -= TOW_PARTS_COST
		local chassis = wreck.PrimaryPart
		if chassis then
			wreck:PivotTo(CFrame.new(MECANO_CENTER + Vector3.new(RNG:NextNumber(-6, 6), 1.1, 8)) * CFrame.Angles(0, 0, 0))
			chassis.Anchored = true
		end
		notify(player, "🚛 La dépanneuse a ramené ton épave au mécano ! Paie la réparation sur le socle jaune.")
		syncPlayer(player)
	end)
end

local function spawnChest()
	local pos
	for _ = 1, 20 do
		local x = RNG:NextNumber(-380, 380)
		local z = RNG:NextNumber(-380, 380)
		if math.abs(z) > 30 or math.abs(x) > 420 then
			pos = Vector3.new(x, 0, z)
			break
		end
	end
	if not pos then
		return
	end

	for _, plot in plots do
		local delta = pos - plot.center
		if math.abs(delta.X) <= PLOT_HALF_X + 6 and math.abs(delta.Z) <= PLOT_HALF_Z + 6 then
			return
		end
	end

	local chest = buildPart({
		Name = "Coffre",
		Size = Vector3.new(3, 2, 3),
		Position = pos + Vector3.new(0, 1, 0),
		Color = Color3.fromRGB(255, 200, 60),
		Material = Enum.Material.Metal,
	})
	chest.Parent = chestsFolder
	makeBillboard(chest, "🎁 Coffre mystère", 3, Color3.fromRGB(255, 220, 120), 18)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Ouvrir"
	prompt.ObjectText = "Coffre mystère"
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = chest
	prompt.Triggered:Connect(function(player)
		local data = playerData[player]
		if not data then
			return
		end
		local coins = RNG:NextInteger(50, 200)
		local parts = RNG:NextInteger(1, 2)
		addCoins(player, data, coins)
		data.parts = (data.parts or 0) + parts
		notify(player, "🎁 Coffre ouvert : +" .. coins .. " pièces et " .. parts .. " pièce(s) mécanique(s) 🔧 !")
		syncPlayer(player)
		chest:Destroy()
		task.delay(CHEST_RESPAWN_SECONDS, function()
			if #chestsFolder:GetChildren() < CHEST_MAX then
				spawnChest()
			end
		end)
	end)
end

task.spawn(function()
	task.wait(5)
	while true do
		if #chestsFolder:GetChildren() < CHEST_MAX then
			spawnChest()
		end
		task.wait(CHEST_RESPAWN_SECONDS)
	end
end)

local function loadPlayerData(player)
	local data = {
		name = player.Name,
		coins = 0,
		speedLevel = 0,
		plotIndex = nil,
		shieldUntil = 0,
		shieldCooldownUntil = 0,
		parts = 0,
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
			if type(saved.parts) == "number" then
				data.parts = math.max(math.floor(saved.parts), 0)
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
		parts = data.parts or 0,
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

	-- CORRECTION : les pièges du joueur qui part sont supprimés, sinon ils
	-- continuaient à ralentir le NOUVEAU propriétaire de son garage.
	for _, trap in trapsFolder:GetChildren() do
		if trap:GetAttribute("PlotOwnerId") == player.UserId then
			trap:Destroy()
		end
	end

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
			plot.trapCount = 0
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
buildMechanic()
for _, plot in plots do
	buildPlotStands(plot)
end

-- Ambiance : éclairage un peu plus sombre, adapté au thème "bandit"
-- (le lieu n'embarque pas de Lighting, on le règle donc au lancement).
Lighting.Brightness = 2
Lighting.Ambient = Color3.fromRGB(89, 89, 102)
Lighting.OutdoorAmbient = Color3.fromRGB(120, 120, 132)
