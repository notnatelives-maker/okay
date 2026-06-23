local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local WALK_SPEED = 10
local SPRINT_SPEED = 18
local CROUCH_SPEED = 5

local NORMAL_FOV = 70
local SPRINT_FOV = 80
local FOV_SMOOTHNESS = 10

local FIRST_PERSON_DISTANCE = 0.5
local THIRD_PERSON_DISTANCE = 10
local ZOOM_TIME = 0.45

local CROUCH_CAMERA_DROP = -1.35
local CROUCH_SMOOTHNESS = 12

local WALK_BOB_SPEED = 8
local SPRINT_BOB_SPEED = 13
local CROUCH_BOB_SPEED = 5

local WALK_BOB_AMOUNT = Vector3.new(0.055, 0.08, 0)
local SPRINT_BOB_AMOUNT = Vector3.new(0.09, 0.14, 0)
local CROUCH_BOB_AMOUNT = Vector3.new(0.03, 0.04, 0)

local WALK_TILT = math.rad(0.45)
local SPRINT_TILT = math.rad(0.85)
local CROUCH_TILT = math.rad(0.25)

local LEAN_OFFSET = 0.55
local LEAN_ANGLE = math.rad(7)

local BOB_SMOOTHNESS = 14
local LEAN_SMOOTHNESS = 12
local CAMERA_HEIGHT_OFFSET = Vector3.new(0, 0.05, 0)

local humanoid
local rootPart

local sprintHeld = false
local crouchHeld = false
local leanLeftHeld = false
local leanRightHeld = false

local firstPerson = true
local zooming = false

local bobClock = 0
local bobOffset = Vector3.zero
local bobTilt = 0

local leanOffset = 0
local leanAngle = 0

local zoomTween
local zoomValue = Instance.new("NumberValue")
zoomValue.Value = FIRST_PERSON_DISTANCE

local function setZoomDistance(distance)
	player.CameraMinZoomDistance = distance
	player.CameraMaxZoomDistance = distance
end

local function applyCameraMode()
	if firstPerson and not zooming then
		player.CameraMode = Enum.CameraMode.LockFirstPerson
		setZoomDistance(FIRST_PERSON_DISTANCE)
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false
	else
		player.CameraMode = Enum.CameraMode.Classic
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
	end
end

local function canSprint()
	return humanoid
		and humanoid.Health > 0
		and not crouchHeld
		and sprintHeld
		and humanoid.MoveDirection.Magnitude > 0.05
		and humanoid.FloorMaterial ~= Enum.Material.Air
end

local function updateSpeed()
	if not humanoid then
		return
	end

	if crouchHeld then
		humanoid.WalkSpeed = CROUCH_SPEED
	elseif canSprint() then
		humanoid.WalkSpeed = SPRINT_SPEED
	else
		humanoid.WalkSpeed = WALK_SPEED
	end
end

local function tweenZoom(targetDistance)
	if zoomTween then
		zoomTween:Cancel()
	end

	zooming = true
	player.CameraMode = Enum.CameraMode.Classic

	zoomTween = TweenService:Create(
		zoomValue,
		TweenInfo.new(ZOOM_TIME, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut),
		{ Value = targetDistance }
	)

	zoomTween:Play()

	zoomTween.Completed:Once(function()
		zooming = false
		setZoomDistance(targetDistance)
		applyCameraMode()
	end)
end

local function toggleCamera()
	firstPerson = not firstPerson

	if firstPerson then
		tweenZoom(FIRST_PERSON_DISTANCE)
	else
		bobClock = 0
		bobOffset = Vector3.zero
		bobTilt = 0
		leanOffset = 0
		leanAngle = 0
		tweenZoom(THIRD_PERSON_DISTANCE)
	end
end

local function setupCharacter(character)
	humanoid = character:WaitForChild("Humanoid")
	rootPart = character:WaitForChild("HumanoidRootPart")

	sprintHeld = false
	crouchHeld = false
	leanLeftHeld = false
	leanRightHeld = false
	firstPerson = true
	zooming = false

	bobClock = 0
	bobOffset = Vector3.zero
	bobTilt = 0
	leanOffset = 0
	leanAngle = 0

	humanoid.WalkSpeed = WALK_SPEED
	humanoid.CameraOffset = Vector3.zero
	camera.FieldOfView = NORMAL_FOV

	zoomValue.Value = FIRST_PERSON_DISTANCE
	setZoomDistance(FIRST_PERSON_DISTANCE)
	applyCameraMode()
end

zoomValue:GetPropertyChangedSignal("Value"):Connect(function()
	setZoomDistance(zoomValue.Value)
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end

	if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
		sprintHeld = true
	elseif input.KeyCode == Enum.KeyCode.C then
		crouchHeld = true
		sprintHeld = false
	elseif input.KeyCode == Enum.KeyCode.F and not zooming then
		toggleCamera()
	elseif input.KeyCode == Enum.KeyCode.Q then
		leanLeftHeld = true
	elseif input.KeyCode == Enum.KeyCode.E then
		leanRightHeld = true
	end

	updateSpeed()
end)

UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
		sprintHeld = false
	elseif input.KeyCode == Enum.KeyCode.C then
		crouchHeld = false
	elseif input.KeyCode == Enum.KeyCode.Q then
		leanLeftHeld = false
	elseif input.KeyCode == Enum.KeyCode.E then
		leanRightHeld = false
	end

	updateSpeed()
end)

player.CharacterAdded:Connect(setupCharacter)

if player.Character then
	setupCharacter(player.Character)
end

RunService:BindToRenderStep("BackroomsMovementSystem", Enum.RenderPriority.Camera.Value + 1, function(deltaTime)
	camera = workspace.CurrentCamera

	if not humanoid or not rootPart or humanoid.Health <= 0 then
		return
	end

	local moving = humanoid.MoveDirection.Magnitude > 0.05
	local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
	local sprinting = canSprint()

	updateSpeed()
	applyCameraMode()

	local targetCameraOffset = crouchHeld and Vector3.new(0, CROUCH_CAMERA_DROP, 0) or Vector3.zero
	humanoid.CameraOffset = humanoid.CameraOffset:Lerp(
		targetCameraOffset,
		1 - math.exp(-CROUCH_SMOOTHNESS * deltaTime)
	)

	local targetFov = sprinting and SPRINT_FOV or NORMAL_FOV
	camera.FieldOfView += (targetFov - camera.FieldOfView) * (1 - math.exp(-FOV_SMOOTHNESS * deltaTime))

	if not firstPerson or zooming then
		return
	end

	local targetBobOffset = CAMERA_HEIGHT_OFFSET
	local targetBobTilt = 0

	if moving and grounded then
		local bobSpeed = crouchHeld and CROUCH_BOB_SPEED or sprinting and SPRINT_BOB_SPEED or WALK_BOB_SPEED
		local bobAmount = crouchHeld and CROUCH_BOB_AMOUNT or sprinting and SPRINT_BOB_AMOUNT or WALK_BOB_AMOUNT
		local tiltAmount = crouchHeld and CROUCH_TILT or sprinting and SPRINT_TILT or WALK_TILT

		bobClock += deltaTime * bobSpeed

		targetBobOffset = Vector3.new(
			math.sin(bobClock) * bobAmount.X,
			math.abs(math.cos(bobClock * 2)) * bobAmount.Y,
			-math.abs(math.sin(bobClock)) * 0.025
		) + CAMERA_HEIGHT_OFFSET

		targetBobTilt = math.sin(bobClock) * tiltAmount
	else
		bobClock = 0
	end

	local targetLeanOffset = 0
	local targetLeanAngle = 0

	if leanLeftHeld and not leanRightHeld then
		targetLeanOffset = -LEAN_OFFSET
		targetLeanAngle = LEAN_ANGLE
	elseif leanRightHeld and not leanLeftHeld then
		targetLeanOffset = LEAN_OFFSET
		targetLeanAngle = -LEAN_ANGLE
	end

	local bobAlpha = 1 - math.exp(-BOB_SMOOTHNESS * deltaTime)
	local leanAlpha = 1 - math.exp(-LEAN_SMOOTHNESS * deltaTime)

	bobOffset = bobOffset:Lerp(targetBobOffset, bobAlpha)
	bobTilt += (targetBobTilt - bobTilt) * bobAlpha

	leanOffset += (targetLeanOffset - leanOffset) * leanAlpha
	leanAngle += (targetLeanAngle - leanAngle) * leanAlpha

	camera.CFrame =
		camera.CFrame
		* CFrame.new(leanOffset, 0, 0)
		* CFrame.new(bobOffset)
		* CFrame.Angles(0, 0, bobTilt + leanAngle)
end)