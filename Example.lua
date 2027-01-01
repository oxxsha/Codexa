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
-- Key system (runs first; the menu below is only built once a key has been accepted).
-- The license information (status, plan, expiry, time left, device id, log out) is shown by the library itself in the
-- profile window: tap your avatar in the top bar, the main window slides aside and the profile window opens with your
-- 3D character. Call KeySystem before Codexa:Window so that information is there.
--------------------------------------------------------------------------------------------------

-- Codexa:KeySystem opens a key window and waits until it is answered:
--   returns true, Key, Info when the key is accepted, false when the window is closed (the X button also
--   unloads the library unless UnloadOnClose = false).
-- A good key is saved to codexa/key_<Name>.txt, so the next run signs in without showing the window.
-- Pick ONE way to check a key (or combine Keys + Endpoint):
--   Keys      a list kept inside the script: "KEY", or { Key = "KEY", Expires = <os.time>, Hwid = "<device id>" }
--   Endpoint  a link of your own key server, "{key}" and "{hwid}" are filled in; answer JSON { "valid": true } or "true"
--   Validate  your own function(Key, Hwid) -> Ok, Message   (may make http calls)
--   Provider  a ready-made key service: "luarmor" (ScriptId = "...") or "licensegate" (UserId = "...", Scope = "...")
-- Plans = { "Free", "Pro", "Lifetime" } sets the order of the plans (lowest first). The plan of a key is its Note
-- (or Plan / Tier); a control with Plan = "Pro" stays locked until the key's plan is Pro or higher.
-- Keys inside the script can be read by anyone who has the script. For real protection use Endpoint / Validate and
-- send the main script only after a good answer: loadstring(Info.Body)() (Info.Body is the raw server answer).
local KEY_NAME = "Codexa" -- also the name of the saved key file: Codexa:ForgetKey(KEY_NAME) removes it

local Verified = Codexa:KeySystem({
    Name = KEY_NAME,
    Subtitle = "Key required",
    Description = "Enter your key to unlock the menu. No key yet? Tap Get key and open the link in your browser.",
    Icon = "key-round",

    -- Note = the plan name shown in the profile window (tap your avatar, top right), Expires = unix time (leave it out for a key that never ends)
    Keys = {
        { Key = "CODEXA-FREE-2026", Note = "Free", Expires = os.time({ year = 2027, month = 1, day = 15 }) },
        { Key = "CODEXA-PRO-8431", Note = "Pro", Expires = os.time({ year = 2027, month = 6, day = 1 }) },
        { Key = "CODEXA-LIFETIME", Note = "Lifetime" }
    },

    Plans = { "Free", "Pro", "Lifetime" },

    -- Endpoint = "https://your-server.com/verify?key={key}&hwid={hwid}",
    -- Provider = "luarmor", ScriptId = "your-script-id",
    -- Provider = "licensegate", UserId = "your-licensegate-user-id",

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
-- Tab 0: Main (the dashboard). It is created first, so it is the tab the menu opens on.
--------------------------------------------------------------------------------------------------

local Main = Window:Tab({
    Name = "Main",
    Icon = "layout-dashboard"
})

-- Sub tab: dashboard ------------------------------------------------------------------------------
-- The Main tab is only this dashboard: the game (picture, name, creator), you, live numbers and a few graphs.
-- Hero / Tiles / Graph are ready-made pieces of the library (see Library.lua, "Dashboard pieces").

local Dashboard = Main:SubTab({
    Name = "Dashboard",
    Icon = "layout-dashboard"
})

local LocalPlayer = Players.LocalPlayer
local StartedAt = os.clock()

-- the game: picture, name, creator, and the live numbers under it
local GameSection = Dashboard:Section({
    Name = "Game",
    Side = 1
})

local GameHero = GameSection:Hero({
    Title = "Loading...",
    Subtitle = "",
    Placeholder = "gamepad-2",
    Pills = {
        { Name = "Place", Value = game.PlaceId }
    }
})

local GameTiles = GameSection:Tiles({
    Columns = 2,
    Tiles = {
        { Name = "Players", Value = "-", Icon = "users" },
        { Name = "Ping", Value = "-", Icon = "wifi" },
        { Name = "FPS", Value = "-", Icon = "activity" },
        { Name = "Playing for", Value = "0m", Icon = "clock" }
    }
})

-- the name, creator and picture need a web call, so they fill in a moment later
task.spawn(function()
    local Ok, Product = pcall(function()
        return game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId)
    end)

    if Ok and type(Product) == "table" then
        GameHero:SetTitle(Product.Name or "Unknown game")

        local Creator = type(Product.Creator) == "table" and Product.Creator.Name or nil

        GameHero:SetSubtitle(Creator and ("by " .. Creator) or "")

        local Icon = tonumber(Product.IconImageAssetId)

        if Icon and Icon ~= 0 then
            GameHero:SetImage(Icon)
        else
            GameHero:SetImage("rbxthumb://type=GameIcon&id=" .. game.GameId .. "&w=150&h=150")
        end
    else
        GameHero:SetTitle("Game " .. game.PlaceId)
    end
end)

-- you
local YouSection = Dashboard:Section({
    Name = "You",
    Side = 1
})

local Hour = tonumber(os.date("%H")) or 12
local Greeting = Hour < 5 and "Good night" or Hour < 12 and "Good morning" or Hour < 18 and "Good afternoon" or "Good evening"

YouSection:Hero({
    Image = "rbxthumb://type=AvatarHeadShot&id=" .. LocalPlayer.UserId .. "&w=150&h=150",
    Title = Greeting .. ", " .. LocalPlayer.DisplayName,
    Subtitle = "@" .. LocalPlayer.Name .. "  -  " .. LocalPlayer.AccountAge .. " days on Roblox",
    Round = 36,
    Placeholder = "user",
    Pills = {
        { Name = "ID", Value = LocalPlayer.UserId }
    }
})

-- performance
local PerformanceSection = Dashboard:Section({
    Name = "Performance",
    Side = 2
})

-- Better / Good / Bad / Labels turn on the analysis: bars colored by how good each sample is, a verdict next to
-- the name, avg / min / max / spread under the bars, and whether it is improving, steady or worsening.
local FpsGraph = PerformanceSection:Graph({
    Name = "Frame rate",
    Unit = " fps",
    Samples = 36,
    Min = 60,
    Better = "higher",
    Good = 55,
    Bad = 30,
    Labels = { "Smooth", "OK", "Laggy" }
})

local PingGraph = PerformanceSection:Graph({
    Name = "Ping",
    Unit = " ms",
    Samples = 36,
    Min = 100,
    Better = "lower",
    Good = 80,
    Bad = 200,
    Labels = { "Great", "OK", "Poor" }
})

-- script
local ScriptInfo = Dashboard:Section({
    Name = "Script",
    Side = 2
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

local MainFrames = 0

Codexa:Connect(game:GetService("RunService").RenderStepped, function()
    MainFrames += 1
end)

-- one tick per second: the live numbers and the graphs
Codexa:Thread(function()
    while task.wait(1) do
        local Online = #Players:GetPlayers()

        GameTiles:Set("Players", Online .. " / " .. Players.MaxPlayers)
        GameTiles:Set("FPS", MainFrames)
        FpsGraph:Push(MainFrames)
        MainFrames = 0

        local PingOk, Ping = pcall(function()
            return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue()
        end)

        if PingOk then
            GameTiles:Set("Ping", math.floor(Ping + 0.5) .. " ms")
            PingGraph:Push(Ping)
        else
            GameTiles:Set("Ping", "n/a")
        end

        local Minutes = math.floor((os.clock() - StartedAt) / 60)

        GameTiles:Set("Playing for", Minutes >= 60 and (math.floor(Minutes / 60) .. "h " .. Minutes % 60 .. "m") or (Minutes .. "m"))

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

-- Risk = "warning" | "danger" puts a tag next to the name and shows a notice inside the window when it is switched on.
-- Tag = "Beta" only adds the badge. Notice = "..." sets your own text.
Toggles:Toggle({
    Name = "Risky feature (demo)",
    Default = false,
    Risk = "danger",
    Notice = "Features like this are what anti-cheats look for. Use an alt account.",
    Flag = "demo_risky"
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

-- Colors = { [option] = Color3 (or "#RRGGBB") }: a color dot beside every name, in the list and in the box.
-- Codexa.AccentColors is a ready-made list of named colors (Violet, Blue, Mint, ...), handy for an accent / esp color pick.
local ColorNames, ColorMap = { }, { }

for _, Entry in Codexa.AccentColors do
    table.insert(ColorNames, Entry.Name)
    ColorMap[Entry.Name] = Entry.Color
end

Dropdowns:Dropdown({
    Name = "Box color",
    Items = ColorNames,
    Colors = ColorMap,
    Default = "Violet",
    Flag = "demo_box_color",
    Callback = function(Name)
        -- ColorMap[Name] is the Color3 that was picked
    end
})

-- Tags = { [option] = tag }: a tag is a text ("New", "Beta", "Hot", "Safe", "Risky", "Ban risk") or a table
-- { Text = "...", Color = Color3, Level = "warning" | "danger", Notice = "text shown in the window when it is picked" }.
-- "Risky" / "Ban risk" (or any Level warning / danger) also shows a notice inside the window when the user picks it.
Dropdowns:Dropdown({
    Name = "Single choice",
    Items = {
        "Apple",
        "Banana",
        "Cherry",
        "Grape"
    },
    Tags = {
        Banana = "New",
        Cherry = { Text = "Risky", Notice = "Cherry mode is detected by some games. Try it on an alt account first." },
        Grape = "Beta"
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

-- Sub tab: pro ------------------------------------------------------------------------------------
-- Plan = "Pro" works on every component, not only on toggles: below that plan the control is dimmed with a lock
-- and a PRO badge, tapping it explains why, and its callback never runs. The demo keys above: CODEXA-FREE-2026 is
-- Free (everything here is locked), CODEXA-PRO-8431 and CODEXA-LIFETIME unlock it.
-- (A control with a Flag keeps its value in the config; a locked one does not.)

local ProTab = Components:SubTab({
    Name = "Pro",
    Icon = "crown"
})

local ProLeft = ProTab:Section({
    Name = "Pro controls",
    Side = 1
})

ProLeft:Toggle({
    Name = "Pro toggle",
    Plan = "Pro",
    Flag = "demo_pro_toggle",
    Callback = function(Value)
        if Ready then Notify("Pro toggle", Value and "On" or "Off", "crown") end
    end
})

ProLeft:Slider({
    Name = "Pro slider",
    Plan = "Pro",
    Min = 0,
    Max = 100,
    Default = 40,
    Suffix = "%",
    Flag = "demo_pro_slider"
})

ProLeft:RangeSlider({
    Name = "Pro range",
    Plan = "Pro",
    Min = 0,
    Max = 1000,
    Default = {
        200,
        600
    },
    MinGap = 50,
    Suffix = "m",
    Flag = "demo_pro_range"
})

ProLeft:Button({
    Name = "Pro button",
    Plan = "Pro",
    Callback = function()
        Notify("Pro button", "Clicked", "crown")
    end
})

local ProRight = ProTab:Section({
    Name = "More pro controls",
    Side = 2
})

ProRight:Dropdown({
    Name = "Pro dropdown",
    Plan = "Pro",
    Items = {
        "Banana",
        "Cherry",
        "Grape"
    },
    Tags = {
        Cherry = "Risky",
        Grape = "Beta"
    },
    Default = "Banana",
    Flag = "demo_pro_dropdown"
})

ProRight:Textbox({
    Name = "Pro text",
    Plan = "Pro",
    Placeholder = "only on the Pro plan",
    Flag = "demo_pro_text"
})

ProRight:Keybind({
    Name = "Pro keybind",
    Plan = "Pro",
    Default = Enum.KeyCode.J,
    Flag = "demo_pro_key"
})

ProRight:Colorpicker({
    Name = "Pro color",
    Plan = "Pro",
    Default = Color3.fromRGB(255, 196, 64),
    Flag = "demo_pro_color"
})

ProRight:Label({
    Name = "Pro label",
    Plan = "Pro"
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

-- Update check: a newer version shows a banner inside the window. Url answers plain text ("1.5") or
-- JSON { "version": "1.5", "notes": "...", "message": "..." }. Put a version.txt next to your script on GitHub:
-- Codexa:CheckUpdate({
--     Version = "1.4",
--     Url = "https://raw.githubusercontent.com/you/repo/main/version.txt"
-- })

-- the key details live in the profile window; Codexa.KeyInfo is filled in by Codexa:KeySystem
local KeyExpires = Codexa.KeyInfo and Codexa.KeyInfo.Expires

if KeyExpires and KeyExpires - os.time() < 3 * 86400 then
    task.delay(1.5, function()
        local Left = math.max(KeyExpires - os.time(), 0)

        Codexa:Notification({
            Name = "Key expiring soon",
            Description = string.format(
                "Time left: %dd %dh %dm. More in your profile (tap your avatar).",
                math.floor(Left / 86400),
                math.floor(Left % 86400 / 3600),
                math.floor(Left % 3600 / 60)
            ),
            Icon = "clock",
            Color = Color3.fromRGB(255, 170, 60),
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
