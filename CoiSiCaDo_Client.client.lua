--[[
	CÒI SI CÀ ĐÒ - CLIENT
	Vị trí đặt: StarterPlayer > StarterPlayerScripts  (loại: LocalScript)
	Cần kèm Script server "CoiSiCaDo_Server" trong ServerScriptService.

	Chức năng: màn hình nhập key, menu kéo được, BAY, TÀNG HÌNH.
	Hỗ trợ máy tính và điện thoại (cảm ứng).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

---------------------------------------------------------------------
-- CẤU HÌNH
---------------------------------------------------------------------
local CONFIG = {
	KEY = "thiratdeptrai",
	TITLE = "CÒI SI CÀ ĐÒ",
	ICON = "rbxassetid://3293972833",
	FLY_MIN = 10,
	FLY_MAX = 200,
	FLY_DEFAULT = 50,
}

local BLACK = Color3.fromRGB(0, 0, 0)
local PANEL = Color3.fromRGB(22, 22, 24)
local DARK = Color3.fromRGB(34, 34, 38)
local WHITE = Color3.fromRGB(255, 255, 255)
local GRAY = Color3.fromRGB(150, 150, 158)
local GREEN = Color3.fromRGB(46, 204, 113)
local RED = Color3.fromRGB(255, 85, 85)
local TRACK_OFF = Color3.fromRGB(90, 90, 96)

local FONT = Enum.Font.SourceSans -- font này hiển thị đầy đủ dấu tiếng Việt
local FONT_BOLD = Enum.Font.SourceSansBold

---------------------------------------------------------------------
-- KIỂM TRA QUYỀN (do server quyết định)
---------------------------------------------------------------------
local function waitForPermission()
	local waited = 0
	while player:GetAttribute("CoiSiCaDoAllowed") == nil and waited < 10 do
		waited += task.wait()
	end
	return player:GetAttribute("CoiSiCaDoAllowed") == true
end

if not waitForPermission() then
	return -- không có quyền (hoặc thiếu Script server) -> không hiện menu
end

local invisRemote = ReplicatedStorage:WaitForChild("CoiSiCaDoInvisible", 10)
if not invisRemote then
	warn("[CoiSiCaDo] Không tìm thấy RemoteEvent; tàng hình sẽ không hoạt động.")
end

---------------------------------------------------------------------
-- TIỆN ÍCH GIAO DIỆN
---------------------------------------------------------------------
local function create(className, props, children)
	local inst = Instance.new(className)
	for k, v in pairs(props) do
		if k ~= "Parent" then
			inst[k] = v
		end
	end
	if children then
		for _, c in ipairs(children) do
			c.Parent = inst
		end
	end
	if props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

local function corner(parent, radius)
	return create("UICorner", { CornerRadius = radius, Parent = parent })
end

local function label(parent, props)
	local base = {
		BackgroundTransparency = 1,
		Font = FONT_BOLD,
		TextColor3 = WHITE,
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = parent,
	}
	for k, v in pairs(props) do
		base[k] = v
	end
	return create("TextLabel", base)
end

-- Viền cầu vồng chuyển động ---------------------------------------
local RAINBOW do
	local points = {}
	for i = 0, 6 do
		table.insert(points, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6, 1, 1)))
	end
	RAINBOW = ColorSequence.new(points)
end

local rainbowGradients = {}

local function addRainbow(guiObject, thickness)
	local stroke = create("UIStroke", {
		Thickness = thickness or 2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = WHITE,
		Parent = guiObject,
	})
	local gradient = create("UIGradient", { Color = RAINBOW, Parent = stroke })
	table.insert(rainbowGradients, gradient)
	return stroke
end

RunService.RenderStepped:Connect(function()
	local rotation = (os.clock() * 90) % 360
	for i = #rainbowGradients, 1, -1 do
		local g = rainbowGradients[i]
		if g:IsDescendantOf(game) then
			g.Rotation = rotation
		else
			table.remove(rainbowGradients, i)
		end
	end
end)

-- Giữ UI không bị kéo ra khỏi màn hình ------------------------------
local function clampToScreen(target)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local vp = camera.ViewportSize
	local size = target.AbsoluteSize
	local a = target.AnchorPoint
	local p = target.Position

	local x = p.X.Scale * vp.X + p.X.Offset - a.X * size.X
	local y = p.Y.Scale * vp.Y + p.Y.Offset - a.Y * size.Y
	local minVisible = 50

	local cx = math.clamp(x, minVisible - size.X, vp.X - minVisible)
	local cy = math.clamp(y, 0, vp.Y - minVisible)
	target.Position = UDim2.new(p.X.Scale, p.X.Offset + (cx - x), p.Y.Scale, p.Y.Offset + (cy - y))
end

-- Kéo thả (chuột + cảm ứng). opts: lockX, lockY, onTap -------------------
local function makeDraggable(handle, target, opts)
	opts = opts or {}
	local dragging, moved = false, false
	local startPointer, startPos, activeInput

	handle.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then
			return
		end
		dragging, moved = true, false
		activeInput = input
		startPointer = Vector2.new(input.Position.X, input.Position.Y)
		startPos = target.Position

		input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End and activeInput == input then
				dragging = false
				activeInput = nil
				if not moved and opts.onTap then
					opts.onTap()
				end
			end
		end)
	end)

	UserInputService.InputChanged:Connect(function(input)
		if not dragging then
			return
		end
		local isMouseMove = input.UserInputType == Enum.UserInputType.MouseMovement
			and activeInput ~= nil
			and activeInput.UserInputType == Enum.UserInputType.MouseButton1
		if not (isMouseMove or input == activeInput) then
			return
		end

		local delta = Vector2.new(input.Position.X, input.Position.Y) - startPointer
		if not moved and delta.Magnitude < 6 then
			return -- vùng chết nhỏ để phân biệt "chạm" và "kéo"
		end
		moved = true

		local dx = opts.lockX and 0 or delta.X
		local dy = opts.lockY and 0 or delta.Y
		target.Position = UDim2.new(
			startPos.X.Scale, startPos.X.Offset + dx,
			startPos.Y.Scale, startPos.Y.Offset + dy
		)
		clampToScreen(target)
	end)
end

---------------------------------------------------------------------
-- TOGGLE SWITCH CHUẨN (một cục tròn duy nhất, trượt bằng TweenService)
--   OFF: cục tròn bên trái, thanh xám
--   ON : cục tròn bên phải, thanh xanh lá
---------------------------------------------------------------------
local TOGGLE_TWEEN = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function createToggle(parent, initial, onChanged)
	local track = create("TextButton", {
		Name = "Toggle",
		Size = UDim2.fromOffset(52, 26),
		BackgroundColor3 = initial and GREEN or TRACK_OFF,
		Text = "",
		AutoButtonColor = false,
		Parent = parent,
	})
	corner(track, UDim.new(1, 0))

	local knob = create("Frame", {
		Name = "Knob",
		Size = UDim2.fromOffset(20, 20),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = initial and UDim2.new(1, -23, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
		BackgroundColor3 = WHITE,
		Parent = track,
	})
	corner(knob, UDim.new(1, 0))

	local state = initial

	local function render(animate)
		local pos = state and UDim2.new(1, -23, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
		local col = state and GREEN or TRACK_OFF
		if animate then
			TweenService:Create(knob, TOGGLE_TWEEN, { Position = pos }):Play()
			TweenService:Create(track, TOGGLE_TWEEN, { BackgroundColor3 = col }):Play()
		else
			knob.Position = pos
			track.BackgroundColor3 = col
		end
	end

	-- Activated hoạt động cho cả chuột lẫn chạm trên iPhone
	track.Activated:Connect(function()
		state = not state
		render(true)
		onChanged(state)
	end)

	return {
		Instance = track,
		Get = function()
			return state
		end,
	}
end

---------------------------------------------------------------------
-- THANH TỐC ĐỘ (đường đen, nút kéo trắng)
---------------------------------------------------------------------
local function createSlider(parent, yOffset, min, max, initial, onChanged, onDragState)
	local hit = create("TextButton", {
		Name = "Slider",
		Size = UDim2.new(1, -24, 0, 30),
		Position = UDim2.new(0, 12, 0, yOffset),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Parent = parent,
	})

	local track = create("Frame", {
		Size = UDim2.new(1, 0, 0, 6),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		BackgroundColor3 = BLACK,
		Parent = hit,
	})
	corner(track, UDim.new(1, 0))
	create("UIStroke", { Color = Color3.fromRGB(70, 70, 76), Thickness = 1, Parent = track })

	local knob = create("Frame", {
		Size = UDim2.fromOffset(20, 20),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new((initial - min) / (max - min), 0, 0.5, 0),
		BackgroundColor3 = WHITE,
		ZIndex = 2,
		Parent = hit,
	})
	corner(knob, UDim.new(1, 0))

	local value = initial
	local dragging, activeInput = false, nil

	local function updateFromX(x)
		local ratio = math.clamp((x - hit.AbsolutePosition.X) / math.max(hit.AbsoluteSize.X, 1), 0, 1)
		knob.Position = UDim2.new(ratio, 0, 0.5, 0)
		local newValue = math.floor(min + ratio * (max - min) + 0.5)
		if newValue ~= value then
			value = newValue
			onChanged(value)
		end
	end

	hit.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then
			return
		end
		dragging, activeInput = true, input
		if onDragState then
			onDragState(true)
		end
		updateFromX(input.Position.X)

		input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End and activeInput == input then
				dragging, activeInput = false, nil
				if onDragState then
					onDragState(false)
				end
			end
		end)
	end)

	UserInputService.InputChanged:Connect(function(input)
		if not dragging then
			return
		end
		local isMouseMove = input.UserInputType == Enum.UserInputType.MouseMovement
			and activeInput ~= nil
			and activeInput.UserInputType == Enum.UserInputType.MouseButton1
		if isMouseMove or input == activeInput then
			updateFromX(input.Position.X)
		end
	end)

	return hit
end

---------------------------------------------------------------------
-- BAY
---------------------------------------------------------------------
local flyOn = false
local flySpeed = CONFIG.FLY_DEFAULT

local keyUp, keyDown, btnUp, btnDown = false, false, false, false
local flyConn, flyVelocity, flyAttachment, flyAlign

local function stopFly()
	if flyConn then
		flyConn:Disconnect()
		flyConn = nil
	end
	for _, obj in ipairs({ flyVelocity, flyAlign, flyAttachment }) do
		if obj then
			obj:Destroy()
		end
	end
	flyVelocity, flyAlign, flyAttachment = nil, nil, nil

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.PlatformStand = false
	end
end

local function startFly()
	stopFly()

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (humanoid and root) or humanoid.Health <= 0 then
		return
	end

	humanoid.PlatformStand = true -- tắt điều khiển đi bộ để không "đấu" với vận tốc bay

	flyAttachment = create("Attachment", { Name = "CSCD_FlyAttachment", Parent = root })

	flyVelocity = create("LinearVelocity", {
		Name = "CSCD_FlyVelocity",
		Attachment0 = flyAttachment,
		RelativeTo = Enum.ActuatorRelativeTo.World,
		VelocityConstraintMode = Enum.VelocityConstraintMode.Vector,
		MaxForce = math.huge,
		VectorVelocity = Vector3.zero,
		Parent = root,
	})

	flyAlign = create("AlignOrientation", {
		Name = "CSCD_FlyAlign",
		Mode = Enum.OrientationAlignmentMode.OneAttachment,
		Attachment0 = flyAttachment,
		RigidityEnabled = true,
		CFrame = root.CFrame.Rotation,
		Parent = root,
	})

	flyConn = RunService.Heartbeat:Connect(function()
		if not root.Parent or humanoid.Health <= 0 then
			stopFly()
			return
		end

		-- MoveDirection: bàn phím WASD hoặc cần cảm ứng trên điện thoại
		local vertical = ((keyUp or btnUp) and 1 or 0) - ((keyDown or btnDown) and 1 or 0)
		flyVelocity.VectorVelocity = (humanoid.MoveDirection + Vector3.new(0, vertical, 0)) * flySpeed

		-- Giữ nhân vật đứng thẳng và quay theo hướng camera
		local camera = workspace.CurrentCamera
		if camera then
			local look = camera.CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			if flat.Magnitude > 0.01 then
				flyAlign.CFrame = CFrame.lookAt(Vector3.zero, flat.Unit)
			end
		end
	end)
end

---------------------------------------------------------------------
-- TÀNG HÌNH (xử lý thật ở server)
---------------------------------------------------------------------
local invisOn = false

local function sendInvisible(on)
	if invisRemote then
		invisRemote:FireServer(on)
	end
end

---------------------------------------------------------------------
-- GUI GỐC
---------------------------------------------------------------------
local oldGui = playerGui:FindFirstChild("CoiSiCaDoGui")
if oldGui then
	oldGui:Destroy()
end

local gui = create("ScreenGui", {
	Name = "CoiSiCaDoGui",
	ResetOnSpawn = false, -- không mất menu khi hồi sinh
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 100,
	Parent = playerGui,
})

---------------------------------------------------------------------
-- NÚT LÊN / XUỐNG KHI BAY (chỉ hiện trên thiết bị cảm ứng)
---------------------------------------------------------------------
local flyPad = create("Frame", {
	Name = "FlyPad",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -16, 0.5, 0),
	Size = UDim2.fromOffset(56, 124),
	BackgroundTransparency = 1,
	Visible = false,
	Parent = gui,
})

local function holdButton(btn, setter)
	btn.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1 then
			setter(true)
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					setter(false)
				end
			end)
		end
	end)
end

local function padButton(text, y, setter)
	local b = create("TextButton", {
		Size = UDim2.fromOffset(56, 56),
		Position = UDim2.fromOffset(0, y),
		BackgroundColor3 = BLACK,
		BackgroundTransparency = 0.15,
		Text = text,
		Font = FONT_BOLD,
		TextSize = 26,
		TextColor3 = WHITE,
		AutoButtonColor = true,
		Parent = flyPad,
	})
	corner(b, UDim.new(1, 0))
	addRainbow(b, 2)
	holdButton(b, setter)
end

padButton("▲", 0, function(v) btnUp = v end)
padButton("▼", 68, function(v) btnDown = v end)

local function setFly(on)
	flyOn = on
	if on then
		startFly()
	else
		stopFly()
		btnUp, btnDown = false, false
	end
	flyPad.Visible = on and UserInputService.TouchEnabled
end

-- Phím tắt khi bay trên máy tính: Space/E = lên, Shift/Q = xuống
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	local k = input.KeyCode
	if k == Enum.KeyCode.Space or k == Enum.KeyCode.E then
		keyUp = true
	elseif k == Enum.KeyCode.LeftShift or k == Enum.KeyCode.Q then
		keyDown = true
	end
end)

UserInputService.InputEnded:Connect(function(input)
	local k = input.KeyCode
	if k == Enum.KeyCode.Space or k == Enum.KeyCode.E then
		keyUp = false
	elseif k == Enum.KeyCode.LeftShift or k == Enum.KeyCode.Q then
		keyDown = false
	end
end)

-- Hồi sinh: dựng lại BAY, gửi lại TÀNG HÌNH nếu công tắc còn bật
player.CharacterAdded:Connect(function(character)
	keyUp, keyDown, btnUp, btnDown = false, false, false, false
	character:WaitForChild("Humanoid")
	character:WaitForChild("HumanoidRootPart")

	if flyOn then
		startFly()
	end
	if invisOn then
		task.wait(0.5) -- chờ server tạo xong nhân vật/phụ kiện
		if invisOn then
			sendInvisible(true)
		end
	end
end)

---------------------------------------------------------------------
-- MENU CHÍNH
---------------------------------------------------------------------
local function buildMain()
	local menu = create("Frame", {
		Name = "Menu",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0.95, 0, 0, 300),
		BackgroundColor3 = BLACK,
		Parent = gui,
	})
	corner(menu, UDim.new(0, 14))
	addRainbow(menu, 2.5)
	create("UISizeConstraint", { MinSize = Vector2.new(300, 300), MaxSize = Vector2.new(470, 300), Parent = menu })

	-- Nút tròn mở lại menu (mép trái, kéo lên xuống) -----------------
	local reopen = create("ImageButton", {
		Name = "ReopenButton",
		Size = UDim2.fromOffset(52, 52),
		Position = UDim2.new(0, 8, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0),
		BackgroundColor3 = BLACK,
		Image = CONFIG.ICON,
		ScaleType = Enum.ScaleType.Crop,
		AutoButtonColor = false,
		Visible = false,
		Parent = gui,
	})
	corner(reopen, UDim.new(1, 0))
	addRainbow(reopen, 2)

	local function openMenu()
		reopen.Visible = false
		menu.Visible = true
	end

	local function closeMenu()
		menu.Visible = false
		reopen.Visible = true
		clampToScreen(reopen)
	end

	-- Đặt vị trí Y tuyệt đối để kéo/clamp chính xác
	task.defer(function()
		local camera = workspace.CurrentCamera
		local vp = camera and camera.ViewportSize or Vector2.new(800, 400)
		reopen.Position = UDim2.fromOffset(8, vp.Y / 2 - 26)
	end)

	makeDraggable(reopen, reopen, { lockX = true, onTap = openMenu })

	-- Thanh tiêu đề ------------------------------------------------
	local header = create("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundTransparency = 1,
		Active = true,
		Parent = menu,
	})

	label(header, {
		Text = CONFIG.TITLE,
		Position = UDim2.fromOffset(14, 0),
		Size = UDim2.new(1, -110, 1, 0),
		TextSize = 22,
	})

	-- Vùng kéo menu (phía trên bên phải)
	local dragZone = create("Frame", {
		Name = "DragZone",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -46, 0, 5),
		Size = UDim2.fromOffset(34, 30),
		BackgroundColor3 = DARK,
		Active = true,
		Parent = header,
	})
	corner(dragZone, UDim.new(0, 8))
	for row = 0, 2 do
		for col = 0, 1 do
			local dot = create("Frame", {
				Size = UDim2.fromOffset(4, 4),
				Position = UDim2.fromOffset(9 + col * 10, 7 + row * 7),
				BackgroundColor3 = GRAY,
				Parent = dragZone,
			})
			corner(dot, UDim.new(1, 0))
		end
	end

	-- Nút dấu trừ: ẩn menu
	local minus = create("TextButton", {
		Name = "Minus",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 5),
		Size = UDim2.fromOffset(30, 30),
		BackgroundColor3 = DARK,
		Text = "-",
		Font = FONT_BOLD,
		TextSize = 28,
		TextColor3 = WHITE,
		AutoButtonColor = true,
		Parent = header,
	})
	corner(minus, UDim.new(0, 8))
	minus.Activated:Connect(closeMenu)

	makeDraggable(header, menu)
	makeDraggable(dragZone, menu)

	-- Thanh danh mục bên trái ---------------------------------------
	local sidebar = create("Frame", {
		Name = "Sidebar",
		Position = UDim2.fromOffset(10, 48),
		Size = UDim2.new(0, 104, 1, -58),
		BackgroundTransparency = 1,
		Parent = menu,
	})
	create("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = sidebar })

	local content = create("Frame", {
		Name = "Content",
		Position = UDim2.fromOffset(122, 48),
		Size = UDim2.new(1, -132, 1, -58),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Parent = menu,
	})

	local pages, tabButtons = {}, {}

	local function selectTab(name)
		for n, page in pairs(pages) do
			page.Visible = (n == name)
		end
		for n, btn in pairs(tabButtons) do
			local active = (n == name)
			TweenService:Create(btn, TweenInfo.new(0.15), {
				BackgroundColor3 = active and WHITE or DARK,
				TextColor3 = active and BLACK or WHITE,
			}):Play()
		end
	end

	local function addTab(name, order)
		local btn = create("TextButton", {
			Name = name,
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, 40),
			BackgroundColor3 = DARK,
			Text = name,
			Font = FONT_BOLD,
			TextSize = 16,
			TextColor3 = WHITE,
			AutoButtonColor = false,
			Parent = sidebar,
		})
		corner(btn, UDim.new(0, 8))
		btn.Activated:Connect(function()
			selectTab(name)
		end)
		tabButtons[name] = btn
	end

	addTab("GIỚI THIỆU", 1)
	addTab("CHỨC NĂNG", 2)

	-- Trang GIỚI THIỆU ------------------------------------------------
	local intro = create("Frame", {
		Name = "IntroPage",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = PANEL,
		Visible = false,
		Parent = content,
	})
	corner(intro, UDim.new(0, 10))
	label(intro, {
		Text = "Người phát hành: Thideptrai boisicado",
		Position = UDim2.fromOffset(14, 0),
		Size = UDim2.new(1, -28, 1, 0),
		TextWrapped = true,
		TextSize = 20,
	})
	pages["GIỚI THIỆU"] = intro

	-- Trang CHỨC NĂNG -------------------------------------------------
	local funcs = create("ScrollingFrame", {
		Name = "FunctionsPage",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = GRAY,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Visible = false,
		Parent = content,
	})
	create("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = funcs })
	create("UIPadding", { PaddingRight = UDim.new(0, 6), Parent = funcs })
	pages["CHỨC NĂNG"] = funcs

	local function group(height, order)
		local g = create("Frame", {
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, height),
			BackgroundColor3 = PANEL,
			ClipsDescendants = true,
			Parent = funcs,
		})
		corner(g, UDim.new(0, 10))
		create("UIStroke", { Color = Color3.fromRGB(50, 50, 56), Thickness = 1, Parent = g })
		return g
	end

	local function toggleAt(parent, y, initial, cb)
		local t = createToggle(parent, initial, cb)
		t.Instance.AnchorPoint = Vector2.new(1, 0)
		t.Instance.Position = UDim2.new(1, -12, 0, y)
		t.Instance.ZIndex = 3
		return t
	end

	-- Nhóm 1: BAY
	local flyGroup = group(112, 1)

	label(flyGroup, {
		Text = "BAY",
		Position = UDim2.fromOffset(12, 10),
		Size = UDim2.new(0.5, 0, 0, 26),
		TextSize = 20,
	})
	toggleAt(flyGroup, 10, false, setFly)

	label(flyGroup, {
		Text = "Tốc độ bay",
		Font = FONT,
		TextColor3 = GRAY,
		TextSize = 16,
		Position = UDim2.fromOffset(12, 50),
		Size = UDim2.new(0.6, 0, 0, 20),
	})
	local speedValue = label(flyGroup, {
		Text = tostring(CONFIG.FLY_DEFAULT),
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.new(1, -12, 0, 50),
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(60, 20),
		TextSize = 18,
	})

	createSlider(flyGroup, 74, CONFIG.FLY_MIN, CONFIG.FLY_MAX, CONFIG.FLY_DEFAULT,
		function(value)
			flySpeed = value
			speedValue.Text = tostring(value)
		end,
		function(isDragging)
			funcs.ScrollingEnabled = not isDragging -- không cuộn trang khi đang kéo thanh
		end
	)

	-- Nhóm 2: TÀNG HÌNH
	local invisGroup = group(88, 2)

	-- Lớp hiệu ứng không gian (các ngôi sao nhấp nháy) nằm phía sau chữ
	local starLayer = create("Frame", {
		Name = "StarLayer",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 1,
		Parent = invisGroup,
	})
	local rng = Random.new(1337)
	local stars = {}
	for i = 1, 14 do
		local star = create("Frame", {
			Size = UDim2.fromOffset(3, 3),
			Position = UDim2.fromScale(rng:NextNumber(0.02, 0.98), rng:NextNumber(0.05, 0.95)),
			BackgroundColor3 = WHITE,
			BackgroundTransparency = 1,
			ZIndex = 1,
			Parent = starLayer,
		})
		corner(star, UDim.new(1, 0))
		stars[i] = star
	end

	label(invisGroup, {
		Text = "TÀNG HÌNH",
		Position = UDim2.fromOffset(12, 10),
		Size = UDim2.new(0.6, 0, 0, 26),
		TextSize = 20,
		ZIndex = 2,
	})

	label(invisGroup, {
		Text = "Hiệu ứng",
		Font = FONT,
		TextColor3 = GRAY,
		TextSize = 16,
		Position = UDim2.fromOffset(12, 52),
		Size = UDim2.new(0.5, 0, 0, 22),
		ZIndex = 2,
	})
	local rate = label(invisGroup, {
		Text = "9999/s",
		TextColor3 = GRAY,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 52),
		Size = UDim2.fromOffset(90, 22),
		TextSize = 20,
		ZIndex = 2,
	})

	local starConn
	local function setSpace(on)
		if starConn then
			starConn:Disconnect()
			starConn = nil
		end
		TweenService:Create(rate, TweenInfo.new(0.2), { TextColor3 = on and GREEN or GRAY }):Play()
		if on then
			starConn = RunService.RenderStepped:Connect(function()
				local t = os.clock()
				for i, star in ipairs(stars) do
					star.BackgroundTransparency = 1 - 0.8 * (0.5 + 0.5 * math.sin(t * 2.2 + i * 1.7))
				end
			end)
		else
			for _, star in ipairs(stars) do
				star.BackgroundTransparency = 1
			end
		end
	end

	toggleAt(invisGroup, 10, false, function(on)
		invisOn = on
		sendInvisible(on)
		setSpace(on)
	end)

	selectTab("CHỨC NĂNG")
	return menu
end

---------------------------------------------------------------------
-- MÀN HÌNH NHẬP KEY
---------------------------------------------------------------------
local keyFrame = create("Frame", {
	Name = "KeyFrame",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.new(0.9, 0, 0, 220),
	BackgroundColor3 = BLACK,
	ClipsDescendants = true,
	Parent = gui,
})
corner(keyFrame, UDim.new(0, 14))
addRainbow(keyFrame, 2.5)
create("UISizeConstraint", { MaxSize = Vector2.new(360, 220), Parent = keyFrame })

label(keyFrame, {
	Text = CONFIG.TITLE,
	TextXAlignment = Enum.TextXAlignment.Center,
	Position = UDim2.fromOffset(0, 14),
	Size = UDim2.new(1, 0, 0, 30),
	TextSize = 26,
})
label(keyFrame, {
	Text = "Nhập key để tiếp tục",
	Font = FONT,
	TextColor3 = GRAY,
	TextSize = 16,
	TextXAlignment = Enum.TextXAlignment.Center,
	Position = UDim2.fromOffset(0, 46),
	Size = UDim2.new(1, 0, 0, 20),
})

local keyBox = create("TextBox", {
	Name = "KeyBox",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 80),
	Size = UDim2.new(1, -40, 0, 40),
	BackgroundColor3 = WHITE,
	Text = "",
	PlaceholderText = "Nhập key...",
	PlaceholderColor3 = Color3.fromRGB(140, 140, 146),
	TextColor3 = BLACK,
	Font = FONT_BOLD,
	TextSize = 20,
	ClearTextOnFocus = false,
	Parent = keyFrame,
})
corner(keyBox, UDim.new(0, 8))

local confirm = create("TextButton", {
	Name = "Confirm",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 130),
	Size = UDim2.new(1, -40, 0, 38),
	BackgroundColor3 = GREEN,
	Text = "XÁC NHẬN",
	Font = FONT_BOLD,
	TextSize = 20,
	TextColor3 = BLACK,
	AutoButtonColor = true,
	Parent = keyFrame,
})
corner(confirm, UDim.new(0, 8))

local message = label(keyFrame, {
	Text = "",
	TextXAlignment = Enum.TextXAlignment.Center,
	Position = UDim2.fromOffset(0, 180),
	Size = UDim2.new(1, 0, 0, 28),
	TextSize = 20,
})

local unlocked = false

local function shake()
	local base = keyBox.Position
	for _, dx in ipairs({ 8, -8, 5, -5, 0 }) do
		keyBox.Position = UDim2.new(base.X.Scale, dx, base.Y.Scale, base.Y.Offset)
		task.wait(0.04)
	end
end

local function submitKey()
	if unlocked then
		return
	end
	local input = (string.gsub(keyBox.Text, "^%s*(.-)%s*$", "%1")) -- bỏ khoảng trắng đầu/cuối

	if input == CONFIG.KEY then
		unlocked = true
		message.TextColor3 = GREEN
		message.Text = "Mở còi thành công"
		task.wait(1.2)
		local tween = TweenService:Create(keyFrame, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
			Size = UDim2.fromOffset(0, 0),
		})
		tween:Play()
		tween.Completed:Wait()
		keyFrame:Destroy()
		buildMain()
	else
		message.TextColor3 = RED
		message.Text = "Key không hợp lệ"
		shake()
	end
end

confirm.Activated:Connect(submitKey)
keyBox.FocusLost:Connect(function(enterPressed)
	if enterPressed then
		submitKey()
	end
end)
