-- Codexa example: a tour of every component the library offers, each one wired to something real.
--
-- Loading: Library.lua from your executor workspace is used when it exists, otherwise the URL below.
-- (the key system lives in Library.lua: if you load it from the URL, upload the patched Library.lua to that repo first)
-- (testing the phone layout on PC: set getgenv().CodexaForceMobile = true before loading)
-- The window position (PC) is remembered between sessions together with the other AutoSave values.
-- The menu is hidden / shown by tapping the bar at the top centre; there are no floating buttons.

local LIBRARY_URL = "https://raw.githubusercontent.com/oxxsha/Codexa/refs/heads/main/Library.lua"

local Codexa

if isfile and readfile and isfile("Library.lua") then
    Codexa = loadstring(readfile("Library.lua"))()
else
    Codexa = loadstring(game:HttpGet(LIBRARY_URL))()
end

--------------------------------------------------------------------------------------------------
-- Key system (runs first; the menu below is only built once a key has been accepted)
--------------------------------------------------------------------------------------------------

-- Codexa:KeySystem opens a key window and waits until it is answered:
--   returns true, Key, Info when the key is accepted, false when the window is closed (the X button also
--   unloads the library unless UnloadOnClose = false).
-- A good key is saved to codexa/key_<Name>.txt, so the next run signs in without showing the window.
-- Pick ONE way to check a key (or combine Keys + Endpoint):
--   Keys      a list kept inside the script: "KEY", or { Key = "KEY", Expires = <os.time>, Hwid = "<device id>" }
--   Endpoint  a link of your own key server, "{key}" and "{hwid}" are filled in; answer JSON { "valid": true } or "true"
--   Validate  your own function(Key, Hwid) -> Ok, Message   (may make http calls)
-- Keys inside the script can be read by anyone who has the script. For real protection use Endpoint / Validate and
-- send the main script only after a good answer: loadstring(Info.Body)() (Info.Body is the raw server answer).
local KEY_NAME = "Codexa" -- also the name of the saved key file: Codexa:ForgetKey(KEY_NAME) removes it

local Verified, UsedKey, KeyInfo = Codexa:KeySystem({
    Name = KEY_NAME,
    Subtitle = "Key required",
    Description = "Enter your key to unlock the menu. No key yet? Tap Get key and open the link in your browser.",
    Icon = "key-round",

    -- Note = the plan name shown on the Main tab, Expires = unix time (leave it out for a key that never ends)
    Keys = {
        { Key = "CODEXA-FREE-2026", Note = "Free", Expires = os.time({ year = 2027, month = 1, day = 15 }) },
        { Key = "CODEXA-PRO-8431", Note = "Pro", Expires = os.time({ year = 2027, month = 6, day = 1 }) },
        { Key = "CODEXA-LIFETIME", Note = "Lifetime" }
    },

    -- Endpoint = "https://your-server.com/verify?key={key}&hwid={hwid}",

    GetKeyLink = "https://example.com/getkey",
    DiscordLink = "https://discord.gg/yourinvite",

    SaveKey = true,
    MaxAttempts = 5,
    Cooldown = 30
    -- KickOnExpire = true (default): a key that runs out while the script is open shows a box and unloads the menu
})

if not Verified then return end

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local Camera = workspace.CurrentCamera

-- controls also run their callback once while they are being created, so the demo callbacks stay quiet
-- until the menu is fully built.
--
-- AutoSave: every control that has a Flag (plus the theme, UI scale and menu key) is saved silently on each
-- change and restored the next time this script loads. While the saved values are being restored,
-- Codexa.AutoLoading is true: callbacks that change the game check it so the restored value really takes
-- effect, while the notifications / prints stay quiet.
-- (getgenv().CodexaAutoSave = false before loading turns it off)
local Ready = false

local function Notify(Name, Description, Icon)
    if not Ready then return end

    Codexa:Notification({
        Name = Name,
        Description = Description,
        Icon = Icon or "info",
        Duration = 3
    })
end

--------------------------------------------------------------------------------------------------
-- Window
--------------------------------------------------------------------------------------------------

local Window = Codexa:Window({
    Name = "Codexa",
    Icon = "https://files.catbox.moe/z4qzy8.png", -- saved to Codexa/.assets/img/z4qzy8.png on first load
    Accent = Color3.fromRGB(179, 165, 255)
})

--------------------------------------------------------------------------------------------------
-- Tab 0: Main (key information + session). It is created first, so it is the tab the menu opens on.
--------------------------------------------------------------------------------------------------

local KeyGreen = Color3.fromRGB(72, 214, 168)
local KeyOrange = Color3.fromRGB(255, 170, 60)
local KeyRed = Color3.fromRGB(235, 87, 87)

local function MaskKey(Key)
    Key = tostring(Key or "")

    if #Key <= 8 then
        return string.rep("*", #Key)
    end

    return string.sub(Key, 1, 4) .. string.rep("*", math.max(#Key - 8, 4)) .. string.sub(Key, -4)
end

local function ShortId(Id)
    Id = tostring(Id or "")

    if #Id <= 16 then return Id end

    return string.sub(Id, 1, 7) .. "..." .. string.sub(Id, -6)
end

local function FormatLeft(Seconds)
    if Seconds <= 0 then return "Expired" end

    local Days = math.floor(Seconds / 86400)
    local Hours = math.floor(Seconds % 86400 / 3600)
    local Minutes = math.floor(Seconds % 3600 / 60)

    if Days > 0 then
        return string.format("%dd %dh %dm", Days, Hours, Minutes)
    end

    return string.format("%dh %dm %ds", Hours, Minutes, math.floor(Seconds % 60))
end

local function Copy(Text, What)
    local Set = setclipboard or toclipboard or set_clipboard

    if Set and pcall(Set, Text) then
        Notify(What .. " copied", "It is in your clipboard.", "copy")
    else
        Notify("Could not copy", "This executor cannot write to the clipboard.", "triangle-alert")
    end
end

-- KeyInfo comes from Codexa:KeySystem: Expires is unix time (nil = the key never ends), Note the plan name, Hwid the device id
local Expires = KeyInfo and KeyInfo.Expires
local Hwid = KeyInfo and KeyInfo.Hwid or Codexa:GetHwid()
local Plan = KeyInfo and KeyInfo.Note or (Expires and "Standard" or "Lifetime")

local SavedOk, SavedFile = pcall(function()
    return isfile(Codexa:GetKeyPath(KEY_NAME))
end)

local Main = Window:Tab({
    Name = "Main",
    Icon = "layout-dashboard"
})

-- Sub tab: key ------------------------------------------------------------------------------------

local KeyPage = Main:SubTab({
    Name = "Key",
    Icon = "shield-check"
})

local License = KeyPage:Section({
    Name = "License",
    Side = 1
})

local StatusStat = License:Stat({
    Name = "Status",
    Value = "Active",
    Color = KeyGreen
})

License:Stat({
    Name = "Key",
    Value = MaskKey(UsedKey)
})

License:Stat({
    Name = "Plan",
    Value = Plan
})

License:Stat({
    Name = "Expires",
    Value = Expires and os.date("%d %b %Y, %H:%M", Expires) or "Never"
})

local LeftStat = License:Stat({
    Name = "Time left",
    Value = Expires and FormatLeft(Expires - os.time()) or "Unlimited"
})

License:Stat({
    Name = "Device ID",
    Value = ShortId(Hwid)
})

License:Stat({
    Name = "Auto sign-in",
    Value = (SavedOk and SavedFile == true) and "On" or "Off",
    Color = (SavedOk and SavedFile == true) and KeyGreen or "DimText"
})

local Actions = KeyPage:Section({
    Name = "Actions",
    Side = 2
})

Actions:Button({
    Name = "Copy key",
    Callback = function()
        Copy(UsedKey, "Key")
    end
})

Actions:Button({
    Name = "Copy device ID",
    Callback = function()
        Copy(Hwid, "Device ID")
    end
})

Actions:Button({
    Name = "Log out and forget key",
    Callback = function()
        Codexa:Dialog({
            Title = "Log out?",
            Content = "The saved key is removed and the menu closes. You will be asked for a key the next time you run the script.",
            Icon = "log-out",
            ConfirmText = "Log out",
            Danger = true,
            OnConfirm = function()
                Codexa:ForgetKey(KEY_NAME)
                Codexa:Unload()
            end
        })
    end
})

Actions:Paragraph({
    Title = "About your key",
    Content = Expires and "When the key runs out the menu closes. Get a new key and run the script again."
        or "This key never expires. It stays tied to this device."
})

-- Sub tab: session --------------------------------------------------------------------------------

local SessionPage = Main:SubTab({
    Name = "Session",
    Icon = "user"
})

local LocalPlayer = Players.LocalPlayer

local PlayerInfo = SessionPage:Section({
    Name = "Player",
    Side = 1
})

PlayerInfo:Stat({
    Name = "Username",
    Value = LocalPlayer.Name
})

PlayerInfo:Stat({
    Name = "Display name",
    Value = LocalPlayer.DisplayName
})

PlayerInfo:Stat({
    Name = "User ID",
    Value = LocalPlayer.UserId
})

PlayerInfo:Stat({
    Name = "Account age",
    Value = LocalPlayer.AccountAge .. " days"
})

local ScriptInfo = SessionPage:Section({
    Name = "Script",
    Side = 1
})

local ExecutorName = "Unknown"

if identifyexecutor then
    local Ok, Name = pcall(identifyexecutor)

    if Ok and Name then ExecutorName = tostring(Name) end
end

ScriptInfo:Stat({
    Name = "Library",
    Value = "Codexa " .. tostring(Codexa.Version)
})

ScriptInfo:Stat({
    Name = "Executor",
    Value = ExecutorName
})

ScriptInfo:Stat({
    Name = "Platform",
    Value = Codexa.IsMobile and "Mobile" or "PC"
})

local MenuKeyStat = ScriptInfo:Stat({
    Name = "Menu key",
    Value = Codexa.IsMobile and "Top bar" or Codexa.MenuKeybind.Name
})

local ServerInfo = SessionPage:Section({
    Name = "Server",
    Side = 2
})

local GameStat = ServerInfo:Stat({
    Name = "Game",
    Value = "..."
})

ServerInfo:Stat({
    Name = "Place ID",
    Value = game.PlaceId
})

local ServerPlayers = ServerInfo:Stat({
    Name = "Players",
    Value = "..."
})

local PingStat = ServerInfo:Stat({
    Name = "Ping",
    Value = "..."
})

local FpsStat = ServerInfo:Stat({
    Name = "FPS",
    Value = "..."
})

-- the game name needs a web call, so it fills in a moment later
task.spawn(function()
    local Ok, Product = pcall(function()
        return game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId)
    end)

    if Ok and type(Product) == "table" and Product.Name then
        GameStat:Set(Product.Name)
    end
end)

local MainFrames = 0

Codexa:Connect(game:GetService("RunService").RenderStepped, function()
    MainFrames += 1
end)

-- one tick per second: the countdown, its colors, and the live numbers
Codexa:Thread(function()
    while task.wait(1) do
        if Expires then
            local Left = Expires - os.time()

            LeftStat:Set(FormatLeft(Left))

            if Left <= 0 then
                StatusStat:Set("Expired")
                StatusStat:SetColor(KeyRed)
                LeftStat:SetColor(KeyRed)
            elseif Left < 86400 then
                StatusStat:Set("Expiring soon")
                StatusStat:SetColor(KeyRed)
                LeftStat:SetColor(KeyRed)
            elseif Left < 3 * 86400 then
                StatusStat:Set("Expiring soon")
                StatusStat:SetColor(KeyOrange)
                LeftStat:SetColor(KeyOrange)
            end
        end

        ServerPlayers:Set(#Players:GetPlayers() .. " / " .. Players.MaxPlayers)
        FpsStat:Set(MainFrames)
        MainFrames = 0

        local PingOk, Ping = pcall(function()
            return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue()
        end)

        PingStat:Set(PingOk and (math.floor(Ping + 0.5) .. " ms") or "n/a")

        if not Codexa.IsMobile then
            MenuKeyStat:Set(Codexa.MenuKeybind.Name)
        end
    end
end)

--------------------------------------------------------------------------------------------------
-- Tab 1: Components (one of everything)
--------------------------------------------------------------------------------------------------

local Components = Window:Tab({
    Name = "Components",
    Icon = "layout-grid"
})

-- Sub tab: toggles, buttons, text -----------------------------------------------------------------

local Basics = Components:SubTab({
    Name = "Basics",
    Icon = "toggle-left"
})

local Toggles = Basics:Section({
    Name = "Toggles",
    Side = 1
})

Toggles:Toggle({
    Name = "Simple toggle",
    Default = false,
    Flag = "demo_simple",
    Callback = function(Value)
        Notify("Simple toggle", Value and "Switched on." or "Switched off.", "toggle-right")
    end
})

-- a keybind attached to a toggle; Mode = "Toggle" flips it, Mode = "Hold" is on only while held
local WithKey = Toggles:Toggle({
    Name = "Toggle with keybind",
    Default = false,
    Flag = "demo_keyed"
})

WithKey:Keybind({
    Default = Enum.KeyCode.F,
    Mode = "Toggle",
    Flag = "demo_keyed_key"
})

local Held = Toggles:Toggle({
    Name = "Hold to activate",
    Default = false,
    Flag = "demo_hold",
    Callback = function(Value)
        if Ready then print("hold state:", Value) end
    end
})

Held:Keybind({
    Default = Enum.KeyCode.H,
    Mode = "Hold",
    Flag = "demo_hold_key"
})

local WithColor = Toggles:Toggle({
    Name = "Toggle with color",
    Default = true,
    Flag = "demo_colored"
})

WithColor:Colorpicker({
    Name = "Toggle color",
    Default = Color3.fromRGB(255, 110, 120),
    Flag = "demo_colored_color"
})

-- Extra opens a small popup of its own; anything that fits in a section fits in there
local WithExtra = Toggles:Toggle({
    Name = "Toggle with options",
    Default = false,
    Flag = "demo_extra"
})

local ExtraOptions = WithExtra:Extra({ })

ExtraOptions:Slider({
    Name = "Strength",
    Min = 1,
    Max = 10,
    Default = 5,
    Flag = "demo_extra_strength"
})

ExtraOptions:Toggle({
    Name = "Rounded",
    Default = true,
    Flag = "demo_extra_rounded"
})

ExtraOptions:Colorpicker({
    Name = "Tint",
    Default = Color3.fromRGB(96, 170, 255),
    Flag = "demo_extra_tint"
})

local Buttons = Basics:Section({
    Name = "Buttons and text",
    Side = 2
})

Buttons:Button({
    Name = "Show a notification",
    Callback = function()
        Codexa:Notification({
            Name = "Hello",
            Description = "Notifications take a name, description, icon, color and duration.",
            Icon = "bell",
            Color = Color3.fromRGB(96, 170, 255),
            Duration = 4
        })
    end
})

local Clicks = 0

local CounterButton
CounterButton = Buttons:Button({
    Name = "Clicked 0 times",
    Callback = function()
        Clicks += 1
        CounterButton:SetText("Clicked " .. Clicks .. " times")
    end
})

local StatusLabel = Buttons:Label({
    Name = "Label: nothing pressed yet"
})

Buttons:Button({
    Name = "Update the label",
    Callback = function()
        StatusLabel:Set("Label: updated at " .. os.date("%H:%M:%S"))
    end
})

local Note = Buttons:Paragraph({
    Title = "Paragraph",
    Content = "A paragraph holds longer text. Both its title and its content can be changed later."
})

Buttons:Button({
    Name = "Rewrite the paragraph",
    Callback = function()
        Note:SetTitle("Rewritten")
        Note:SetContent("SetTitle and SetContent changed this at " .. os.date("%H:%M:%S") .. ".")
    end
})

-- Dialog is a small confirm box: Title, Content, Icon, ConfirmText / CancelText, and Danger = true for a red confirm
-- button. Closing it any other way (tap outside, Escape) counts as cancel. The Unload button, "Reset settings" and
-- deleting a config in the library all use it too.
Buttons:Button({
    Name = "Show a confirm dialog",
    Callback = function()
        Codexa:Dialog({
            Title = "Delete everything?",
            Content = "This is only a demo, nothing is deleted. Danger = true gives the confirm button its red color.",
            Icon = "trash-2",
            ConfirmText = "Delete",
            CancelText = "Keep it",
            Danger = true,
            OnConfirm = function()
                Notify("Dialog", "You pressed Delete.", "check")
            end,
            OnCancel = function()
                Notify("Dialog", "Cancelled.", "x")
            end
        })
    end
})

-- Sub tab: sliders, dropdowns, text input ---------------------------------------------------------

local Inputs = Components:SubTab({
    Name = "Inputs",
    Icon = "sliders-horizontal"
})

local Sliders = Inputs:Section({
    Name = "Sliders",
    Side = 1
})

Sliders:Slider({
    Name = "Whole numbers",
    Min = 0,
    Max = 100,
    Default = 40,
    Suffix = "%",
    Flag = "demo_slider_int"
})

-- Decimals is the step size: 0.1 snaps to tenths, 0.25 to quarters, 5 to multiples of five
Sliders:Slider({
    Name = "Tenths",
    Min = 0,
    Max = 3,
    Default = 1.2,
    Decimals = 0.1,
    Flag = "demo_slider_float"
})

Sliders:Slider({
    Name = "Steps of five",
    Min = 0,
    Max = 500,
    Default = 100,
    Decimals = 5,
    Suffix = " px",
    Flag = "demo_slider_step"
})

-- MinGap keeps the two handles from touching
Sliders:RangeSlider({
    Name = "Range",
    Min = 0,
    Max = 1000,
    Default = {
        150,
        700
    },
    MinGap = 50,
    Suffix = "m",
    Flag = "demo_range",
    Callback = function(Value)
        if Ready then print("range:", Value[1], "to", Value[2]) end
    end
})

local Dropdowns = Inputs:Section({
    Name = "Dropdowns",
    Side = 2
})

Dropdowns:Dropdown({
    Name = "Single choice",
    Items = {
        "Apple",
        "Banana",
        "Cherry",
        "Grape"
    },
    Default = "Banana",
    Flag = "demo_drop_single",
    Callback = function(Value)
        if Ready then print("picked:", Value) end
    end
})

Dropdowns:Dropdown({
    Name = "Multiple choice",
    Items = {
        "Red",
        "Green",
        "Blue",
        "Yellow",
        "Purple"
    },
    Multi = true,
    Default = {
        "Red",
        "Blue"
    },
    Flag = "demo_drop_multi",
    Callback = function(Value)
        if Ready then print("picked:", table.concat(Value, ", ")) end
    end
})

-- Refresh swaps the item list at runtime, here with the players currently in the server
local PlayerDrop = Dropdowns:Dropdown({
    Name = "Players in server",
    Items = { },
    Flag = "demo_drop_players"
})

local function RefreshPlayers()
    local Names = { }

    for _, Player in Players:GetPlayers() do
        table.insert(Names, Player.Name)
    end

    PlayerDrop:Refresh(Names)
end

RefreshPlayers()

Dropdowns:Button({
    Name = "Refresh player list",
    Callback = RefreshPlayers
})

local Typing = Inputs:Section({
    Name = "Text, keys and colors",
    Side = 1
})

-- Finished = true only fires the callback when Enter is pressed or the box loses focus
Typing:Textbox({
    Name = "Text input",
    Placeholder = "type something and press enter",
    Finished = true,
    Flag = "demo_text",
    Callback = function(Value)
        if Value ~= "" then
            Notify("You typed", Value, "type")
        end
    end
})

Typing:Keybind({
    Name = "Standalone keybind",
    Default = Enum.KeyCode.K,
    Flag = "demo_key",
    Callback = function(Key)
        Notify("Keybind", "Pressed " .. tostring(Key), "keyboard")
    end
})

-- Transparency adds an alpha slider to the picker; the callback receives (Color, Alpha)
Typing:Colorpicker({
    Name = "Color with alpha",
    Default = Color3.fromRGB(179, 165, 255),
    Transparency = 0.25,
    Flag = "demo_color",
    Callback = function(Color, Alpha)
        if Ready then print("color:", Color, "alpha:", Alpha) end
    end
})

--------------------------------------------------------------------------------------------------
-- Tab 2: Live demo (components doing real work)
--------------------------------------------------------------------------------------------------

local Demo = Window:Tab({
    Name = "Live demo",
    Icon = "activity"
})

local World = Demo:SubTab({
    Name = "World",
    Icon = "globe"
})

local OriginalFov = Camera.FieldOfView
local OriginalTime = Lighting.ClockTime

local Environment = World:Section({
    Name = "Camera and lighting",
    Side = 1
})

local FovSlider = Environment:Slider({
    Name = "Field of view",
    Min = 40,
    Max = 120,
    Default = math.floor(OriginalFov + 0.5),
    Suffix = "°",
    Flag = "demo_fov",
    Callback = function(Value)
        if Ready or Codexa.AutoLoading then Camera.FieldOfView = Value end
    end
})

local TimeSlider = Environment:Slider({
    Name = "Time of day",
    Min = 0,
    Max = 24,
    Default = math.floor(OriginalTime * 2 + 0.5) / 2,
    Decimals = 0.5,
    Suffix = "h",
    Flag = "demo_time",
    Callback = function(Value)
        if Ready or Codexa.AutoLoading then Lighting.ClockTime = Value end
    end
})

-- Set moves a slider from code (and fires its callback, so the camera follows too)
Environment:Button({
    Name = "Restore original values",
    Callback = function()
        FovSlider:Set(math.floor(OriginalFov + 0.5))
        TimeSlider:Set(math.floor(OriginalTime * 2 + 0.5) / 2)

        Camera.FieldOfView = OriginalFov
        Lighting.ClockTime = OriginalTime

        Notify("Restored", "Field of view and time of day are back to how they were.", "rotate-ccw")
    end
})

local Server = World:Section({
    Name = "This server",
    Side = 2
})

local PlayerCount = Server:Label({
    Name = "Players: ..."
})

local FpsLabel = Server:Label({
    Name = "FPS: ..."
})

Server:Label({
    Name = "Place id: " .. game.PlaceId
})

-- Codexa:Thread and Codexa:Connect are cleaned up automatically when the library unloads
local Frames = 0

Codexa:Connect(game:GetService("RunService").RenderStepped, function()
    Frames += 1
end)

Codexa:Thread(function()
    while task.wait(1) do
        PlayerCount:Set("Players: " .. #Players:GetPlayers() .. " / " .. Players.MaxPlayers)
        FpsLabel:Set("FPS: " .. Frames)
        Frames = 0
    end
end)

--------------------------------------------------------------------------------------------------
-- Tab 3: Settings
--------------------------------------------------------------------------------------------------

local Settings = Window:Tab({
    Name = "Settings",
    Icon = "settings"
})

-- ThemeConfig builds the whole config + theme page: save/load/delete configs and recolor the menu.
-- Share icon on a config row = copies a share code ("CODEXA-...") to the clipboard.
-- Import box (paste the code, press Import) = applies a shared config and saves it into the list.
-- The name comes from the "config name" box above when filled, otherwise "Imported <creator>".
-- Plain JSON is accepted there too.
local Config = Settings:SubTab({
    Name = "Config",
    Icon = "save"
})

local ConfigPage = Config:ThemeConfig({ })

-- the same import from code, e.g. to ship a default config inside the script:
--
-- local Shared = "CODEXA-..."                                -- a share code, or plain JSON wrapped in [=[ ]=]
-- Codexa:LoadConfig(Shared)                                  -- applies the values (returns false if it is broken)
-- writefile("codexa/Configs/Default.json", Codexa:DecodeShare(Shared) or Shared)  -- optional: list it on the Config page (files hold JSON)
-- ConfigPage:Refresh()                                       -- re-reads the config folder

local Developer = Settings:SubTab({
    Name = "Developer",
    Icon = "code"
})

local Flags = Developer:Section({
    Name = "Flags",
    Side = 1
})

Flags:Paragraph({
    Title = "Reading values",
    Content = "Every control with a Flag stores its value in Codexa.Flags[flag], so scripts can read it at any time."
})

Flags:Button({
    Name = "Print a few flags",
    Callback = function()
        print("simple toggle:", Codexa.Flags.demo_simple)
        print("tenths slider:", Codexa.Flags.demo_slider_float)
        print("single dropdown:", Codexa.Flags.demo_drop_single)
        print("range:", Codexa.Flags.demo_range and Codexa.Flags.demo_range[1], Codexa.Flags.demo_range and Codexa.Flags.demo_range[2])
        Notify("Flags printed", "Open the developer console (F9) to see them.", "terminal")
    end
})

-- the same thing the "Reset settings" button in the profile menu does: every Flag control goes back to the value it was
-- created with, plus theme, UI scale, menu key and window position
Flags:Button({
    Name = "Reset all settings",
    Callback = function()
        Codexa:Dialog({
            Title = "Reset settings?",
            Content = "Every option goes back to its default. Saved configs are not touched.",
            Icon = "triangle-alert",
            ConfirmText = "Reset",
            Danger = true,
            OnConfirm = function()
                Codexa:ResetSettings()
            end
        })
    end
})

--------------------------------------------------------------------------------------------------
-- Watermark + welcome notification
--------------------------------------------------------------------------------------------------

-- fixed at the top centre; tap or click it to hide or show the whole menu
Window:Watermark({
    Name = "Codexa"
})

task.delay(0.5, function()
    Ready = true
end)

if Expires and Expires - os.time() < 3 * 86400 then
    task.delay(1.5, function()
        Codexa:Notification({
            Name = "Key expiring soon",
            Description = "Time left: " .. FormatLeft(Expires - os.time()) .. ".",
            Icon = "clock",
            Color = KeyOrange,
            Duration = 6
        })
    end)
end

Codexa:Notification({
    Name = "Codexa loaded",
    Description = Codexa.IsMobile and "Tap the top bar to hide or show the menu."
        or "Press G to toggle the menu.",
    Icon = "check",
    Duration = 6
})
