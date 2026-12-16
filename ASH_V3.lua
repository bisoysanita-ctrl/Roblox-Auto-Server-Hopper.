
-- AUTO SERVER HOPPER V3
-- Delta Android
-- Random Public Server Hopper

local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")

local Player = Players.LocalPlayer
local PlaceId = game.PlaceId
local CurrentJob = game.JobId

local SCRIPT_URL =
"https://raw.githubusercontent.com/bisoysanita-ctrl/Roblox-Auto-Server-Hopper./main/ASH_V3.lua"

local CONFIG_FILE = "ASH_V3_Config.json"

-- CONFIGURATION
local Config = {
    Enabled = true,
    AutoExecute = true,
    AutoReconnect = true,
    Delay = 60,
    RetryDelay = 10,
    MaxPages = 5
}

-- LOAD CONFIG
local function LoadConfig()
    if not (isfile and readfile) then return end

    pcall(function()
        if isfile(CONFIG_FILE) then
            local saved = HttpService:JSONDecode(
                readfile(CONFIG_FILE)
            )

            if type(saved) == "table" then
                for k, v in pairs(saved) do
                    if Config[k] ~= nil
                    and type(v) == type(Config[k]) then
                        Config[k] = v
                    end
                end
            end
        end
    end)

    Config.Delay = math.clamp(
        tonumber(Config.Delay) or 60, 10, 3600
    )

    Config.RetryDelay = math.clamp(
        tonumber(Config.RetryDelay) or 10, 5, 300
    )

    Config.MaxPages = math.clamp(
        tonumber(Config.MaxPages) or 5, 1, 10
    )
end

-- SAVE CONFIG
local function SaveConfig()
    if not writefile then return end

    pcall(function()
        writefile(
            CONFIG_FILE,
            HttpService:JSONEncode(Config)
        )
    end)
end

LoadConfig()

math.randomseed(os.time())

local Running = false
local Hopping = false
local RetryScheduled = false

-- REMOVE OLD GUI
pcall(function()
    local old = Player.PlayerGui:FindFirstChild("ASH_V3")
    if old then old:Destroy() end
end)

-- FIND RANDOM SERVER
local function FindServer()
    local candidates = {}
    local cursor = nil

    for page = 1, Config.MaxPages do
        local url =
            "https://games.roblox.com/v1/games/"
            .. PlaceId
            .. "/servers/Public?sortOrder=Asc&limit=100"

        if cursor then
            url = url .. "&cursor="
                .. HttpService:UrlEncode(cursor)
        end

        local success, response = pcall(function()
            return game:HttpGet(url)
        end)

        if not success then
            warn("[ASH] Server request failed")
            break
        end

        local ok, data = pcall(function()
            return HttpService:JSONDecode(response)
        end)

        if not ok or type(data.data) ~= "table" then
            warn("[ASH] Invalid server response")
            break
        end

        for _, server in ipairs(data.data) do
            if server.id
            and server.id ~= CurrentJob
            and server.playing
            and server.maxPlayers
            and server.playing < server.maxPlayers then

                table.insert(candidates, server.id)
            end
        end

        cursor = data.nextPageCursor

        if not cursor then break end
    end

    if #candidates == 0 then
        return nil
    end

    return candidates[math.random(1, #candidates)]
end

-- QUEUE AUTO EXECUTION
local function QueueScript()
    if not Config.AutoExecute then return end

    local queue =
        queue_on_teleport
        or queueonteleport

    if type(queue) ~= "function" then
        warn("[ASH] Queue execution unavailable")
        return
    end

    local code = string.format(
        'loadstring(game:HttpGet("%s"))()',
        SCRIPT_URL
    )

    local success, err = pcall(queue, code)

    if success then
        print("[ASH] Auto-execution queued")
    else
        warn("[ASH] Queue failed:", err)
    end
end

-- RETRY
local function ScheduleRetry()
    if RetryScheduled then return end
    if not Running or not Config.AutoReconnect then return end

    RetryScheduled = true

    task.delay(Config.RetryDelay, function()
        RetryScheduled = false

        if Running and not Hopping then
            Hop()
        end
    end)
end

-- SERVER HOP
function Hop()
    if Hopping then return end

    Hopping = true
    print("[ASH] Searching for a server...")

    task.spawn(function()
        local server = FindServer()

        if not server then
            Hopping = false
            warn("[ASH] No available server found")
            ScheduleRetry()
            return
        end

        print("[ASH] Selected server:", server)

        QueueScript()

        local success, err = pcall(function()
            TeleportService:TeleportToPlaceInstance(
                PlaceId,
                server,
                Player
            )
        end)

        if not success then
            Hopping = false
            warn("[ASH] Teleport error:", err)
            ScheduleRetry()
        end
    end)
end

-- TELEPORT FAILURE RECOVERY
TeleportService.TeleportInitFailed:Connect(
    function(player, result, errorMessage)
        if player ~= Player then return end

        Hopping = false

        warn(
            "[ASH] Teleport failed:",
            result,
            errorMessage or ""
        )

        ScheduleRetry()
    end
)

-- GUI
local GUI = Instance.new("ScreenGui")
GUI.Name = "ASH_V3"
GUI.ResetOnSpawn = false
GUI.Parent = Player:WaitForChild("PlayerGui")

local Frame = Instance.new("Frame")
Frame.Size = UDim2.fromOffset(245, 220)
Frame.Position = UDim2.new(0.5, -122, 0.5, -110)
Frame.BackgroundColor3 = Color3.fromRGB(24, 24, 34)
Frame.BorderSizePixel = 0
Frame.Active = true
Frame.Draggable = true
Frame.Parent = GUI

Instance.new("UICorner", Frame).CornerRadius =
    UDim.new(0, 12)

local Status = Instance.new("TextLabel")
Status.Size = UDim2.new(1, 0, 0, 35)
Status.BackgroundTransparency = 1
Status.TextColor3 = Color3.new(1, 1, 1)
Status.Text = "ASH V3 | STOPPED"
Status.TextSize = 14
Status.Font = Enum.Font.GothamBold
Status.Parent = Frame

local function MakeButton(name, y, callback)
    local button = Instance.new("TextButton")

    button.Size = UDim2.new(1, -20, 0, 34)
    button.Position = UDim2.fromOffset(10, y)
    button.BackgroundColor3 = Color3.fromRGB(65, 85, 150)
    button.TextColor3 = Color3.new(1, 1, 1)
    button.Text = name
    button.TextSize = 12
    button.Font = Enum.Font.GothamBold
    button.BorderSizePixel = 0
    button.Parent = Frame

    Instance.new("UICorner", button).CornerRadius =
        UDim.new(0, 7)

    button.MouseButton1Click:Connect(callback)
end

MakeButton("START AUTO HOP", 40, function()
    Running = true
    Config.Enabled = true
    SaveConfig()
end)

MakeButton("STOP AUTO HOP", 80, function()
    Running = false
    Config.Enabled = false
    SaveConfig()
end)

MakeButton("HOP NOW", 120, function()
    Hop()
end)

MakeButton("TOGGLE AUTO EXECUTE", 160, function()
    Config.AutoExecute = not Config.AutoExecute
    SaveConfig()

    print("[ASH] Auto Execute:", Config.AutoExecute)
end)

-- COUNTDOWN
task.spawn(function()
    while GUI.Parent do
        if Running then
            for i = Config.Delay, 1, -1 do
                if not Running then break end

                Status.Text = "NEXT HOP: " .. i .. "s"
                task.wait(1)
            end

            if Running and not Hopping then
                Hop()
            end
        else
            Status.Text = "ASH V3 | STOPPED"
            task.wait(1)
        end
    end
end)

-- RESTORE SAVED STATE
if Config.Enabled then
    Running = true
end

print("[ASH V3] Loaded successfully")
