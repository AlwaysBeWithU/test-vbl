if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local player = Players.LocalPlayer

-- ===== Config =====
local DEFAULT_LOG_INTERVAL = 60

local function getLogInterval()
	local user = type(_G.RollConfig) == "table" and _G.RollConfig or {}
	local interval = tonumber(user.LOG_INTERVAL) or DEFAULT_LOG_INTERVAL
	return math.max(interval, 10)
end

-- ===== ฟังก์ชันร่วม =====
local function clean(text)
	text = tostring(text):gsub("<[^>]+>", ""):gsub("[|;]", "")
	return text:match("^%s*(.-)%s*$")
end

local function getStyle()
	local char = workspace:FindFirstChild(player.Name)
	local jersey = char and char:FindFirstChild("JerseyBack")
	local label = jersey and jersey:FindFirstChild("StyleName", true)
	if label and label:IsA("TextLabel") then
		local text = clean(label.Text)
		return text:sub(1, 1):upper() .. text:sub(2):lower()
	end
	return ""
end

local function getLevel()
	local char = workspace:FindFirstChild(player.Name)
	local label = char
		and char:FindFirstChild("Nametag")
		and char.Nametag:FindFirstChild("Container")
		and char.Nametag.Container:FindFirstChild("PlayerLvl")
	if label and label:IsA("TextLabel") then
		return tonumber(label.Text:match("%d+")) or 0
	end
	return 0
end

local function getLuckySpins()
	local char = workspace:FindFirstChild(player.Name)
	for _, src in ipairs({ char, player }) do
		if src then
			for name, value in pairs(src:GetAttributes()) do
				local n = name:lower()
				if n:find("luckyspin") or n:find("lucky_spin") then
					local num = tonumber(value)
					if num then return num end
				end
			end
		end
	end

	for _, child in ipairs(player:GetChildren()) do
		if child:IsA("Folder") or child:IsA("Configuration") or child.Name:lower():find("data") or child.Name == "leaderstats" then
			for _, val in ipairs(child:GetChildren()) do
				if val:IsA("ValueBase") and val.Name:lower():find("lucky") then
					local num = tonumber(val.Value)
					if num then return num end
				end
			end
		end
	end

	local playerGui = player:FindFirstChild("PlayerGui")
	local interface = playerGui and playerGui:FindFirstChild("Interface", true)
	local lobby = interface and interface:FindFirstChild("Lobby", true)
	local styles = lobby and lobby:FindFirstChild("Styles", true)
	local bottom = styles and styles:FindFirstChild("BottomPanel", true)
	local luckyList = bottom and bottom:FindFirstChild("LuckyList", true)

	if luckyList then
		for _, gui in ipairs(luckyList:GetDescendants()) do
			if (gui:IsA("TextLabel") or gui:IsA("TextBox")) and gui.Text ~= "" then
				local num = tonumber(gui.Text:match("%d+"))
				if num and not gui.Name:lower():find("price") then
					return num
				end
			end
		end
	end

	return nil -- อ่านไม่เจอ (ไม่ใช่ 0)
end

-- ==================== ส่ง log ====================
local last = { level = 0, style = "", luckySpins = nil }

local function sendLog()
	if not _G.Horst_SetDescription then
		warn("ไม่พบ _G.Horst_SetDescription")
		return
	end

	local level = getLevel()
	if level > 0 then last.level = level end

	local style = getStyle()
	if style ~= "" then last.style = style end

	local luckySpins = getLuckySpins()
	if luckySpins ~= nil then last.luckySpins = luckySpins end

	local luckyText = last.luckySpins ~= nil and tostring(last.luckySpins) or "N/A"
	local msg = clean("🌲Level : " .. last.level .. " , ⚔️Style : " .. last.style .. " , 🍀Lucky Spins : " .. luckyText)

	local json = HttpService:JSONEncode({
		Level = last.level,
		Style = last.style,
		LuckySpins = last.luckySpins,
	})

	local ok, err = pcall(_G.Horst_SetDescription, msg, json)
	if ok then
		print("[Log] ส่งแล้ว:", msg)
	else
		warn("[Log] ส่ง log ไม่สำเร็จ:", err)
	end
end

local function runLogLoop()
	print("[Log] เริ่มทำงาน")

	-- รอให้ Horst โหลดเสร็จก่อน
	while not _G.Horst_SetDescription do
		warn("[Log] รอ _G.Horst_SetDescription")
		task.wait(5)
	end

	-- รอตัวละครโหลดก่อนส่งครั้งแรก (สูงสุด 30 วินาที)
	local waited = 0
	while getLevel() == 0 and waited < 30 do
		task.wait(1)
		waited += 1
	end

	while true do
		local ok, err = pcall(sendLog)
		if not ok then
			warn("[Log] error:", err)
		end
		task.wait(getLogInterval())
	end
end

-- ==================== เริ่มทำงาน ====================
task.spawn(runLogLoop)
