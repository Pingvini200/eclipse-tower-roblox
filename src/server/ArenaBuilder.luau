--!strict
-- Procedural 3D Eclipse Arena + Multi-Part Boss Rig that visually breaks Legs/Arms in real time
local Workspace = game:GetService("Workspace")
local Debris = game:GetService("Debris")

local ArenaBuilder = {}

local ARENA_ORIGIN = Vector3.new(0, 12, 0)
local arenaFolder: Folder? = nil
local bossModel: Model? = nil

local function makePart(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Anchored: boolean?,
	CanCollide: boolean?,
	Transparency: number?,
	Shape: Enum.PartType?,
	Parent: Instance,
}): Part
	local p = Instance.new("Part")
	p.Name = props.Name
	p.Size = props.Size
	p.CFrame = props.CFrame
	p.Color = props.Color
	p.Material = props.Material or Enum.Material.SmoothPlastic
	p.Anchored = if props.Anchored ~= nil then props.Anchored else true
	p.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	p.Transparency = props.Transparency or 0
	if props.Shape then
		p.Shape = props.Shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = props.Parent
	return p
end

function ArenaBuilder.Init()
	local existing = Workspace:FindFirstChild("EclipseArena")
	if existing then
		existing:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = "EclipseArena"
	folder.Parent = Workspace
	arenaFolder = folder

	-- Main circular obsidian arena floor
	makePart({
		Name = "ArenaFloor",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(2, 76, 76),
		CFrame = CFrame.new(ARENA_ORIGIN) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(22, 24, 34),
		Material = Enum.Material.Slate,
		Parent = folder,
	})

	-- Glowing inner ring
	makePart({
		Name = "EclipseRing",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(2.15, 52, 52),
		CFrame = CFrame.new(ARENA_ORIGIN) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(79, 70, 229),
		Material = Enum.Material.Neon,
		Transparency = 0.65,
		CanCollide = false,
		Parent = folder,
	})

	-- 6 Atmospheric Pillars around the perimeter
	for i = 1, 6 do
		local angle = math.rad((i - 1) * 60 + 30)
		local pos = ARENA_ORIGIN + Vector3.new(math.cos(angle) * 34, 11, math.sin(angle) * 34)
		makePart({
			Name = "Pillar_" .. tostring(i),
			Size = Vector3.new(4, 22, 4),
			CFrame = CFrame.new(pos),
			Color = Color3.fromRGB(32, 34, 48),
			Material = Enum.Material.Cobblestone,
			Parent = folder,
		})
		local crystal = makePart({
			Name = "Crystal_" .. tostring(i),
			Size = Vector3.new(2.2, 3.6, 2.2),
			CFrame = CFrame.new(pos + Vector3.new(0, 13.5, 0)) * CFrame.Angles(0, angle, math.rad(15)),
			Color = Color3.fromRGB(168, 85, 247),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = folder,
		})
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(168, 85, 247)
		light.Range = 28
		light.Brightness = 1.6
		light.Parent = crystal
	end

	-- SpawnLocation on hero side
	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "ArenaSpawn"
	spawnLoc.Size = Vector3.new(12, 1, 8)
	spawnLoc.CFrame = CFrame.new(ARENA_ORIGIN + Vector3.new(0, 1.5, 18))
	spawnLoc.Anchored = true
	spawnLoc.Transparency = 0.75
	spawnLoc.Color = Color3.fromRGB(59, 130, 246)
	spawnLoc.Parent = folder
end

-- Place party players neatly on the Hero line facing the Boss
function ArenaBuilder.PositionParty(players: { Player })
	for i, plr in ipairs(players) do
		local char = plr.Character
		if char then
			local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp then
				local offsetX = (i - (#players + 1) / 2) * 5.5
				local heroPos = ARENA_ORIGIN + Vector3.new(offsetX, 4.5, 15)
				local lookAt = ARENA_ORIGIN + Vector3.new(0, 4.5, -14)
				hrp.CFrame = CFrame.lookAt(heroPos, lookAt)
			end
		end
	end
end

function ArenaBuilder.ClearBoss()
	if bossModel then
		bossModel:Destroy()
		bossModel = nil
	end
end

-- Spawn a stylized multi-part 3D Boss with tagged Legs / Arms / Core
function ArenaBuilder.SpawnBoss(name: string, color: Color3, isBoss: boolean)
	ArenaBuilder.ClearBoss()
	if not arenaFolder then
		ArenaBuilder.Init()
	end

	local model = Instance.new("Model")
	model.Name = "ActiveBoss"
	model.Parent = arenaFolder
	bossModel = model

	local scale = isBoss and 1.35 or 1.0
	local basePos = ARENA_ORIGIN + Vector3.new(0, 1.2, -14)

	-- Legs Group
	local legsFolder = Instance.new("Folder")
	legsFolder.Name = "Part_legs"
	legsFolder.Parent = model
	makePart({
		Name = "LeftLeg",
		Size = Vector3.new(2.2, 6.5, 2.2) * scale,
		CFrame = CFrame.new(basePos + Vector3.new(-2.2 * scale, 3.25 * scale, 0)),
		Color = Color3.fromRGB(45, 48, 62),
		Material = Enum.Material.Metal,
		Parent = legsFolder,
	})
	makePart({
		Name = "RightLeg",
		Size = Vector3.new(2.2, 6.5, 2.2) * scale,
		CFrame = CFrame.new(basePos + Vector3.new(2.2 * scale, 3.25 * scale, 0)),
		Color = Color3.fromRGB(45, 48, 62),
		Material = Enum.Material.Metal,
		Parent = legsFolder,
	})

	-- Core / Torso + Glowing Head
	local coreFolder = Instance.new("Folder")
	coreFolder.Name = "Part_core"
	coreFolder.Parent = model
	local torso = makePart({
		Name = "Torso",
		Size = Vector3.new(6.2, 6.8, 3.6) * scale,
		CFrame = CFrame.new(basePos + Vector3.new(0, 9.6 * scale, 0)),
		Color = Color3.fromRGB(30, 32, 45),
		Material = Enum.Material.Granite,
		Parent = coreFolder,
	})
	local coreOrb = makePart({
		Name = "CoreOrb",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(3.2, 3.2, 3.2) * scale,
		CFrame = CFrame.new(basePos + Vector3.new(0, 10.2 * scale, 1.5 * scale)),
		Color = color,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = coreFolder,
	})
	makePart({
		Name = "CrownHead",
		Size = Vector3.new(3.8, 3.8, 3.8) * scale,
		CFrame = CFrame.new(basePos + Vector3.new(0, 15.2 * scale, 0)),
		Color = color,
		Material = Enum.Material.Neon,
		Parent = coreFolder,
	})

	-- Arms / Weapon Group
	local armsFolder = Instance.new("Folder")
	armsFolder.Name = "Part_arms"
	armsFolder.Parent = model
	makePart({
		Name = "LeftArm",
		Size = Vector3.new(2.2, 7.2, 2.2) * scale,
		CFrame = CFrame.new(basePos + Vector3.new(-4.8 * scale, 9.5 * scale, 0.8 * scale)) * CFrame.Angles(math.rad(-20), 0, math.rad(12)),
		Color = color,
		Material = Enum.Material.Glass,
		Parent = armsFolder,
	})
	makePart({
		Name = "RightWeaponArm",
		Size = Vector3.new(2.2, 8.8, 2.2) * scale,
		CFrame = CFrame.new(basePos + Vector3.new(4.8 * scale, 9.5 * scale, 1.4 * scale)) * CFrame.Angles(math.rad(-35), 0, math.rad(-14)),
		Color = color,
		Material = Enum.Material.Neon,
		Parent = armsFolder,
	})

	model.PrimaryPart = torso

	-- Floating 3D Boss Nameplate
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(260, 44)
	bb.StudsOffset = Vector3.new(0, 7.5 * scale, 0)
	bb.AlwaysOnTop = true
	bb.Parent = coreOrb

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = name
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.TextStrokeTransparency = 0.2
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.Parent = bb
end

-- Visually shatter a broken part ("legs" | "arms" | "core")
function ArenaBuilder.BreakPartVisual(partId: string)
	if not bossModel then
		return
	end
	local group = bossModel:FindFirstChild("Part_" .. partId)
	if not group then
		return
	end
	for _, child in ipairs(group:GetChildren()) do
		if child:IsA("BasePart") then
			child.Transparency = 0.82
			child.Color = Color3.fromRGB(70, 70, 80)
			child.Material = Enum.Material.ForceField

			local exp = Instance.new("ParticleEmitter")
			exp.Color = ColorSequence.new(Color3.fromRGB(250, 204, 21), Color3.fromRGB(239, 68, 68))
			exp.Rate = 0
			exp.Speed = NumberRange.new(12, 26)
			exp.Lifetime = NumberRange.new(0.4, 0.75)
			exp.Parent = child
			exp:Emit(22)
			Debris:AddItem(exp, 1.2)
		end
	end
end

function ArenaBuilder.GetBattleCameraCFrames(): (CFrame, CFrame)
	local camPos = ARENA_ORIGIN + Vector3.new(16, 15, 26)
	local lookAt = ARENA_ORIGIN + Vector3.new(0, 7, -6)
	return CFrame.lookAt(camPos, lookAt), CFrame.new(lookAt)
end

return ArenaBuilder
