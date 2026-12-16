--[[
	CÒI SI CÀ ĐÒ - SERVER
	Vị trí đặt: ServerScriptService  (loại: Script)

	Nhiệm vụ:
	  1. Tạo RemoteEvent "CoiSiCaDoInvisible".
	  2. Xử lý TÀNG HÌNH ở phía server (để mọi người chơi khác cũng thấy nhân vật biến mất).
	  3. Kiểm soát quyền: chỉ người chơi được phép mới dùng được menu.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

---------------------------------------------------------------------
-- CẤU HÌNH
---------------------------------------------------------------------
-- Để trống {} = cho phép mọi người chơi.
-- Muốn giới hạn: { [123456789] = true, [987654321] = true }  (UserId)
local ALLOWED_USER_IDS = {}

local COOLDOWN = 0.2 -- giây tối thiểu giữa 2 lần bật/tắt (chống spam remote)

---------------------------------------------------------------------
-- REMOTE EVENT
---------------------------------------------------------------------
local remote = ReplicatedStorage:FindFirstChild("CoiSiCaDoInvisible")
if not remote then
	remote = Instance.new("RemoteEvent")
	remote.Name = "CoiSiCaDoInvisible"
	remote.Parent = ReplicatedStorage
end

---------------------------------------------------------------------
-- QUYỀN
---------------------------------------------------------------------
local function isAllowed(player)
	if next(ALLOWED_USER_IDS) == nil then
		return true
	end
	return ALLOWED_USER_IDS[player.UserId] == true
end

-- Client đọc thuộc tính này để biết có được hiện menu hay không
local function publishPermission(player)
	player:SetAttribute("CoiSiCaDoAllowed", isAllowed(player))
end

---------------------------------------------------------------------
-- TÀNG HÌNH
---------------------------------------------------------------------
-- states[player] = { orig = {[Instance] = Transparency gốc}, conn = RBXScriptConnection, humanoid, humDist }
local states = {}
local lastUse = {}

local function hide(instance, record)
	if instance:IsA("BasePart") then
		if instance.Name == "HumanoidRootPart" then
			return
		end
		if record.orig[instance] == nil then
			record.orig[instance] = instance.Transparency
		end
		instance.Transparency = 1
	elseif instance:IsA("Decal") or instance:IsA("Texture") then
		if record.orig[instance] == nil then
			record.orig[instance] = instance.Transparency
		end
		instance.Transparency = 1
	end
end

-- Khôi phục trạng thái ban đầu và dọn kết nối
local function clear(player)
	local record = states[player]
	if not record then
		return
	end
	states[player] = nil

	if record.conn then
		record.conn:Disconnect()
	end
	for instance, original in pairs(record.orig) do
		if instance.Parent then
			instance.Transparency = original
		end
	end
	if record.humanoid and record.humanoid.Parent and record.humDist then
		record.humanoid.DisplayDistanceType = record.humDist
	end
end

local function setInvisible(player, on)
	local character = player.Character
	if not character then
		return
	end

	clear(player) -- luôn khôi phục trước, tránh lưu "gốc" sai
	if not on then
		return
	end

	local record = { orig = {} }
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		record.humanoid = humanoid
		record.humDist = humanoid.DisplayDistanceType
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None -- ẩn cả tên/thanh máu
	end

	for _, descendant in ipairs(character:GetDescendants()) do
		hide(descendant, record)
	end
	-- Phụ kiện / tool xuất hiện sau cũng bị ẩn
	record.conn = character.DescendantAdded:Connect(function(descendant)
		hide(descendant, record)
	end)

	states[player] = record
end

remote.OnServerEvent:Connect(function(player, on)
	if typeof(on) ~= "boolean" then
		return
	end
	if not isAllowed(player) then
		return
	end

	local now = os.clock()
	if now - (lastUse[player] or 0) < COOLDOWN then
		return
	end
	lastUse[player] = now

	setInvisible(player, on)
end)

---------------------------------------------------------------------
-- QUẢN LÝ NGƯỜI CHƠI / HỒI SINH
---------------------------------------------------------------------
local function onPlayerAdded(player)
	publishPermission(player)

	-- Nhân vật mới luôn hiện bình thường; client sẽ gửi lại yêu cầu nếu công tắc còn bật
	player.CharacterRemoving:Connect(function()
		clear(player)
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	onPlayerAdded(player)
end

Players.PlayerRemoving:Connect(function(player)
	clear(player)
	lastUse[player] = nil
end)
