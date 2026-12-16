
-- AUTO SERVER HOPPER V2
-- Delta Android
-- Random server hopping / 60 seconds

local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")

local Player = Players.LocalPlayer
local PlaceId = game.PlaceId
local CurrentJob = game.JobId

-- YOUR GITHUB RAW SCRIPT URL
local SCRIPT_URL =
"https://raw.githubusercontent.com/bisoysanita-ctrl/Roblox-Auto-Server-Hopper./main/ASH_V2.lua"
local CONFIG_FILE = "ASH_V2_Config.json"

local Config = {
    Enabled = true,
    AutoExecute = true,
    AutoReconnect = true,
    Delay = 60,
    RetryDelay = 10
}

-- LOAD CONFIG
local function LoadConfig()
    if not (isfile and readfile) then return end

    pcall(function()
        if isfile(CONFIG_FILE) then
            local saved = HttpService:JSONDecode(
                readfile(CONFIG_FILE)
            )

            for k, v in pairs(saved) do
                if Config[k] ~= nil then
                    Config[k] = v
                end
            end
        end
    end)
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

local Running = false
local Hopping = false

-- FIND RANDOM SERVER
local function FindServer()
    local url =
        "https://games.roblox.com/v1/games/"
        .. PlaceId
        .. "/servers/Public?sortOrder=Asc&limit=100"

    local success, response = pcall(function()
        return game:HttpGet(url)
    end)

    if not success then return nil end

    local ok, data = pcall(function()
        return HttpService:JSONDecode(response)
    end)

    if not ok then return nil end

    local servers = {}

    for _, server in ipairs(data.data or {}) do
        if server.id ~= game.JobId
        and server.playing < server.maxPlayers then
            table.insert(servers, server.id)
        end
    end

    if #servers == 0 then return nil end

    return servers[math.random(1, #servers)]
end

-- QUEUE AUTO EXECUTION
local function QueueScript()
    if not Config.AutoExecute then return end

    local queue =
        queue_on_teleport
        or queueonteleport

    if not queue then
        warn("[ASH] Queue execution unavailable")
        return
    end

    local code = string.format(
        'loadstring(game:HttpGet("%s"))()',
        SCRIPT_URL
    )

    local success, err = pcall(queue, code)

    if success then
        print("[ASH] Auto-execute queued")
    else
        warn("[ASH] Queue failed:", err)
    end
end

-- SERVER HOP
local function Hop()
    if Hopping then return end

    Hopping = true

    print("[ASH] Finding random server...")

    local server = FindServer()

    if not server then
        Hopping = false
        warn("[ASH] No server found")
        return
    end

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
    end
end

-- TELEPORT FAILURE RECOVERY
TeleportService.TeleportInitFailed:Connect(
    function(player, result)
        if player ~= Player then return end

        Hopping = false

        warn("[ASH] Teleport failed:", result)

        if Running and Config.AutoReconnect then
            task.delay(Config.RetryDelay, function()
                if Running then Hop() end
            end)
        end
    end
)

-- MOBILE GUI
local GUI = Instance.new("ScreenGui")
GUI.Name = "ASH_V2"
GUI.ResetOnSpawn = false
GUI.Parent = Player:WaitForChild("PlayerGui")

local Frame = Instance.new("Frame")
Frame.Size = UDim2.fromOffset(230, 190)
Frame.Position = UDim2.new(0.5, -115, 0.5, -95)
Frame.BackgroundColor3 = Color3.fromRGB(25, 25, 35)
Frame.Parent = GUI

Instance.new("UICorner", Frame).CornerRadius =
    UDim.new(0, 12)

local Status = Instance.new("TextLabel")
Status.Size = UDim2.new(1, 0, 0, 30)
Status.BackgroundTransparency = 1
Status.TextColor3 = Color3.new(1, 1, 1)
Status.Text = "ASH V2 | STOPPED"
Status.Parent = Frame

local function MakeButton(name, y, callback)
    local button = Instance.new("TextButton")
    button.Size = UDim2.new(1, -20, 0, 35)
    button.Position = UDim2.fromOffset(10, y)
    button.BackgroundColor3 = Color3.fromRGB(65, 85, 150)
    button.TextColor3 = Color3.new(1, 1, 1)
    button.Text = name
    button.Parent = Frame

    button.MouseButton1Click:Connect(callback)
end

MakeButton("START AUTO HOP", 35, function()
    Running = true
    Config.Enabled = true
    SaveConfig()
end)

MakeButton("STOP AUTO HOP", 75, function()
    Running = false
    Config.Enabled = false
    SaveConfig()
end)

MakeButton("HOP NOW", 115, Hop)

MakeButton("TOGGLE AUTO EXECUTE", 155, function()
    Config.AutoExecute = not Config.AutoExecute
    SaveConfig()
    print("Auto Execute:", Config.AutoExecute)
end)

-- TIMER
task.spawn(function()
    while GUI.Parent do
        if Running then
            for i = Config.Delay, 1, -1 do
                if not Running then break end

                Status.Text = "NEXT HOP: " .. i .. "s"
                task.wait(1)
            end

            if Running then Hop() end
        else
            Status.Text = "ASH V2 | STOPPED"
            task.wait(1)
        end
    end
end)

-- RESTORE SAVED STATE
if Config.Enabled then
    Running = true
end

print("[ASH V2] Loaded")
