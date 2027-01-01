if getgenv().codexa and getgenv().codexa.Unload then
    getgenv().codexa:Unload()
end

local Library = { } do
    local cloneref = cloneref or function(Object)
        return Object
    end

    local Players = cloneref(game:GetService("Players"))
    local UserInputService = cloneref(game:GetService("UserInputService"))
    local RunService = cloneref(game:GetService("RunService"))
    local TweenService = cloneref(game:GetService("TweenService"))
    local HttpService = cloneref(game:GetService("HttpService"))
    local GuiService = cloneref(game:GetService("GuiService"))
    local TextService = cloneref(game:GetService("TextService"))
    local StatsService = cloneref(game:GetService("Stats"))
    local MarketplaceService = cloneref(game:GetService("MarketplaceService"))
    local ContentProvider = cloneref(game:GetService("ContentProvider"))

    local LocalPlayer = Players.LocalPlayer
    local GuiInset = GuiService:GetGuiInset().Y
    local ForceMobile = getgenv and getgenv().CodexaForceMobile
    local IsMobile = ForceMobile == true
    or (ForceMobile ~= false and UserInputService.TouchEnabled and not UserInputService.MouseEnabled)

    local GetHui = gethui or function()
        return cloneref(game:GetService("CoreGui"))
    end

    Library.Directory = "codexa"
    Library.IsMobile = IsMobile

    -- draggable on-screen buttons (the round menu button and the keybind buttons) are off for now:
    -- the bar at the top centre hides / shows the menu instead. To bring them back on a phone, set
    -- getgenv().CodexaFloating = true before loading the library.
    local Floating = IsMobile and (getgenv and getgenv().CodexaFloating == true) or false
    Library.Floating = Floating

    Library.GetSafeInsets = function(Self)
        local Insets = { Left = 0, Right = 0, Top = 0, Bottom = 0 }

        if not IsMobile then return Insets end

        local Ok, Offsets = pcall(function()
            return GuiService:GetSafeZoneOffsets()
        end)

        if Ok and type(Offsets) == "table" then
            Insets.Left = math.clamp(tonumber(Offsets.left or Offsets.Left) or 0, 0, 120)
            Insets.Right = math.clamp(tonumber(Offsets.right or Offsets.Right) or 0, 0, 120)
            Insets.Top = math.clamp(tonumber(Offsets.top or Offsets.Top) or 0, 0, 120)
            Insets.Bottom = math.clamp(tonumber(Offsets.bottom or Offsets.Bottom) or 0, 0, 120)
        end

        return Insets
    end
    Library.ConfigFolder = "codexa/Configs"
    Library.AssetsFolder = "codexa/Assets"
    -- images that are given as a link (Icon = "https://...png") are downloaded once into this folder
    Library.ImageFolder = "Codexa/.assets/img"

    if isfolder then
        for _, Folder in { Library.Directory, Library.ConfigFolder, Library.AssetsFolder } do
            if not isfolder(Folder) then
                makefolder(Folder)
            end
        end

        -- nested folder: every level is made on its own, not every executor creates the whole path at once
        local Built

        for Part in string.gmatch(Library.ImageFolder, "[^/]+") do
            Built = Built and (Built .. "/" .. Part) or Part

            if not isfolder(Built) then
                pcall(makefolder, Built)
            end
        end
    end

    local UiFont
    local UiFontBold

    local CustomFont = { } do
        local FontMagics = {
            "\0\1\0\0",
            "OTTO",
            "true",
            "ttcf",
            "wOFF"
        }

        local function LooksLikeFont(Body)
            if type(Body) ~= "string" or #Body < 4096 then
                return false
            end

            local Head = string.sub(Body, 1, 4)

            for _, Magic in FontMagics do
                if Head == Magic then
                    return true
                end
            end

            return false
        end

        function CustomFont:New(Name, Weight, Style, Data)
            local JsonPath = Library.AssetsFolder .. "/" .. Name .. ".json"
            local FontPath = Library.AssetsFolder .. "/" .. Name .. ".ttf"

            if isfile(FontPath) and not LooksLikeFont(readfile(FontPath)) then
                pcall(delfile, FontPath)
            end

            if not isfile(FontPath) then
                local Body = game:HttpGet(Data.Url)

                if not LooksLikeFont(Body) then
                    return nil
                end

                writefile(FontPath, Body)
            end

            local FontData = {
                name = Name,
                faces = {
                    {
                        name = "Regular",
                        weight = Weight,
                        style = Style,
                        assetId = getcustomasset(FontPath)
                    }
                }
            }

            writefile(JsonPath, HttpService:JSONEncode(FontData))

            local Asset = getcustomasset(JsonPath)
            return Font.new(Asset, Enum.FontWeight.Regular, Enum.FontStyle.Normal)
        end

        local MainOk, MainFont = pcall(function()
            return CustomFont:New("Inter", 400, "normal", {
                Url = "https://github.com/Da7mu/font/raw/refs/heads/main/Inter%20Medium%20500.ttf"
            })
        end)

        if not MainOk then warn(MainFont) end

        UiFont = (MainOk and MainFont) or Font.fromEnum(Enum.Font.GothamMedium)
        UiFontBold = UiFont
    end

    Library.Font = UiFont
    Library.TitleFont = UiFontBold

    local IconPack

    pcall(function()
        local Url = "https://raw.githubusercontent.com/Footagesus/Icons/main/Main-v2.lua"
        IconPack = loadstring(game:HttpGetAsync(Url))()
        IconPack.SetIconsType("lucide")
    end)

    -- Roblox cannot load a web link on its own, so a link is saved as a file in Library.ImageFolder and handed over
    -- through getcustomasset. A file that is already saved is used right away, a new one is downloaded in the background.
    local UrlImages = { }
    local UrlWaiting = { }

    local function IsUrl(Value)
        return type(Value) == "string" and string.match(Value, "^https?://") ~= nil
    end

    local function UrlToPath(Url)
        local Name = string.match(string.gsub(Url, "[%?#].*$", ""), "([^/]+)$") or "image.png"

        Name = string.gsub(Name, "[^%w%._%-]", "_")

        if not string.match(Name, "%.%w+$") then
            Name = Name .. ".png"
        end

        return Library.ImageFolder .. "/" .. Name
    end

    local function CanUseFiles()
        return writefile and isfile and getcustomasset and true or false
    end

    -- the saved file as an asset, or nil when it is not on disk yet
    local function SavedUrlImage(Url)
        local Known = UrlImages[Url]

        if Known ~= nil then
            return Known or nil
        end

        if not CanUseFiles() then return nil end

        local Path = UrlToPath(Url)

        if not isfile(Path) then return nil end

        local Ok, Asset = pcall(getcustomasset, Path)

        if Ok and type(Asset) == "string" and Asset ~= "" then
            UrlImages[Url] = Asset
            return Asset
        end

        return nil
    end

    local function DownloadUrlImage(Url)
        local Saved = SavedUrlImage(Url)

        if Saved then return Saved end
        if not CanUseFiles() then return nil end

        local Ok, Body = pcall(function()
            return game:HttpGet(Url)
        end)

        -- an empty answer or an html error page is not a picture
        if not Ok or type(Body) ~= "string" or #Body == 0 or string.sub(Body, 1, 1) == "<" then
            return nil
        end

        if not pcall(writefile, UrlToPath(Url), Body) then return nil end

        return SavedUrlImage(Url)
    end

    local function ResolveIcon(Icon)
        if IsUrl(Icon) then
            return SavedUrlImage(Icon) or "rbxassetid://0"
        end

        if type(Icon) == "number" then
            return "rbxassetid://" .. Icon
        end

        if type(Icon) ~= "string" then
            return "rbxassetid://0"
        end

        if string.match(Icon, "^rbxassetid://") or string.match(Icon, "^rbxasset://") then
            return Icon
        end

        if string.match(Icon, "^%d+$") then
            return "rbxassetid://" .. Icon
        end

        if IconPack then
            local Ok, Result = pcall(function()
                return IconPack.GetIcon(Icon)
            end)

            if Ok and Result and Result ~= "rbxassetid://0" then
                return Result
            end
        end

        return "rbxassetid://0"
    end

    local function ToVector2(Value)
        if typeof(Value) == "Vector2" then
            return Value
        end

        if type(Value) == "table" then
            return Vector2.new(Value[1] or Value.X or 0, Value[2] or Value.Y or 0)
        end

        return Vector2.new(0, 0)
    end

    -- A plain asset id is often a DECAL id: the Creator Store / Creator Hub page of an uploaded picture shows the decal's
    -- id, while an ImageLabel needs the id of the image inside it (a decal id shows up as an empty icon). So every plain id
    -- is checked once: if it turns out to be a decal, the image inside it is looked up and swapped in. Real image ids
    -- are left as they are.
    local DecalImages = { }
    local DecalWaiting = { }

    local function DecalToImage(Id)
        local Url

        pcall(function()
            local Loaded = game:GetObjects("rbxassetid://" .. Id)
            local First = Loaded and Loaded[1]

            if First and (First:IsA("Decal") or First:IsA("Texture")) and First.Texture ~= "" then
                Url = First.Texture
            end
        end)

        if not Url then
            -- no GetObjects in this executor: read the decal file itself, it names the image it points to
            pcall(function()
                local Raw = game:HttpGetAsync("https://assetdelivery.roblox.com/v1/asset/?id=" .. Id)

                if string.find(string.sub(Raw, 1, 300), "<roblox", 1, true) then
                    Url = string.match(Raw, "<url>(.-)</url>")
                end
            end)
        end

        if type(Url) ~= "string" or Url == "" then return nil end

        local ImageId = string.match(Url, "id=(%d+)") or string.match(Url, "rbxassetid://(%d+)")

        return ImageId and ("rbxassetid://" .. ImageId) or Url
    end

    local function FixDecalId(Object, Id)
        local Known = DecalImages[Id]

        if Known == false then return end

        if Known then
            Object.Image = Known
            return
        end

        if DecalWaiting[Id] then
            table.insert(DecalWaiting[Id], Object)
            return
        end

        DecalWaiting[Id] = { Object }

        task.spawn(function()
            local Found = DecalToImage(Id)
            local Waiting = DecalWaiting[Id]

            DecalWaiting[Id] = nil
            DecalImages[Id] = Found or false

            if not Found then return end

            for _, Waiter in Waiting do
                pcall(function()
                    Waiter.Image = Found
                end)
            end
        end)
    end

    local function FixUrlImage(Object, Url)
        if SavedUrlImage(Url) then return end
        if UrlImages[Url] == false then
            -- already failed once, go straight to the backup logo
            if Library.FallbackIcon then
                Object.Image = "rbxassetid://" .. Library.FallbackIcon
                FixDecalId(Object, tostring(Library.FallbackIcon))
            end
            return
        end

        if UrlWaiting[Url] then
            table.insert(UrlWaiting[Url], Object)
            return
        end

        UrlWaiting[Url] = { Object }

        task.spawn(function()
            local Asset = DownloadUrlImage(Url)
            local Waiting = UrlWaiting[Url]

            UrlWaiting[Url] = nil

            if not Asset then
                UrlImages[Url] = false
            end

            for _, Waiter in Waiting do
                pcall(function()
                    if Asset then
                        Waiter.Image = Asset
                    elseif Library.FallbackIcon then
                        -- no link, no file access or the download failed: show the backup logo instead of nothing
                        Waiter.Image = "rbxassetid://" .. Library.FallbackIcon
                        FixDecalId(Waiter, tostring(Library.FallbackIcon))
                    end
                end)
            end
        end)
    end

    local function ApplyIcon(Object, Icon)
        if not Icon then return end

        local Image, Offset, Size = ResolveIcon(Icon)

        Object.Image = Image
        Object.ImageRectOffset = ToVector2(Offset)
        Object.ImageRectSize = ToVector2(Size)

        if IsUrl(Icon) then
            FixUrlImage(Object, Icon)
            return
        end

        local Id

        if type(Icon) == "number" then
            Id = tostring(Icon)
        elseif type(Icon) == "string" then
            Id = string.match(Icon, "^(%d+)$") or string.match(Icon, "^rbxassetid://(%d+)$")
        end

        if Id then
            FixDecalId(Object, Id)
        end
    end

    local function MeasureText(Text, Size, Width, FontFace)
        local Ok, Bounds = pcall(function()
            return TextService:GetTextBoundsAsync({
                Text = Text,
                Font = FontFace or UiFont,
                Size = Size,
                Width = Width
            })
        end)

        if Ok and Bounds then
            return Bounds
        end

        local Estimate = math.min(#Text * Size * 0.52, Width)
        return Vector2.new(Estimate, Size * 1.25)
    end

    Library.__index = Library
    Library.Version = "1.4"
    -- the logo shown on the window, the watermark bar and the phone button when a script does not pass its own Icon
    -- (a link is saved to Codexa/.assets/img the first time; FallbackIcon is the old asset id, used if the link fails)
    Library.DefaultIcon = "https://files.catbox.moe/z4qzy8.png"
    Library.FallbackIcon = "131901582122198"
    Library.WindowWidth = 716
    Library.WindowHeight = 470

    Library.Theme = {
        Background = Color3.fromRGB(20, 22, 26),
        Section = Color3.fromRGB(23, 26, 30),
        Element = Color3.fromRGB(27, 31, 35),
        Light = Color3.fromRGB(34, 39, 44),
        Hover = Color3.fromRGB(38, 43, 49),
        Line = Color3.fromRGB(27, 31, 35),
        Text = Color3.fromRGB(255, 255, 255),
        DimText = Color3.fromRGB(146, 146, 150),
        DimIcon = Color3.fromRGB(146, 146, 150),
        Accent = Color3.fromRGB(179, 165, 255)
    }

    Library.AccentPresets = {
        Color3.fromRGB(179, 165, 255),
        Color3.fromRGB(120, 132, 255),
        Color3.fromRGB(96, 170, 255),
        Color3.fromRGB(72, 214, 168),
        Color3.fromRGB(245, 130, 120)
    }

    local function MakePreset(Name, Colors)
        local Preset = {
            Name = Name,
            Swatch = Colors.Accent
        }

        for Key, Value in Colors do
            Preset[Key] = Value
        end

        return Preset
    end

    Library.ThemePresets = {
        MakePreset("Default", Library.Theme),
        MakePreset("Azure", {
            Background = Color3.fromRGB(16, 20, 30),
            Section = Color3.fromRGB(20, 25, 37),
            Element = Color3.fromRGB(25, 31, 46),
            Light = Color3.fromRGB(33, 41, 60),
            Hover = Color3.fromRGB(39, 48, 70),
            Line = Color3.fromRGB(25, 31, 46),
            Text = Color3.fromRGB(233, 239, 250),
            DimText = Color3.fromRGB(132, 142, 164),
            DimIcon = Color3.fromRGB(132, 142, 164),
            Accent = Color3.fromRGB(96, 150, 255)
        }),
        MakePreset("Emerald", {
            Background = Color3.fromRGB(14, 24, 20),
            Section = Color3.fromRGB(18, 30, 25),
            Element = Color3.fromRGB(23, 37, 31),
            Light = Color3.fromRGB(30, 48, 40),
            Hover = Color3.fromRGB(36, 56, 47),
            Line = Color3.fromRGB(23, 37, 31),
            Text = Color3.fromRGB(232, 244, 238),
            DimText = Color3.fromRGB(128, 150, 140),
            DimIcon = Color3.fromRGB(128, 150, 140),
            Accent = Color3.fromRGB(76, 214, 148)
        }),
        MakePreset("Ocean", {
            Background = Color3.fromRGB(14, 23, 28),
            Section = Color3.fromRGB(18, 28, 34),
            Element = Color3.fromRGB(23, 35, 42),
            Light = Color3.fromRGB(30, 45, 54),
            Hover = Color3.fromRGB(36, 53, 63),
            Line = Color3.fromRGB(23, 35, 42),
            Text = Color3.fromRGB(230, 240, 244),
            DimText = Color3.fromRGB(126, 144, 154),
            DimIcon = Color3.fromRGB(126, 144, 154),
            Accent = Color3.fromRGB(72, 200, 214)
        }),
        MakePreset("Rose", {
            Background = Color3.fromRGB(26, 17, 21),
            Section = Color3.fromRGB(32, 21, 26),
            Element = Color3.fromRGB(39, 26, 32),
            Light = Color3.fromRGB(50, 33, 41),
            Hover = Color3.fromRGB(58, 39, 48),
            Line = Color3.fromRGB(39, 26, 32),
            Text = Color3.fromRGB(245, 234, 238),
            DimText = Color3.fromRGB(154, 132, 140),
            DimIcon = Color3.fromRGB(154, 132, 140),
            Accent = Color3.fromRGB(240, 118, 150)
        })
    }

    Library.ThemeKeys = {
        "Background",
        "Section",
        "Element",
        "Light",
        "Line",
        "Text",
        "DimText"
    }

    local function DeriveTheme()
        local T = Library.Theme

        T.AccentDark = T.Accent:Lerp(Color3.new(0, 0, 0), 0.44)
        T.AccentDeep = T.Accent:Lerp(Color3.new(0, 0, 0), 0.24)
        T.Ripple = T.Accent:Lerp(Color3.new(1, 1, 1), 0.12)
        T.AccentSoft = T.Accent:Lerp(T.Background, 0.72)
    end

    DeriveTheme()

    Library.Flags = { }
    Library.SetFlags = { }
    -- callbacks run after Library:ResetSettings() so pages can redraw themselves (scale slider, theme page, ...)
    Library.ResetHooks = { }
    Library.Connections = { }
    Library.Threads = { }
    Library.ThemingStuff = { }
    Library.ThemeMap = { }
    Library.AccentGradients = { }
    Library.AccentShadows = { }
    Library.OpenFrames = { }
    Library.Windows = { }
    Library.Notifs = { }
    Library.TouchButtons = { }
    Library.TouchShields = { }
    Library.Searchables = { }
    Library.MenuKeybind = Enum.KeyCode.G
    Library.Binding = false
    Library.UserScale = 1
    -- phones/tablets: the window takes this share of the screen height (override: getgenv().CodexaMobileHeight = 0.6)
    Library.MobileHeight = (getgenv and tonumber(getgenv().CodexaMobileHeight)) or 0.75
    Library.Silent = false
    Library.ThemeDirty = false
    Library.PreloadDirty = false
    Library.PreloadClock = 0
    Library.Preloaded = setmetatable({ }, { __mode = "k" })
    Library.Animation = {
        Time = 0.25,
        Style = Enum.EasingStyle.Quart,
        Direction = Enum.EasingDirection.Out
    }

    -- Codexa:SetReduceMotion(true) makes the interface animations (almost) instant: kinder to weak executors and phones.
    Library.ReduceMotion = false

    Library.SetReduceMotion = function(Self, Bool)
        Library.ReduceMotion = Bool == true
        Library.Animation.Time = Library.ReduceMotion and 0.01 or 0.25
    end

    Library.Create = function(Self, Class, Properties)
        local Data = {
            Class = Class,
            Instance = Instance.new(Class)
        }

        for Property, Value in Properties do
            if Property == "Name" then
                Data.Instance.Name = "\0"
                continue
            end

            Data.Instance[Property] = Value
        end

        if Class == "ImageLabel" or Class == "ImageButton" then
            Library.PreloadDirty = true
        end

        if Library.SeedBaseline then
            Library:SeedBaseline(Data.Instance)
        end

        return setmetatable(Data, Library)
    end

    Library.PreloadAll = function(Self)
        local Roots = {
            Library.Holder,
            Library.PopupHolder,
            Library.UnusedHolder
        }

        local Assets = { }

        for _, Root in Roots do
            if not Root or not Root.Instance then continue end

            for _, Child in Root.Instance:GetDescendants() do
                if Library.Preloaded[Child] then continue end
                if not Child:IsA("ImageLabel") and not Child:IsA("ImageButton") then continue end
                if Child.Image == "" then continue end

                Library.Preloaded[Child] = true
                table.insert(Assets, Child)
            end
        end

        if #Assets == 0 then return end

        Library:Thread(function()
            pcall(function()
                ContentProvider:PreloadAsync(Assets)
            end)
        end)
    end

    Library.Connect = function(Self, Signal, Callback)
        local Connection

        if type(Signal) == "string" and Self.Instance then
            local IsClick = Signal == "MouseButton1Down" or Signal == "MouseButton1Click"

            if IsMobile and IsClick and Self.Instance:IsA("GuiButton") then
                local LastFire = 0

                local function Fire(Input)
                    local Now = os.clock()
                    if Now - LastFire < 0.25 then return end
                    LastFire = Now
                    Callback(Input)
                end

                table.insert(Library.TouchButtons, {
                    Instance = Self.Instance,
                    Fire = Fire
                })

                Connection = Self.Instance.Activated:Connect(function(Input)
                    Fire(Input)
                end)
            else
                Connection = Self.Instance[Signal]:Connect(Callback)
            end
        else
            Connection = Signal:Connect(Callback)
        end

        table.insert(Library.Connections, Connection)
        return Connection
    end

    Library.Thread = function(Self, Function)
        local NewThread = coroutine.create(Function)
        coroutine.resume(NewThread)
        table.insert(Library.Threads, NewThread)
        return NewThread
    end

    Library.SafeCall = function(Self, Function, ...)
        if type(Function) ~= "function" then return end

        local Success, Result = pcall(Function, ...)
        if not Success then warn(Result) end

        return Success, Result
    end

    Library.Round = function(Self, Number, Float)
        Float = Float or 1

        local Result = math.floor(Number / Float + 0.5) * Float
        local Places = math.max(0, math.ceil(-math.log(Float, 10)))

        return tonumber(string.format("%." .. Places .. "f", Result))
    end

    Library.Tween = function(Self, Properties, Info, RawItem)
        local Object = RawItem or Self.Instance

        Info = Info or TweenInfo.new(
            Library.Animation.Time,
            Library.Animation.Style,
            Library.Animation.Direction
        )

        local NewTween = TweenService:Create(Object, Info, Properties)
        NewTween:Play()

        return NewTween
    end

    Library.GetTweenProperty = function(Self, RawItem)
        local Object = RawItem or Self.Instance

        if Object:IsA("TextLabel") or Object:IsA("TextButton") or Object:IsA("TextBox") then
            return { "TextTransparency", "BackgroundTransparency" }
        elseif Object:IsA("ImageLabel") or Object:IsA("ImageButton") then
            return { "BackgroundTransparency", "ImageTransparency" }
        elseif Object:IsA("ScrollingFrame") then
            return { "BackgroundTransparency", "ScrollBarImageTransparency" }
        elseif Object:IsA("Frame") then
            return { "BackgroundTransparency" }
        elseif Object:IsA("UIStroke") then
            return { "Transparency" }
        elseif Object.ClassName == "UIShadow" then
            return { "Transparency" }
        end
    end

    Library.RestingValues = setmetatable({ }, { __mode = "k" })
    Library.Baselines = setmetatable({ }, { __mode = "k" })
    Library.FadeTokens = setmetatable({ }, { __mode = "k" })

    local function BumpFadeToken(Root)
        local Next = (Library.FadeTokens[Root] or 0) + 1
        Library.FadeTokens[Root] = Next
        return Next
    end

    local function CollectFadeable(Root)
        local Children = Root:GetDescendants()
        table.insert(Children, Root)
        return Children
    end

    local function ForEachFadeable(Children, Handler)
        for _, Child in Children do
            local Properties = Library:GetTweenProperty(Child)
            if not Properties then continue end

            for _, Property in Properties do
                Handler(Child, Property)
            end
        end
    end

    local function RestoreResting(Children)
        ForEachFadeable(Children, function(Child, Property)
            local Resting = Library:ReleaseResting(Child, Property)

            if Resting ~= nil then
                Child[Property] = Resting
            end
        end)
    end

    Library.SetBaseline = function(Self, Object, Property, Value)
        local Store = Library.Baselines[Object]

        if not Store then
            Store = { }
            Library.Baselines[Object] = Store
        end

        Store[Property] = Value
    end

    Library.SeedBaseline = function(Self, Object)
        local Properties = Library:GetTweenProperty(Object)
        if not Properties then return end

        for _, Property in Properties do
            local Store = Library.Baselines[Object]

            if not Store or Store[Property] == nil then
                Library:SetBaseline(Object, Property, Object[Property])
            end
        end
    end

    Library.CaptureResting = function(Self, Object, Property)
        local Store = Library.RestingValues[Object]

        if not Store then
            Store = { }
            Library.RestingValues[Object] = Store
        end

        if Store[Property] == nil then
            local Base = Library.Baselines[Object]
            local Known = Base and Base[Property]

            Store[Property] = Known ~= nil and Known or Object[Property]

            if Known == nil then
                Library:SetBaseline(Object, Property, Store[Property])
            end
        end

        return Store[Property]
    end

    Library.ReleaseResting = function(Self, Object, Property)
        local Store = Library.RestingValues[Object]
        if not Store then return nil end

        local Value = Store[Property]
        Store[Property] = nil

        return Value
    end

    Library.StampResting = function(Self, Object, Property, Value)
        local Store = Library.RestingValues[Object]

        if not Store then
            Store = { }
            Library.RestingValues[Object] = Store
        end

        Store[Property] = Value
        Library:SetBaseline(Object, Property, Value)
    end

    Library.HardRestore = function(Self)
        local Root = Self.Instance
        BumpFadeToken(Root)

        ForEachFadeable(CollectFadeable(Root), function(Child, Property)
            local Base = Library.Baselines[Child]
            if not Base then return end

            Library:ReleaseResting(Child, Property)

            if Base[Property] ~= nil then
                pcall(function()
                    Child[Property] = Base[Property]
                end)
            end
        end)
    end

    Library.Fade = function(Self, Property, Visibility, RawItem)
        local Object = RawItem or Self.Instance
        local Resting = Library:CaptureResting(Object, Property)
        local Target = Visibility and Resting or 1

        if Visibility then
            Object[Property] = 1
        end

        local Ok = pcall(function()
            Library:Tween({ [Property] = Target }, nil, Object)
        end)

        if not Ok then
            pcall(function()
                Object[Property] = Target
            end)
        end
    end

    Library.FadeDescendants = function(Self, Visibility, Callback)
        local Root = Self.Instance
        local Token = BumpFadeToken(Root)

        if Visibility then
            Root.Visible = true
        end

        local Children = CollectFadeable(Root)

        ForEachFadeable(Children, function(Child, Property)
            Library:Fade(Property, Visibility, Child)
        end)

        task.delay(Library.Animation.Time + 0.03, function()
            if Library.FadeTokens[Root] == Token then
                Root.Visible = Visibility
                RestoreResting(Children)
            end

            if Callback then Callback() end
        end)
    end

    Library.CancelFade = function(Self)
        BumpFadeToken(Self.Instance)
    end

    Library.ResetFade = function(Self)
        local Root = Self.Instance
        BumpFadeToken(Root)
        RestoreResting(CollectFadeable(Root))
    end

    Library.AddToTheme = function(Self, Properties)
        local Object = Self.Instance

        local ThemeData = {
            Item = Object,
            Properties = Properties
        }

        for Property, Value in Properties do
            if type(Value) == "string" then
                Object[Property] = Library.Theme[Value]
            else
                Object[Property] = Value()
            end
        end

        table.insert(Library.ThemingStuff, ThemeData)
        Library.ThemeMap[Object] = ThemeData

        return Self
    end

    Library.ChangeItemTheme = function(Self, Properties)
        local Object = Self.Instance
        if not Library.ThemeMap[Object] then return end
        Library.ThemeMap[Object].Properties = Properties
    end

    local function AccentSequence()
        return ColorSequence.new({
            ColorSequenceKeypoint.new(0, Library.Theme.Accent),
            ColorSequenceKeypoint.new(1, Library.Theme.AccentDark)
        })
    end

    Library.RegisterGradient = function(Self, Gradient)
        Gradient.Color = AccentSequence()
        table.insert(Library.AccentGradients, Gradient)
    end

    Library.ApplyThemeInstant = function(Self)
        for _, Item in Library.ThemingStuff do
            for Property, Value in Item.Properties do
                if type(Value) == "string" then
                    Item.Item[Property] = Library.Theme[Value]
                elseif type(Value) == "function" then
                    Item.Item[Property] = Value()
                end
            end
        end

        for _, Gradient in Library.AccentGradients do
            Gradient.Color = AccentSequence()
        end

        for _, Shadow in Library.AccentShadows do
            pcall(function()
                Shadow.Color = Library.Theme.Accent
            end)
        end
    end

    Library.SetAccent = function(Self, Color)
        Library.Theme.Accent = Color
        DeriveTheme()
        Library.ThemeDirty = true
    end

    Library.SetThemeColor = function(Self, Key, Color)
        Library.Theme[Key] = Color
        DeriveTheme()
        Library.ThemeDirty = true
    end

    Library.SetTheme = function(Self, Preset)
        if type(Preset) == "string" then
            for _, Entry in Library.ThemePresets do
                if Entry.Name == Preset then
                    Preset = Entry
                    break
                end
            end
        end

        if type(Preset) ~= "table" then return end

        for Key, Value in Preset do
            if Key ~= "Name" and Key ~= "Swatch" and typeof(Value) == "Color3" then
                Library.Theme[Key] = Value
            end
        end

        DeriveTheme()
        Library.ThemeDirty = true
    end

    Library.OnHover = function(Self, OnEnter, OnLeave)
        Library:Connect(Self.Instance.MouseEnter, OnEnter)
        Library:Connect(Self.Instance.MouseLeave, OnLeave)
    end

    Library.GetScreenScale = function(Self)
        if Library.UIScale and Library.UIScale.Instance then
            return Library.UIScale.Instance.Scale
        end

        return 1
    end

    local function IsOverObject(Object, At)
        local Position

        if At then
            Position = Vector2.new(At.X, At.Y)
        else
            Position = UserInputService:GetMouseLocation() - Vector2.new(0, GuiInset)
        end

        local Corner = Object.AbsolutePosition
        local Size = Object.AbsoluteSize

        return Position.X >= Corner.X
        and Position.X <= Corner.X + Size.X
        and Position.Y >= Corner.Y
        and Position.Y <= Corner.Y + Size.Y
    end

    Library.IsMouseOverFrame = function(Self, At)
        return IsOverObject(Self.Instance, At)
    end

    local function IsOverAnyPopup(At)
        for Panel in Library.TouchShields do
            if not Panel.Parent then continue end
            if not Panel.Visible then continue end
            if IsOverObject(Panel, At) then return true end
        end

        return false
    end

    Library.MakeDraggable = function(Self, Handle)
        local Gui = Self.Instance
        Handle = Handle or Gui
        Handle.Active = true

        local Dragging = false
        local DragStart
        local StartPosition
        local InputChanged

        local function Set(Input)
            local Scale = Library:GetScreenScale()
            local DragDelta = (Input.Position - DragStart) / Scale
            local NewX = StartPosition.X + DragDelta.X
            local NewY = StartPosition.Y + DragDelta.Y

            local ScreenSize = Gui.Parent.AbsoluteSize / Scale
            local GuiSize = Gui.AbsoluteSize / Scale
            local Anchor = Gui.AnchorPoint

            NewX = math.clamp(NewX, GuiSize.X * Anchor.X, ScreenSize.X - GuiSize.X * (1 - Anchor.X))
            NewY = math.clamp(NewY, GuiSize.Y * Anchor.Y, ScreenSize.Y - GuiSize.Y * (1 - Anchor.Y))

            local Info = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
            Self:Tween({ Position = UDim2.fromOffset(NewX, NewY) }, Info)
        end

        Library:Connect(Handle.InputBegan, function(Input)
            local IsClick = Input.UserInputType == Enum.UserInputType.MouseButton1
            local IsTouch = Input.UserInputType == Enum.UserInputType.Touch

            if not IsClick and not IsTouch then return end
            if IsOverAnyPopup(Input.Position) then return end

            Dragging = true
            DragStart = Input.Position

            local Scale = Library:GetScreenScale()
            local ParentSize = Gui.Parent.AbsoluteSize / Scale

            StartPosition = Vector2.new(
                Gui.Position.X.Scale * ParentSize.X + Gui.Position.X.Offset,
                Gui.Position.Y.Scale * ParentSize.Y + Gui.Position.Y.Offset
            )

            if InputChanged then return end

            InputChanged = Input.Changed:Connect(function()
                if Input.UserInputState == Enum.UserInputState.End then
                    Dragging = false
                    InputChanged:Disconnect()
                    InputChanged = nil
                end
            end)
        end)

        Library:Connect(UserInputService.InputChanged, function(Input)
            local IsMove = Input.UserInputType == Enum.UserInputType.MouseMovement
            local IsTouch = Input.UserInputType == Enum.UserInputType.Touch

            if (IsMove or IsTouch) and Dragging then
                Set(Input)
            end
        end)
    end

    Library.Unload = function(Self)
        -- last silent save so nothing changed in the final second is lost
        if Library.AutoSaveNow then
            pcall(Library.AutoSaveNow, Library)
        end

        Library.Unloaded = true

        for _, Connection in Library.Connections do
            pcall(function()
                Connection:Disconnect()
            end)
        end

        for _, Thread in Library.Threads do
            pcall(coroutine.close, Thread)
        end

        for _, Root in { Library.Holder, Library.PopupHolder, Library.UnusedHolder, Library.MobileHolder } do
            if Root then Root.Instance:Destroy() end
        end

        getgenv().codexa = nil
    end

    Library.Holder = Library:Create("ScreenGui", {
        Parent = GetHui(),
        Name = "\0",
        ZIndexBehavior = Enum.ZIndexBehavior.Global,
        ResetOnSpawn = false,
        IgnoreGuiInset = true,
        DisplayOrder = 1000
    })

    Library.PopupHolder = Library:Create("ScreenGui", {
        Parent = GetHui(),
        Name = "\0",
        ZIndexBehavior = Enum.ZIndexBehavior.Global,
        ResetOnSpawn = false,
        IgnoreGuiInset = true,
        DisplayOrder = 1001
    })

    Library.UnusedHolder = Library:Create("ScreenGui", {
        Parent = GetHui(),
        Name = "\0",
        Enabled = false,
        ResetOnSpawn = false
    })

    do
        local Probe = Library:Create("Frame", {
            Parent = Library.Holder.Instance,
            Name = "\0",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, 0),
            Size = UDim2.fromOffset(1, 1),
            BorderSizePixel = 0
        })

        task.defer(function()
            GuiInset = -Probe.Instance.AbsolutePosition.Y
            Probe.Instance:Destroy()
        end)
    end

    Library.UIScale = Library:Create("UIScale", {
        Parent = Library.Holder.Instance,
        Scale = 1
    })

    Library.PopupScale = Library:Create("UIScale", {
        Parent = Library.PopupHolder.Instance,
        Scale = 1
    })

    local function Corner(Object, Radius)
        Library:Create("UICorner", {
            Parent = Object,
            CornerRadius = UDim.new(0, Radius)
        })
    end

    local function SetRest(Object, Property, Value)
        Object[Property] = Value
        Library:StampResting(Object, Property, Value)
    end

    local function MakeFrame(Params)
        local Frame = Library:Create("Frame", {
            Parent = Params.Parent,
            Name = "\0",
            Position = Params.Pos or UDim2.fromOffset(0, 0),
            Size = Params.Size or UDim2.fromOffset(0, 0),
            AnchorPoint = Params.Anchor or Vector2.new(0, 0),
            BackgroundTransparency = Params.Color and 0 or 1,
            ZIndex = Params.Z or 1,
            ClipsDescendants = Params.Clip or false,
            BorderSizePixel = 0,
            BackgroundColor3 = Params.Color and Library.Theme[Params.Color] or Color3.new(1, 1, 1)
        })

        if Params.Color then
            Frame:AddToTheme({ BackgroundColor3 = Params.Color })
        end

        if Params.Raw then
            Frame.Instance.BackgroundColor3 = Params.Raw
            Frame.Instance.BackgroundTransparency = Params.Alpha or 0
            Library:SetBaseline(Frame.Instance, "BackgroundTransparency", Params.Alpha or 0)
        end

        if Params.Round then
            Corner(Frame.Instance, Params.Round)
        end

        return Frame
    end

    local function MakeText(Params)
        return Library:Create("TextLabel", {
            Parent = Params.Parent,
            Name = "\0",
            FontFace = Params.Bold and UiFontBold or UiFont,
            Text = Params.Text or "",
            TextSize = Params.TextSize or 15,
            TextColor3 = Library.Theme[Params.Color or "Text"],
            BackgroundTransparency = 1,
            Position = Params.Pos or UDim2.fromOffset(0, 0),
            Size = Params.Size or UDim2.fromOffset(0, 0),
            AnchorPoint = Params.Anchor or Vector2.new(0, 0),
            TextXAlignment = Params.Align or Enum.TextXAlignment.Left,
            TextTruncate = Params.Truncate and Enum.TextTruncate.AtEnd or Enum.TextTruncate.None,
            TextWrapped = Params.Wrap or false,
            ZIndex = Params.Z or 1,
            BorderSizePixel = 0
        }):AddToTheme({ TextColor3 = Params.Color or "Text" })
    end

    local function MakeImage(Params)
        local Raw = Params.Raw

        local Image = Library:Create("ImageLabel", {
            Parent = Params.Parent,
            Name = "\0",
            BackgroundTransparency = 1,
            ImageColor3 = Raw or Library.Theme[Params.Color or "DimIcon"],
            Position = Params.Pos or UDim2.fromOffset(0, 0),
            Size = Params.Size or UDim2.fromOffset(16, 16),
            AnchorPoint = Params.Anchor or Vector2.new(0, 0),
            ScaleType = Params.Fit and Enum.ScaleType.Fit or Enum.ScaleType.Stretch,
            ZIndex = Params.Z or 1,
            BorderSizePixel = 0
        })

        if not Raw then
            Image:AddToTheme({ ImageColor3 = Params.Color or "DimIcon" })
        end

        ApplyIcon(Image.Instance, Params.Icon)
        return Image
    end

    local function MakeButton(Params)
        return Library:Create("TextButton", {
            Parent = Params.Parent,
            Name = "\0",
            Text = "",
            AutoButtonColor = false,
            BackgroundTransparency = 1,
            Position = Params.Pos or UDim2.fromOffset(0, 0),
            Size = Params.Size or UDim2.new(1, 0, 1, 0),
            AnchorPoint = Params.Anchor or Vector2.new(0, 0),
            ZIndex = Params.Z or 5,
            BorderSizePixel = 0
        })
    end

    local function MakeInput(Params)
        local Input = Library:Create("TextBox", {
            Parent = Params.Parent,
            Name = "\0",
            FontFace = UiFont,
            TextColor3 = Library.Theme.Text,
            PlaceholderColor3 = Library.Theme.DimText,
            PlaceholderText = Params.Placeholder or "",
            Text = Params.Text or "",
            TextSize = Params.TextSize or 15,
            ClearTextOnFocus = false,
            CursorPosition = -1,
            BackgroundTransparency = 1,
            Position = Params.Pos or UDim2.fromOffset(0, 0),
            Size = Params.Size or UDim2.new(1, 0, 1, 0),
            TextXAlignment = Params.Align or Enum.TextXAlignment.Left,
            ZIndex = Params.Z or 6,
            BorderSizePixel = 0
        }):AddToTheme({
            TextColor3 = "Text",
            PlaceholderColor3 = "DimText"
        })

        if IsMobile then
            local Focus = MakeButton({
                Parent = Params.Parent,
                Pos = Params.Pos,
                Size = Params.Size or UDim2.new(1, 0, 1, 0),
                Z = (Params.Z or 6) + 2
            })

            Focus:Connect("MouseButton1Down", function()
                Input.Instance:CaptureFocus()
            end)
        end

        return Input
    end

    local function MakeShadow(Parent, Color, Spread, Blur, Transparency)
        local Ok, Shadow = pcall(function()
            local S = Instance.new("UIShadow")
            S.Name = "\0"
            S.Color = Color
            S.Spread = Spread
            S.BlurRadius = Blur
            S.Transparency = Transparency
            S.Parent = Parent
            return S
        end)

        if Ok and Shadow then
            Library:SetBaseline(Shadow, "Transparency", Transparency)
            return Shadow
        end

        return nil
    end

    local function MakeAccentShadow(Parent, Spread, Blur, Transparency)
        local Shadow = MakeShadow(Parent, Library.Theme.Accent, Spread, Blur, Transparency)

        if Shadow then
            table.insert(Library.AccentShadows, Shadow)
        end

        return Shadow
    end

    Library.DimCount = 0
    Library.Dims = { }

    for Index = 1, 3 do
        local Dim = Library:Create("Frame", {
            Parent = Library.UnusedHolder.Instance,
            Name = "\0",
            BackgroundColor3 = Color3.new(0, 0, 0),
            BackgroundTransparency = 1,
            Visible = false,
            Position = UDim2.fromOffset(0, 0),
            Size = UDim2.new(1, 0, 1, 0),
            ZIndex = Index == 3 and 28 or 15,
            BorderSizePixel = 0
        })

        Corner(Dim.Instance, 10)
        Library.Dims[Index] = Dim
    end

    Library.Dim = Library.Dims[1]

    Library.SetDim = function(Self, Bool)
        Library.DimCount = math.max(0, Library.DimCount + (Bool and 1 or -1))

        local Window = Library.Windows[1]
        if not Window then return end

        local Info = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
        local Shown = Library.DimCount > 0
        local Target = Shown and 0.55 or 1

        local Hosts = {
            Window.Items.Main.Instance,
            Window.Items.Rail.Instance,
            Window.Items.SubBar.Instance
        }

        for Index, Dim in Library.Dims do
            Library:StampResting(Dim.Instance, "BackgroundTransparency", Target)

            if Shown then
                Dim.Instance.Parent = Hosts[Index]
                Dim.Instance.Visible = true
            end

            Library:Tween({ BackgroundTransparency = Target }, Info, Dim.Instance)
        end

        if Shown then return end

        task.delay(0.28, function()
            if Library.DimCount > 0 then return end

            for _, Dim in Library.Dims do
                Dim.Instance.Visible = false
                Dim.Instance.Parent = Library.UnusedHolder.Instance
            end
        end)
    end

    Library.CloseAllPopups = function(Self)
        for _, Value in Library.OpenFrames do
            if Value.SetOpen then Value:SetOpen(false) end
        end
    end

    local function UpdateScale(KeepWindows)
        local Scale = Library.UserScale

        if IsMobile and workspace.CurrentCamera then
            local Viewport = workspace.CurrentCamera.ViewportSize
            local Safe = Library:GetSafeInsets()
            local AvailX = math.max(Viewport.X - Safe.Left - Safe.Right, 100)
            local AvailY = math.max(Viewport.Y - Safe.Top - Safe.Bottom, 100)
            local FitX = (AvailX * 0.96) / (Library.WindowWidth + 20)
            local FitH = (AvailY * Library.MobileHeight) / Library.WindowHeight
            local FitG = (AvailY * 0.96) / (Library.WindowHeight + 64)
            Scale = Scale * math.clamp(math.min(FitX, FitH, FitG), 0.3, 1)
        end

        local Old = Library.UIScale.Instance.Scale
        local Centers = { }

        for Index, Window in Library.Windows do
            local Root = Window.Items and Window.Items.Root
            if not Root then continue end

            local Pos = Root.Instance.Position
            local Size = Root.Instance.Size

            Centers[Index] = Vector2.new(
                (Pos.X.Offset + Size.X.Offset / 2) * Old,
                (Pos.Y.Offset + Size.Y.Offset / 2) * Old
            )
        end

        Library.UIScale.Instance.Scale = Scale
        Library.PopupScale.Instance.Scale = Scale

        if KeepWindows then return end

        if IsMobile then
            for _, Window in Library.Windows do
                if Window.Center then Window:Center() end
            end

            return
        end

        local Viewport = workspace.CurrentCamera.ViewportSize

        for Index, Window in Library.Windows do
            local Root = Window.Items and Window.Items.Root
            local Center = Centers[Index]

            if not Root or not Center then continue end

            local Size = Root.Instance.Size
            local HalfX = Size.X.Offset / 2
            local HalfY = Size.Y.Offset / 2
            local LimitX = Viewport.X / Scale
            local LimitY = Viewport.Y / Scale

            local NewX = math.clamp(Center.X / Scale - HalfX, 0, math.max(LimitX - HalfX * 2, 0))
            local NewY = math.clamp(Center.Y / Scale - HalfY, 0, math.max(LimitY - HalfY * 2, 0))

            Root.Instance.Position = UDim2.fromOffset(NewX, NewY)
        end
    end

    Library.SetUIScale = function(Self, Multiplier)
        Library.UserScale = Multiplier
        Library:CloseAllPopups()
        UpdateScale()
    end

    UpdateScale()

    Library:Connect(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"), function()
        task.wait()
        UpdateScale()
    end)

    local function IsShowing(Object)
        local Current = Object

        while Current and not Current:IsA("LayerCollector") do
            if Current:IsA("GuiObject") and not Current.Visible then
                return false
            end

            Current = Current.Parent
        end

        return Current ~= nil and Current:IsA("ScreenGui") and Current.Enabled
    end

    local function PointInside(Position, Object)
        local Corner = Object.AbsolutePosition
        local Size = Object.AbsoluteSize

        return Position.X >= Corner.X
        and Position.X <= Corner.X + Size.X
        and Position.Y >= Corner.Y
        and Position.Y <= Corner.Y + Size.Y
    end

    do
        local TouchStart

        Library:Connect(UserInputService.InputBegan, function(Input)
            if Input.UserInputType == Enum.UserInputType.Touch then
                TouchStart = Input.Position
            end
        end)

        Library:Connect(UserInputService.InputEnded, function(Input)
            if not IsMobile then return end
            if Input.UserInputType ~= Enum.UserInputType.Touch then return end
            if not TouchStart then return end

            local Delta = Input.Position - TouchStart
            if math.abs(Delta.X) > 12 or math.abs(Delta.Y) > 12 then return end

            local Position = Input.Position
            local ShieldLevel = 0

            for Panel, Level in Library.TouchShields do
                local Live = Panel:IsDescendantOf(Library.Holder.Instance)
                or Panel:IsDescendantOf(Library.PopupHolder.Instance)

                if Live and PointInside(Position, Panel) then
                    ShieldLevel = math.max(ShieldLevel, Level)
                end
            end

            local Best

            for _, Data in Library.TouchButtons do
                local Object = Data.Instance
                if not Object or not Object.Visible then continue end
                if not PointInside(Position, Object) then continue end
                if not IsShowing(Object) then continue end
                if Object.ZIndex < ShieldLevel then continue end

                if not Best or Object.ZIndex >= Best.Instance.ZIndex then
                    Best = Data
                end
            end

            if Best then Best.Fire(Input) end
        end)
    end

    local function AxisFraction(Input, Object, Axis)
        local Base = Object.AbsolutePosition[Axis]
        local Span = Object.AbsoluteSize[Axis]

        if Span == 0 then return 0 end

        return math.clamp((Input.Position[Axis] - Base) / Span, 0, 1)
    end

    local function AttachDrag(Hit, Handlers)
        local Watcher
        local Active = false
        local ActiveInput
        local Pending
        local Scroller
        local ScrollWas = true

        local function LockScroll(Bool)
            if not IsMobile then return end

            if Bool then
                Scroller = Hit.Instance:FindFirstAncestorWhichIsA("ScrollingFrame")

                if Scroller then
                    ScrollWas = Scroller.ScrollingEnabled
                    Scroller.ScrollingEnabled = false
                end
            elseif Scroller then
                Scroller.ScrollingEnabled = ScrollWas
                Scroller = nil
            end
        end

        Hit:Connect("InputBegan", function(Input)
            local IsClick = Input.UserInputType == Enum.UserInputType.MouseButton1
            local IsTouch = Input.UserInputType == Enum.UserInputType.Touch

            if not IsClick and not IsTouch then return end

            if IsMobile and IsTouch then
                -- wait to see if this is a horizontal drag (slider) or a vertical swipe (scroll)
                Pending = { Input = Input, Origin = Input.Position }
            else
                Active = true
                ActiveInput = Input
                Handlers.OnGrab(Input)
            end

            if Watcher then return end

            Watcher = Input.Changed:Connect(function()
                if Input.UserInputState ~= Enum.UserInputState.End then return end

                if Pending and Pending.Input == Input then
                    -- plain tap: set the value where the finger landed
                    Pending = nil
                    Handlers.OnGrab(Input)

                    if Handlers.OnRelease then Handlers.OnRelease() end
                elseif Active then
                    Active = false
                    ActiveInput = nil
                    LockScroll(false)

                    if Handlers.OnRelease then Handlers.OnRelease() end
                end

                Watcher:Disconnect()
                Watcher = nil
            end)
        end)

        Library:Connect(UserInputService.InputChanged, function(Input)
            local IsMove = Input.UserInputType == Enum.UserInputType.MouseMovement
            local IsTouch = Input.UserInputType == Enum.UserInputType.Touch

            if Pending and IsTouch and Input == Pending.Input then
                local Delta = Input.Position - Pending.Origin
                local AbsX = math.abs(Delta.X)
                local AbsY = math.abs(Delta.Y)

                if AbsX >= 6 and AbsX >= AbsY then
                    Pending = nil
                    Active = true
                    ActiveInput = Input
                    LockScroll(true)
                    Handlers.OnGrab(Input)
                elseif AbsY >= 8 then
                    Pending = nil
                end

                return
            end

            if not Active then return end

            if IsMove or (IsTouch and (ActiveInput == nil or Input == ActiveInput)) then
                Handlers.OnMove(Input)
            end
        end)
    end

    local function PlaceBelow(GetAnchor)
        return function(Extra)
            local Anchor = GetAnchor()
            local Scale = Library:GetScreenScale()
            local X = Anchor.AbsolutePosition.X / Scale
            local Y = Anchor.AbsolutePosition.Y + Anchor.AbsoluteSize.Y + GuiInset

            return UDim2.fromOffset(X, Y / Scale + (Extra or 0))
        end
    end

    local function PlaceBeside(GetAnchor)
        return function(Extra)
            local Anchor = GetAnchor()
            local Scale = Library:GetScreenScale()
            local Right = Anchor.AbsolutePosition.X + Anchor.AbsoluteSize.X
            local X = Right / Scale + 8
            local Y = (Anchor.AbsolutePosition.Y + GuiInset) / Scale

            return UDim2.fromOffset(X, Y + (Extra or 0))
        end
    end

    local function RetreatUp(Current)
        return UDim2.fromOffset(Current.X.Offset, Current.Y.Offset - 8)
    end

    local function RetreatLeft(Current)
        return UDim2.fromOffset(Current.X.Offset - 8, Current.Y.Offset)
    end

    local function AttachPopup(Config)
        local Popup = Config.Popup
        local Frame = Config.Frame
        local Level = Config.Level
        local Place = Config.Place
        local GetAnchor = Config.GetAnchor
        local From = Config.From or -6
        local To = Config.To or 6
        local Retreat = Config.Retreat or RetreatUp

        local KeepOpen = Config.KeepOpen or function(Value)
            return Value == Popup or Value == Popup.Host
        end

        function Popup:SetOpen(Bool)
            if Popup.Debounce then return end
            if Popup.IsOpen == Bool then return end

            Popup.IsOpen = Bool
            Popup.Debounce = true

            if Popup.OnState then Popup.OnState(Bool) end

            if Popup.Host and Popup.Host.SetChildDim then
                Popup.Host.SetChildDim(Bool)
            end

            if Bool then
                if Config.OnOpen then Config.OnOpen() end

                Frame.Instance.Parent = Library.PopupHolder.Instance
                Frame.Instance.Position = Place(From)
                Frame.Instance.Visible = true
                Library.TouchShields[Frame.Instance] = Level
                Library:SetDim(true)
                Frame:Tween({ Position = Place(To) })

                for _, Value in Library.OpenFrames do
                    if not KeepOpen(Value) then
                        Value:SetOpen(false)
                    end
                end

                Library.OpenFrames[Popup] = Popup

                Frame:FadeDescendants(true, function()
                    Popup.Debounce = false
                end)
            else
                if Config.OnClose then Config.OnClose() end

                Library.OpenFrames[Popup] = nil
                Library:SetDim(false)
                Frame:Tween({ Position = Retreat(Frame.Instance.Position) })

                Frame:FadeDescendants(false, function()
                    Popup.Debounce = false
                    if Popup.IsOpen then return end
                    Library.TouchShields[Frame.Instance] = nil
                    Frame.Instance.Parent = Library.UnusedHolder.Instance
                end)
            end
        end

        Library:Connect(UserInputService.InputBegan, function(Input)
            local IsClick = Input.UserInputType == Enum.UserInputType.MouseButton1
            local IsTouch = Input.UserInputType == Enum.UserInputType.Touch

            if not IsClick and not IsTouch then return end
            if not Popup.IsOpen then return end
            if Config.HoldOpen and Config.HoldOpen() then return end
            if Frame:IsMouseOverFrame(Input.Position) then return end
            if IsOverObject(GetAnchor(), Input.Position) then return end

            Popup:SetOpen(false)
        end)

        return Popup
    end

    local function MakeAccentRow(Params)
        local Z = Params.Z

        local Row = MakeFrame({
            Parent = Params.Parent,
            Pos = Params.Pos,
            Size = Params.Size,
            Color = Params.Color or "Section",
            Round = 5,
            Z = Z
        })

        SetRest(Row.Instance, "BackgroundTransparency", 1)

        local Line = MakeFrame({
            Parent = Row.Instance,
            Anchor = Vector2.new(0, 0.5),
            Pos = UDim2.new(0, Params.LineX, 0.5, 0),
            Size = UDim2.fromOffset(3, 0),
            Color = "Accent",
            Round = 4,
            Z = Z + 1
        })

        local Shadow = MakeAccentShadow(
            Line.Instance,
            UDim2.fromOffset(3, 15),
            UDim.new(0, 10),
            0
        )

        if Shadow then
            SetRest(Shadow, "Transparency", 1)
        end

        local Label = MakeText({
            Parent = Row.Instance,
            Text = Params.Text,
            TextSize = Params.TextSize,
            Pos = UDim2.fromOffset(Params.TextX, 0),
            Size = Params.LabelSize,
            Color = "DimText",
            Truncate = true,
            Z = Z + 1
        })

        local Hit = MakeButton({
            Parent = Row.Instance,
            Z = Z + 2
        })

        local function SetActive(Active, Instant)
            Library:StampResting(Row.Instance, "BackgroundTransparency", Active and 0 or 1)
            Label:ChangeItemTheme({ TextColor3 = Active and "Text" or "DimText" })

            local Info = Instant and TweenInfo.new(0) or nil
            local Color = Active and Library.Theme.Text or Library.Theme.DimText
            local TextX = Active and Params.TextActiveX or Params.TextX

            Library:Tween({ BackgroundTransparency = Active and 0 or 1 }, Info, Row.Instance)
            Library:Tween({ Size = UDim2.fromOffset(3, Active and Params.LineH or 0) }, Info, Line.Instance)
            Library:Tween({
                TextColor3 = Color,
                Position = UDim2.fromOffset(TextX, 0)
            }, Info, Label.Instance)

            if not Shadow then return end

            Library:StampResting(Shadow, "Transparency", Active and 0 or 1)

            if Params.SnapShadow or Instant then
                Shadow.Transparency = Active and 0 or 1
            else
                Library:Tween({ Transparency = Active and 0 or 1 }, Info, Shadow)
            end
        end

        return {
            Row = Row,
            Line = Line,
            Label = Label,
            Hit = Hit,
            Shadow = Shadow,
            SetActive = SetActive
        }
    end

    -- Tags and risk notices ---------------------------------------------------------------------------------------------
    -- A tag is a small colored badge: Dropdown { Tags = { Banana = "New", Cherry = { Text = "Risky", Level = "warning" } } },
    -- Toggle { Tag = "Beta" } or Toggle { Risk = "danger" }. A tag with Level = "warning" or "danger" (or a Notice text) also
    -- shows a notice inside the window the moment the user switches that feature on / picks that option.
    Library.TagStyles = {
        new = { Text = "New", Color = Color3.fromRGB(72, 214, 168) },
        beta = { Text = "Beta", Color = Color3.fromRGB(96, 170, 255) },
        hot = { Text = "Hot", Color = Color3.fromRGB(245, 130, 120) },
        safe = { Text = "Safe", Color = Color3.fromRGB(72, 214, 168) },
        risky = { Text = "Risky", Color = Color3.fromRGB(255, 170, 60), Level = "warning" },
        ["ban risk"] = { Text = "Ban risk", Color = Color3.fromRGB(235, 87, 87), Level = "danger" },
        danger = { Text = "Danger", Color = Color3.fromRGB(235, 87, 87), Level = "danger" }
    }

    Library.NoticeLevels = {
        info = { Color = Color3.fromRGB(96, 170, 255), Icon = "info", Title = "Heads up" },
        success = { Color = Color3.fromRGB(72, 214, 168), Icon = "circle-check", Title = "Done" },
        warning = { Color = Color3.fromRGB(255, 170, 60), Icon = "triangle-alert", Title = "Risky feature" },
        danger = { Color = Color3.fromRGB(235, 87, 87), Icon = "shield-alert", Title = "High ban risk" }
    }

    local RiskTexts = {
        warning = "This feature can get your account flagged. Use it carefully.",
        danger = "High chance of a ban. If you use it, use an alt account, never your main."
    }

    -- a tag can be "New", { Text = "Risky", Color = Color3.new(...), Level = "warning", Notice = "..." } or nil
    local function ResolveTag(Spec)
        if Spec == nil or Spec == false then return nil end

        local Tag = type(Spec) == "table" and Spec or { Text = tostring(Spec) }
        local Name = tostring(Tag.Text or Tag.Name or "")
        local Style = Library.TagStyles[string.lower(Name)]

        if Name == "" then return nil end

        return {
            Text = Style and Style.Text or Name,
            Color = Tag.Color or (Style and Style.Color) or Library.Theme.Accent,
            Level = Tag.Level or (Style and Style.Level),
            Notice = Tag.Notice,
            NoticeTitle = Tag.NoticeTitle
        }
    end

    -- a color as Color3, or "#RRGGBB" (anything else gives nil)
    local function ToColor3(Value)
        if typeof(Value) == "Color3" then return Value end

        if type(Value) == "string" then
            local Ok, Color = pcall(Color3.fromHex, Value)

            if Ok then return Color end
        end

        return nil
    end

    local function ColorsMatch(A, B)
        return math.abs(A.R - B.R) < 0.006 and math.abs(A.G - B.G) < 0.006 and math.abs(A.B - B.B) < 0.006
    end

    -- the same colors, with a name: Dropdown { Colors = { Red = Color3.fromRGB(235, 87, 87) } } shows a dot beside each name
    Library.AccentColors = {
        { Name = "Violet", Color = Color3.fromRGB(179, 165, 255) },
        { Name = "Indigo", Color = Color3.fromRGB(120, 132, 255) },
        { Name = "Blue", Color = Color3.fromRGB(96, 170, 255) },
        { Name = "Cyan", Color = Color3.fromRGB(72, 200, 214) },
        { Name = "Mint", Color = Color3.fromRGB(72, 214, 168) },
        { Name = "Lime", Color = Color3.fromRGB(150, 220, 90) },
        { Name = "Yellow", Color = Color3.fromRGB(255, 214, 90) },
        { Name = "Orange", Color = Color3.fromRGB(255, 170, 60) },
        { Name = "Coral", Color = Color3.fromRGB(245, 130, 120) },
        { Name = "Red", Color = Color3.fromRGB(235, 87, 87) },
        { Name = "Pink", Color = Color3.fromRGB(240, 118, 150) }
    }

    local function MakeDot(Parent, Color, Size, Pos, Anchor, Z)
        local Dot = MakeFrame({
            Parent = Parent,
            Anchor = Anchor,
            Pos = Pos,
            Size = UDim2.fromOffset(Size, Size),
            Raw = Color,
            Round = 20,
            Z = Z
        })

        Library:Create("UIStroke", {
            Parent = Dot.Instance,
            Color = Color3.new(1, 1, 1),
            Thickness = 1,
            Transparency = 0.82
        })

        return Dot
    end

    local function MakeTag(Parent, Tag, Z, Pos, Anchor)
        local Shown = string.upper(Tag.Text)
        local Width = math.ceil(MeasureText(Shown, 11, 200, UiFontBold).X) + 12

        local Pill = MakeFrame({
            Parent = Parent,
            Anchor = Anchor,
            Pos = Pos,
            Size = UDim2.fromOffset(Width, 16),
            Raw = Tag.Color,
            Alpha = 0.84,
            Round = 8,
            Z = Z
        })

        local Label = MakeText({
            Parent = Pill.Instance,
            Text = Shown,
            TextSize = 11,
            Bold = true,
            Size = UDim2.new(1, 0, 1, 0),
            Align = Enum.TextXAlignment.Center,
            Z = Z + 1
        })

        Label.Instance.TextColor3 = Tag.Color
        Label:ChangeItemTheme({ })

        return Pill, Width
    end

    -- shows the warning inside the window of this section (or a normal notification when the menu is closed)
    local function ShowRisk(Section, Name, Level, Text, Title)
        if Library.Silent or Library.AutoLoading then return end

        Level = Library.NoticeLevels[Level] and Level or "warning"

        local Style = Library.NoticeLevels[Level]
        local Window = Section.SubTab and Section.SubTab.Window

        local Payload = {
            Level = Level,
            Title = Title or (Name .. (Level == "danger" and " - high ban risk" or " - risky")),
            Text = Text or RiskTexts[Level] or RiskTexts.warning,
            Key = "risk:" .. tostring(Name)
        }

        if Window and Window.Notice and Window.IsOpen and not Window.BodyHidden then
            Window:Notice(Payload)
        else
            Library:Notification({
                Name = Payload.Title,
                Description = Payload.Text,
                Icon = Style.Icon,
                Color = Style.Color,
                Duration = 7
            })
        end
    end

    local function MakeOptionPopup(GetAnchor, Level, WidthOverride)
        Level = Level or 40

        local Popup = {
            IsOpen = false,
            Debounce = false,
            Order = { },
            Host = nil,
            OnPick = function() end
        }

        local Items = { }
        local RowHeight = 30
        local SearchHeight = 30

        Items.Frame = MakeFrame({
            Parent = Library.UnusedHolder.Instance,
            Size = UDim2.fromOffset(150, 0),
            Color = "Element",
            Round = 6,
            Clip = true,
            Z = Level
        })

        Items.Frame.Instance.Visible = false

        Items.SearchHolder = MakeFrame({
            Parent = Items.Frame.Instance,
            Size = UDim2.new(1, 0, 0, SearchHeight),
            Color = "Element",
            Z = Level + 5
        })

        Items.SearchHolder.Instance.Visible = false

        MakeImage({
            Parent = Items.SearchHolder.Instance,
            Icon = "search",
            Pos = UDim2.fromOffset(9, (SearchHeight - 13) / 2),
            Size = UDim2.fromOffset(13, 13),
            Color = "DimText",
            Z = Level + 7
        })

        Items.Search = MakeInput({
            Parent = Items.SearchHolder.Instance,
            Placeholder = "Search...",
            Pos = UDim2.fromOffset(27, 0),
            Size = UDim2.new(1, -32, 1, 0),
            TextSize = 14,
            Z = Level + 6
        })

        MakeFrame({
            Parent = Items.SearchHolder.Instance,
            Pos = UDim2.new(0, 6, 1, -1),
            Size = UDim2.new(1, -12, 0, 1),
            Color = "Line",
            Z = Level + 6
        })

        Items.Scroll = Library:Create("ScrollingFrame", {
            Parent = Items.Frame.Instance,
            Name = "\0",
            BackgroundTransparency = 1,
            ScrollBarThickness = 0,
            ScrollBarImageTransparency = 1,
            Selectable = false,
            Active = true,
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            CanvasSize = UDim2.fromOffset(0, 0),
            Size = UDim2.new(1, 0, 1, 0),
            ZIndex = Level + 4,
            BorderSizePixel = 0
        })

        Library:Create("UIListLayout", {
            Parent = Items.Scroll.Instance,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 3)
        })

        Library:Create("UIPadding", {
            Parent = Items.Scroll.Instance,
            PaddingTop = UDim.new(0, 4),
            PaddingBottom = UDim.new(0, 4),
            PaddingLeft = UDim.new(0, 4),
            PaddingRight = UDim.new(0, 4)
        })

        Popup.Items = Items

        local function ApplySearch(Query)
            Query = string.lower(Query)

            for _, Data in Popup.Order do
                local Match = Query == ""
                or string.find(string.lower(Data.Name), Query, 1, true) ~= nil

                Data.Row.Instance.Visible = Match
            end
        end

        Library:Connect(Items.Search.Instance:GetPropertyChangedSignal("Text"), function()
            ApplySearch(Items.Search.Instance.Text)
        end)

        function Popup:AddRow(Text, TagSpec, ColorSpec)
            local Tag = ResolveTag(TagSpec)
            local Dot = ToColor3(ColorSpec)
            local TextX = Dot and 36 or 11

            local Built = MakeAccentRow({
                Parent = Items.Scroll.Instance,
                Size = UDim2.new(1, -4, 0, RowHeight - 4),
                Text = Text,
                TextSize = 14,
                LabelSize = UDim2.new(1, -(TextX + 9), 1, 0),
                LineX = 8,
                LineH = 16,
                TextX = TextX,
                TextActiveX = TextX + 9,
                Z = Level + 1
            })

            if Dot then
                MakeDot(Built.Row.Instance, Dot, 14, UDim2.new(0, 17, 0.5, 0), Vector2.new(0, 0.5), Level + 2)
            end

            local Data = {
                Name = Text,
                Selected = false,
                Row = Built.Row,
                Tag = Tag
            }

            if Tag then
                local _, TagW = MakeTag(Built.Row.Instance, Tag, Level + 2, UDim2.new(1, -8, 0.5, 0), Vector2.new(1, 0.5))

                Built.Label.Instance.Size = UDim2.new(1, -(TextX + TagW + 16), 1, 0)
            end

            function Data:Set(Active, Instant)
                Data.Selected = Active
                Built.SetActive(Active, Instant)
            end

            Built.Row:OnHover(function()
                if Data.Selected then return end
                Library:Tween({ BackgroundTransparency = 0.7 }, nil, Built.Row.Instance)
            end, function()
                if Data.Selected then return end
                Library:Tween({ BackgroundTransparency = 1 }, nil, Built.Row.Instance)
            end)

            Built.Hit:Connect("MouseButton1Down", function()
                Popup.OnPick(Data)
            end)

            table.insert(Popup.Order, Data)
            return Data
        end

        function Popup:Clear()
            for _, Data in Popup.Order do
                Data.Row.Instance:Destroy()
            end

            Popup.Order = { }
        end

        return AttachPopup({
            Popup = Popup,
            Frame = Items.Frame,
            Level = Level,
            GetAnchor = GetAnchor,
            Place = PlaceBelow(GetAnchor),
            OnOpen = function()
                local Anchor = GetAnchor()
                local Scale = Library:GetScreenScale()
                local ShowSearch = #Popup.Order > 8
                local Width = WidthOverride or (Anchor.AbsoluteSize.X / Scale)
                local ListHeight = math.min(#Popup.Order * RowHeight + 8, 168)

                Items.Search.Instance.Text = ""
                ApplySearch("")

                Items.SearchHolder.Instance.Visible = ShowSearch

                if ShowSearch then
                    Items.Scroll.Instance.Position = UDim2.fromOffset(0, SearchHeight)
                    Items.Scroll.Instance.Size = UDim2.new(1, 0, 1, -SearchHeight)
                    Items.Frame.Instance.Size = UDim2.fromOffset(Width, ListHeight + SearchHeight)
                else
                    Items.Scroll.Instance.Position = UDim2.fromOffset(0, 0)
                    Items.Scroll.Instance.Size = UDim2.new(1, 0, 1, 0)
                    Items.Frame.Instance.Size = UDim2.fromOffset(Width, ListHeight)
                end
            end,
            OnClose = function()
                Items.Search.Instance.Text = ""
            end
        })
    end

    local function MakeSwatch(Parent, RightOffset, Default, Z)
        local Swatch = { }
        local Base = Z or 3

        Swatch.Halo = MakeFrame({
            Parent = Parent,
            Anchor = Vector2.new(1, 0.5),
            Pos = UDim2.new(1, RightOffset, 0.5, 0),
            Size = UDim2.fromOffset(22, 22),
            Round = 20,
            Z = Base
        })

        Swatch.Halo.Instance.BackgroundColor3 = Default
        SetRest(Swatch.Halo.Instance, "BackgroundTransparency", 0.72)

        Swatch.Core = MakeFrame({
            Parent = Swatch.Halo.Instance,
            Anchor = Vector2.new(0.5, 0.5),
            Pos = UDim2.new(0.5, 0, 0.5, 0),
            Size = UDim2.fromOffset(12, 12),
            Raw = Default,
            Round = 20,
            Z = Base + 1
        })

        Swatch.Shadow = MakeShadow(
            Swatch.Core.Instance,
            Default,
            UDim2.fromOffset(0, 0),
            UDim.new(0, 6),
            0.35
        )

        Swatch.Hit = MakeButton({
            Parent = Swatch.Halo.Instance,
            Z = Base + 2
        })

        function Swatch:SetColor(Color, Alpha)
            Alpha = Alpha or 0

            Library:StampResting(Swatch.Core.Instance, "BackgroundTransparency", Alpha)
            Library:StampResting(Swatch.Halo.Instance, "BackgroundTransparency", 0.72)

            Swatch.Halo:Tween({ BackgroundColor3 = Color })
            Swatch.Core:Tween({
                BackgroundColor3 = Color,
                BackgroundTransparency = Alpha
            })

            if Swatch.Shadow then
                pcall(function()
                    Swatch.Shadow.Color = Color
                end)
            end
        end

        return Swatch
    end

    local function MakeColorPopup(GetAnchor, Title, Default, DefaultAlpha, OnChanged)
        local Picker = {
            Hue = 0,
            Saturation = 0,
            Value = 1,
            Transparency = DefaultAlpha or 0,
            Color = Color3.new(1, 1, 1),
            IsOpen = false,
            Debounce = false
        }

        local Items = { }
        local Level = 120
        local Field = 150
        local PanelW = Field + 32
        local CursorSize = 14
        local CursorThickness = 2

        Items.Window = MakeFrame({
            Parent = Library.UnusedHolder.Instance,
            Size = UDim2.fromOffset(PanelW, Field + 110),
            Color = "Section",
            Round = 8,
            Z = Level
        })

        Items.Window.Instance.Visible = false

        Items.Field = Library:Create("ImageButton", {
            Parent = Items.Window.Instance,
            Name = "\0",
            AutoButtonColor = false,
            BackgroundColor3 = Color3.fromRGB(255, 0, 0),
            Position = UDim2.fromOffset(16, 16),
            Size = UDim2.fromOffset(Field, Field),
            ZIndex = Level + 1,
            BorderSizePixel = 0
        })

        Corner(Items.Field.Instance, 8)

        Items.Tint = MakeFrame({
            Parent = Items.Field.Instance,
            Size = UDim2.new(1, 0, 1, 0),
            Raw = Color3.new(1, 1, 1),
            Round = 8,
            Z = Level + 2
        })

        Library:Create("UIGradient", {
            Parent = Items.Tint.Instance,
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 0),
                NumberSequenceKeypoint.new(1, 1)
            })
        })

        Items.Shade = MakeFrame({
            Parent = Items.Field.Instance,
            Size = UDim2.new(1, 0, 1, 0),
            Raw = Color3.new(0, 0, 0),
            Round = 8,
            Z = Level + 3
        })

        Library:Create("UIGradient", {
            Parent = Items.Shade.Instance,
            Rotation = 90,
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 1),
                NumberSequenceKeypoint.new(1, 0)
            })
        })

        local function MakeCursor(Parent, Pos, Z)
            local Cursor = MakeFrame({
                Parent = Parent,
                Anchor = Vector2.new(0.5, 0.5),
                Pos = Pos,
                Size = UDim2.fromOffset(CursorSize, CursorSize),
                Raw = Color3.new(1, 1, 1),
                Alpha = 1,
                Round = 20,
                Z = Z
            })

            Library:Create("UIStroke", {
                Parent = Cursor.Instance,
                Color = Color3.new(1, 1, 1),
                Thickness = CursorThickness
            })

            return Cursor
        end

        Items.FieldCursor = MakeCursor(
            Items.Field.Instance,
            UDim2.new(0.5, 0, 0.5, 0),
            Level + 4
        )

        local function MakeBar(Y)
            local Bar = Library:Create("ImageButton", {
                Parent = Items.Window.Instance,
                Name = "\0",
                AutoButtonColor = false,
                Position = UDim2.fromOffset(16, Y),
                Size = UDim2.fromOffset(Field, 10),
                ZIndex = Level + 1,
                BorderSizePixel = 0,
                BackgroundColor3 = Color3.new(1, 1, 1)
            })

            Corner(Bar.Instance, 5)

            local Cursor = MakeCursor(
                Bar.Instance,
                UDim2.new(1, 0, 0.5, 0),
                Level + 3
            )

            return Bar, Cursor
        end

        Items.HueBar, Items.HueCursor = MakeBar(Field + 30)

        Library:Create("UIGradient", {
            Parent = Items.HueBar.Instance,
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 0, 0)),
                ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 255, 0)),
                ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0, 255, 0)),
                ColorSequenceKeypoint.new(0.5, Color3.fromRGB(0, 255, 255)),
                ColorSequenceKeypoint.new(0.67, Color3.fromRGB(0, 0, 255)),
                ColorSequenceKeypoint.new(0.83, Color3.fromRGB(255, 0, 255)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 0, 0))
            })
        })

        Items.AlphaBar, Items.AlphaCursor = MakeBar(Field + 50)

        local AlphaGradient = Library:Create("UIGradient", {
            Parent = Items.AlphaBar.Instance,
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 0),
                NumberSequenceKeypoint.new(1, 1)
            })
        })

        Items.Hex = MakeFrame({
            Parent = Items.Window.Instance,
            Pos = UDim2.fromOffset(16, Field + 72),
            Size = UDim2.fromOffset(Field, 26),
            Color = "Element",
            Round = 5,
            Clip = true,
            Z = Level + 1
        })

        Items.HexInput = MakeInput({
            Parent = Items.Hex.Instance,
            Text = "#FFFFFF",
            Placeholder = "#FFFFFF",
            Pos = UDim2.fromOffset(9, 0),
            Size = UDim2.new(1, -18, 1, 0),
            TextSize = 14,
            Z = Level + 2
        })

        local Grabbing = nil
        local SlideInfo = TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)

        local function Refresh(Instant)
            Picker.Color = Color3.fromHSV(Picker.Hue, Picker.Saturation, Picker.Value)

            local Pure = Color3.fromHSV(Picker.Hue, 1, 1)
            local Info = Instant and TweenInfo.new(0) or SlideInfo

            AlphaGradient.Instance.Color = ColorSequence.new(Picker.Color)
            Library:Tween({ BackgroundColor3 = Pure }, Info, Items.Field.Instance)

            Library:Tween({
                Position = UDim2.new(Picker.Saturation, 0, 1 - Picker.Value, 0)
            }, Info, Items.FieldCursor.Instance)

            Library:Tween({ Position = UDim2.new(Picker.Hue, 0, 0.5, 0) }, Info, Items.HueCursor.Instance)
            Library:Tween({ Position = UDim2.new(Picker.Transparency, 0, 0.5, 0) }, Info, Items.AlphaCursor.Instance)

            if not Items.HexInput.Instance:IsFocused() then
                Items.HexInput.Instance.Text = "#" .. string.upper(Picker.Color:ToHex())
            end

            Library:SafeCall(OnChanged, Picker.Color, Picker.Transparency)
        end

        function Picker:Set(Color, Alpha, Silent)
            if type(Color) == "table" then
                Color = Color3.fromRGB(Color[1], Color[2], Color[3])
            end

            if type(Color) == "string" then
                Color = Color3.fromHex(Color)
            end

            Picker.Hue, Picker.Saturation, Picker.Value = Color:ToHSV()
            Picker.Transparency = Alpha or Picker.Transparency or 0

            if Silent then
                Picker.Color = Color3.fromHSV(Picker.Hue, Picker.Saturation, Picker.Value)
                return
            end

            Refresh(true)
        end

        local function Slide(Input)
            if Grabbing == "Field" then
                Picker.Saturation = AxisFraction(Input, Items.Field.Instance, "X")
                Picker.Value = 1 - AxisFraction(Input, Items.Field.Instance, "Y")
            elseif Grabbing == "Hue" then
                Picker.Hue = AxisFraction(Input, Items.HueBar.Instance, "X")
            elseif Grabbing == "Alpha" then
                Picker.Transparency = AxisFraction(Input, Items.AlphaBar.Instance, "X")
            else
                return
            end

            Refresh()
        end

        local function Grabber(Object, Mode)
            local Watcher

            Library:Connect(Object.InputBegan, function(Input)
                local IsClick = Input.UserInputType == Enum.UserInputType.MouseButton1
                local IsTouch = Input.UserInputType == Enum.UserInputType.Touch

                if not IsClick and not IsTouch then return end

                Grabbing = Mode
                Slide(Input)

                if Watcher then return end

                Watcher = Input.Changed:Connect(function()
                    if Input.UserInputState == Enum.UserInputState.End then
                        if Grabbing == Mode then Grabbing = nil end
                        Watcher:Disconnect()
                        Watcher = nil
                    end
                end)
            end)
        end

        Grabber(Items.Field.Instance, "Field")
        Grabber(Items.HueBar.Instance, "Hue")
        Grabber(Items.AlphaBar.Instance, "Alpha")

        Library:Connect(UserInputService.InputChanged, function(Input)
            local IsMove = Input.UserInputType == Enum.UserInputType.MouseMovement
            local IsTouch = Input.UserInputType == Enum.UserInputType.Touch

            if (IsMove or IsTouch) and Grabbing then
                Slide(Input)
            end
        end)

        Items.HexInput:Connect("FocusLost", function()
            local Text = string.gsub(Items.HexInput.Instance.Text, "#", "")

            local Ok, Color = pcall(function()
                return Color3.fromHex(Text)
            end)

            if Ok and Color then
                Picker:Set(Color, Picker.Transparency)
            else
                Refresh(true)
            end
        end)

        AttachPopup({
            Popup = Picker,
            Frame = Items.Window,
            Level = Level,
            GetAnchor = GetAnchor,
            Place = PlaceBeside(GetAnchor)
        })

        Picker:Set(Default or Library.Theme.Accent, Picker.Transparency)
        return Picker
    end

    local function KeyName(Key)
        if not Key then return "None" end

        local Text = tostring(Key)
        Text = string.gsub(Text, "Enum.KeyCode.", "")
        Text = string.gsub(Text, "Enum.UserInputType.", "")

        return Text
    end

    local function ParseKey(Value)
        if type(Value) ~= "string" or Value == "None" then
            return nil
        end

        local Name = string.gsub(Value, "Enum.KeyCode.", "")
        Name = string.gsub(Name, "Enum.UserInputType.", "")

        local Ok, Key = pcall(function()
            return Enum.KeyCode[Name]
        end)

        if Ok and Key then return Key end

        return nil
    end

    local function CaptureKey(State, Display, OnPicked)
        if State.Picking then return end

        State.Picking = true
        Library.Binding = true
        Display.Text = ". . ."

        task.wait()

        local Connection

        Connection = UserInputService.InputBegan:Connect(function(Input)
            if Input.UserInputType == Enum.UserInputType.MouseMovement then return end

            Connection:Disconnect()

            local IsBack = Input.KeyCode == Enum.KeyCode.Backspace
            local IsEsc = Input.KeyCode == Enum.KeyCode.Escape

            if IsBack or IsEsc then
                OnPicked(nil)
            elseif Input.UserInputType == Enum.UserInputType.Keyboard then
                OnPicked(Input.KeyCode)
            else
                OnPicked(Input.UserInputType)
            end

            task.defer(function()
                Library.Binding = false
            end)
        end)
    end

    local function KeyMatches(Input, Key)
        return Input.KeyCode == Key or Input.UserInputType == Key
    end

    -- Codexa:Dialog({ ... }) is a small modal confirm box.
    --   Title, Content, Icon       what it says (Icon is a lucide name or an asset id)
    --   ConfirmText, CancelText    button labels ("Confirm" / "Cancel" by default)
    --   Danger = true              red confirm button, for things that cannot be undone
    --   ShowCancel = false         only the confirm button (a plain "OK" box)
    --   OnConfirm, OnCancel        callbacks; closing it any other way (tap outside, Escape, menu key) counts as cancel
    -- returns a handle with :Close(), :IsOpen() and .Resolved
    local DialogDanger = Color3.fromRGB(235, 87, 87)

    Library.Dialog = function(Self, Params)
        Params = Params or { }

        if Library.Unloaded or not Library.PopupHolder then return end

        -- one dialog at a time: a second call while one is open is ignored, so a double tap cannot stack them
        if Library.ActiveDialog and not Library.ActiveDialog.Resolved then
            return Library.ActiveDialog
        end

        local Title = Params.Title or Params.Name or "Are you sure?"
        local Content = Params.Content or Params.Description or ""
        local Danger = Params.Danger == true
        local Icon = Params.Icon or (Danger and "triangle-alert" or "info")
        local ConfirmText = Params.ConfirmText or "Confirm"
        local CancelText = Params.CancelText or "Cancel"
        local ShowCancel = Params.ShowCancel ~= false
        local OnConfirm = Params.OnConfirm or Params.Callback
        local OnCancel = Params.OnCancel
        local Tone = Danger and DialogDanger or Library.Theme.Accent

        local W = 310
        local Pad = 20
        local ButtonH = 34
        local Bounds = Vector2.new(0, 0)

        if Content ~= "" then
            Bounds = MeasureText(Content, 14, W - Pad * 2, UiFont)
        end

        local ButtonsY = Content ~= "" and math.ceil(54 + Bounds.Y + 18) or 56
        local H = ButtonsY + ButtonH + Pad

        local Dialog = { Resolved = false }
        local State = { IsOpen = false, Debounce = false }
        local Connections = { }
        local OpenedAt = 0

        -- invisible full-screen layer under the box: it swallows the taps and clicks meant for the menu behind it
        local Blocker = MakeFrame({
            Parent = Library.PopupHolder.Instance,
            Size = UDim2.new(1, 0, 1, 0),
            Z = 89
        })

        Blocker.Instance.Active = true

        local Frame = MakeFrame({
            Parent = Library.UnusedHolder.Instance,
            Size = UDim2.fromOffset(W, H),
            Color = "Section",
            Round = 12,
            Z = 90
        })

        Frame.Instance.Visible = false

        Library:Create("UIStroke", {
            Parent = Frame.Instance,
            Color = Library.Theme.Element,
            Thickness = 1
        }):AddToTheme({ Color = "Element" })

        MakeImage({
            Parent = Frame.Instance,
            Icon = Icon,
            Pos = UDim2.fromOffset(Pad, 17),
            Size = UDim2.fromOffset(20, 20),
            Raw = Tone,
            Fit = true,
            Z = 91
        })

        MakeText({
            Parent = Frame.Instance,
            Text = Title,
            TextSize = 16,
            Bold = true,
            Pos = UDim2.fromOffset(Pad + 30, 17),
            Size = UDim2.new(1, -(Pad * 2 + 30), 0, 20),
            Color = "Text",
            Truncate = true,
            Z = 91
        })

        if Content ~= "" then
            local Body = MakeText({
                Parent = Frame.Instance,
                Text = Content,
                TextSize = 14,
                Pos = UDim2.fromOffset(Pad, 50),
                Size = UDim2.new(1, -Pad * 2, 0, Bounds.Y + 4),
                Color = "DimText",
                Wrap = true,
                Z = 91
            })

            Body.Instance.TextYAlignment = Enum.TextYAlignment.Top
        end

        local function MakeDialogButton(X, Width, Text, Fill, TextColor, OnTap)
            local Themed = type(Fill) == "string"

            local Button = MakeFrame({
                Parent = Frame.Instance,
                Pos = UDim2.fromOffset(X, ButtonsY),
                Size = UDim2.fromOffset(Width, ButtonH),
                Color = Themed and Fill or nil,
                Raw = (not Themed) and Fill or nil,
                Round = 7,
                Clip = true,
                Z = 91
            })

            local function Resting()
                return Themed and Library.Theme[Fill] or Fill
            end

            local function Hovered()
                if not Themed then return Fill:Lerp(Color3.new(1, 1, 1), 0.14) end
                if Fill == "Accent" then return Library.Theme.Ripple end

                return Library.Theme.Hover
            end

            Button:OnHover(function()
                Button:Tween({ BackgroundColor3 = Hovered() })
            end, function()
                Button:Tween({ BackgroundColor3 = Resting() })
            end)

            MakeText({
                Parent = Button.Instance,
                Text = Text,
                TextSize = 14,
                Size = UDim2.new(1, 0, 1, 0),
                Color = TextColor,
                Align = Enum.TextXAlignment.Center,
                Truncate = true,
                Z = 92
            })

            local Hit = MakeButton({
                Parent = Button.Instance,
                Z = 94
            })

            table.insert(Connections, Hit:Connect("MouseButton1Down", OnTap))

            return Button
        end

        local function Place(Extra)
            local PScale = Library:GetScreenScale()
            local Viewport = workspace.CurrentCamera.ViewportSize

            return UDim2.fromOffset(
                Viewport.X / (2 * PScale) - W / 2,
                Viewport.Y / (2 * PScale) - H / 2 + (Extra or 0)
            )
        end

        -- whichever way the box closes, this runs once: it fires the matching callback and removes the box afterwards
        local function Finish(Confirmed)
            if Dialog.Resolved then return end
            Dialog.Resolved = true

            local Handler = Confirmed and OnConfirm or OnCancel

            if Handler then
                task.defer(function()
                    Library:SafeCall(Handler)
                end)
            end
        end

        local function Cleanup()
            pcall(function()
                Library.TouchShields[Blocker.Instance] = nil

                for Index = #Library.TouchButtons, 1, -1 do
                    local Data = Library.TouchButtons[Index]

                    if not Data.Instance or Data.Instance:IsDescendantOf(Frame.Instance) then
                        table.remove(Library.TouchButtons, Index)
                    end
                end

                for _, Connection in Connections do
                    Connection:Disconnect()
                end

                Blocker.Instance:Destroy()
                Frame.Instance:Destroy()
            end)

            if Library.ActiveDialog == Dialog then
                Library.ActiveDialog = nil
            end
        end

        State.OnState = function(Open)
            if Open then return end

            Finish(false)
            task.delay(Library.Animation.Time + 0.2, Cleanup)
        end

        AttachPopup({
            Popup = State,
            Frame = Frame,
            Level = 90,
            GetAnchor = function()
                return Frame.Instance
            end,
            Place = Place,
            From = -10,
            To = 0,
            -- the tap that opened the box must not close it again straight away
            HoldOpen = function()
                return os.clock() - OpenedAt < 0.35
            end
        })

        local Inner = W - Pad * 2

        local function Confirm()
            if Dialog.Resolved or State.Debounce then return end

            Finish(true)
            State:SetOpen(false)
        end

        local ConfirmFill = Danger and DialogDanger or "Accent"
        local ConfirmTextColor = Danger and "Text" or "Background"

        if ShowCancel then
            local Half = math.floor((Inner - 10) / 2)

            MakeDialogButton(Pad, Half, CancelText, "Light", "Text", function()
                if Dialog.Resolved then return end

                State:SetOpen(false)
            end)

            MakeDialogButton(Pad + Half + 10, Inner - Half - 10, ConfirmText, ConfirmFill, ConfirmTextColor, Confirm)
        else
            MakeDialogButton(Pad, Inner, ConfirmText, ConfirmFill, ConfirmTextColor, Confirm)
        end

        table.insert(Connections, Library:Connect(UserInputService.InputBegan, function(Input)
            if Input.KeyCode ~= Enum.KeyCode.Escape then return end
            if not State.IsOpen or Dialog.Resolved then return end

            State:SetOpen(false)
        end))

        function Dialog:Close()
            if State.IsOpen then State:SetOpen(false) end
        end

        function Dialog:IsOpen()
            return State.IsOpen
        end

        Library.ActiveDialog = Dialog

        Library.TouchShields[Blocker.Instance] = 89
        OpenedAt = os.clock()
        State:SetOpen(true)

        return Dialog
    end

    -- Key system --------------------------------------------------------------------------------------------------------
    -- local Ok, Key, Info = Codexa:KeySystem({ ... })
    --
    -- Opens a key window that looks like the rest of the menu and (Wait = true, the default) holds the script until the key
    -- is accepted. Returns true, Key, Info when the key is accepted and false when the window is closed, so a script
    -- can simply stop there:   if not (Codexa:KeySystem({ ... })) then return end
    --
    --   Name, Subtitle, Description   texts on the window
    --   Icon                          lucide name, asset id or link (a key icon by default)
    --   Placeholder                   hint inside the input box
    --   Keys                          local list: "KEY", or { Key = "KEY", Expires = os.time(...), Hwid = "...", Note = "..." }
    --   Endpoint                      link of your own key server; "{key}" and "{hwid}" are replaced in it, when they are
    --                                 missing "?key=...&hwid=..." is added. Answer: JSON { "valid": true } or the word "true"
    --   ParseResponse                 function(Body, Key, StatusCode) -> Ok, Message, Extra   (for servers with another format)
    --   Validate                      function(Key, Hwid) -> Ok, Message, Extra   (may yield; replaces Keys and Endpoint)
    --   GetKeyLink, DiscordLink       adds a "Get key" / "Discord" button that copies the link
    --   SaveKey = true                remembers the key in codexa/key_<Name>.txt and signs in on its own next time
    --   MaxAttempts = 5, Cooldown = 30   wrong keys allowed in a row, and the wait after that (seconds)
    --   CaseSensitive = true          set false for keys that should match in any letter case
    --   Closable = true               the X button; UnloadOnClose = true removes the whole library when it is pressed
    --   OnSuccess(Key, Info), OnFail(Key, Message), OnClose()   optional callbacks
    --   KickOnExpire = true           when the key runs out while the script is running, a box says so and the library
    --                                 unloads (OnExpire(Info) is called first); set false to only read Info.Expires yourself
    --   Wait = false                  do not hold the script; returns a handle with :Close() and :IsOpen() instead
    --
    -- Info holds Key, Hwid, Message, Note, Expires (unix seconds, nil = never expires), Lifetime (true when Expires is nil)
    -- and, for a server check, Body (the raw answer) and Data (decoded JSON). It is also kept in Codexa.KeyInfo,
    -- the key itself in Codexa.Key. Codexa:ForgetKey(Name) removes a saved key, Codexa:GetKeyPath(Name) says where it is.
    -- The license (status, plan, expiry, time left, device id) and the log out button are shown by the profile window of
    -- Codexa:Window on their own, so call KeySystem before Codexa:Window and no key tab has to be built by hand.
    -- A check that is done by the script itself can be read and skipped by anyone who runs it. For real protection
    -- check on a server and hand out the main script only after a good answer (loadstring(Info.Body)()).
    do
        local TrueWords = {
            ["true"] = true,
            ["1"] = true,
            yes = true,
            ok = true,
            valid = true,
            success = true
        }

        local ValidStatus = {
            ok = true,
            valid = true,
            active = true,
            success = true
        }

        local KeyGreen = Color3.fromRGB(72, 214, 168)

        local function Trim(Text)
            return (string.gsub(tostring(Text or ""), "^%s*(.-)%s*$", "%1"))
        end

        local function GetHwid()
            local Ok, Id = pcall(function()
                return game:GetService("RbxAnalyticsService"):GetClientId()
            end)

            if Ok and type(Id) == "string" and Id ~= "" then
                return Id
            end

            return "unknown"
        end

        Library.GetHwid = function(Self)
            return GetHwid()
        end

        local function SavePath(Name)
            local Clean = string.gsub(tostring(Name or "codexa"), "[^%w_%-]", "")

            if Clean == "" then
                Clean = "codexa"
            end

            return Library.Directory .. "/key_" .. Clean .. ".txt"
        end

        local function ReadSaved(Path)
            if type(readfile) ~= "function" or type(isfile) ~= "function" then return nil end

            local Ok, Body = pcall(function()
                if not isfile(Path) then return nil end

                return readfile(Path)
            end)

            if Ok and type(Body) == "string" then
                Body = Trim(Body)

                if Body ~= "" then
                    return Body
                end
            end

            return nil
        end

        local function WriteSaved(Path, Key)
            if type(writefile) ~= "function" then return end

            pcall(writefile, Path, Key)
        end

        local function ClearSaved(Path)
            if type(isfile) ~= "function" then return end

            pcall(function()
                if not isfile(Path) then return end

                if type(delfile) == "function" then
                    delfile(Path)
                elseif type(writefile) == "function" then
                    writefile(Path, "")
                end
            end)
        end

        -- forgets the key a window called Name saved (the next KeySystem call asks for it again)
        Library.ForgetKey = function(Self, Name)
            ClearSaved(SavePath(Name))

            Library.Key = nil
            Library.KeyInfo = nil
            Library.KeyName = nil
            Library.Plan = nil
            Library.KeyVerified = false
        end

        -- the file a saved key lives in (Name is the window's Name / SaveName)
        Library.GetKeyPath = function(Self, Name)
            return SavePath(Name)
        end

        -- the local list: returns Ok, Message, Extra
        local function MatchLocal(List, Key, CaseSensitive, Hwid)
            local Wanted = CaseSensitive and Key or string.lower(Key)

            for _, Entry in ipairs(List) do
                local Text = Entry

                if type(Entry) == "table" then
                    Text = Entry.Key or Entry[1]
                end

                if type(Text) == "string" then
                    local Compare = CaseSensitive and Text or string.lower(Text)

                    if Compare == Wanted then
                        if type(Entry) ~= "table" then
                            return true, "Key accepted.", { }
                        end

                        if type(Entry.Expires) == "number" and os.time() >= Entry.Expires then
                            return false, "This key has expired."
                        end

                        if type(Entry.Hwid) == "string" and Entry.Hwid ~= Hwid then
                            return false, "This key is locked to another device."
                        end

                        return true, "Key accepted.", {
                            Expires = Entry.Expires,
                            Note = Entry.Note
                        }
                    end
                end
            end

            return false, "That key is not valid."
        end

        -- a plain GET that also hands back the body of 4xx answers (many key servers answer a wrong key with 403)
        local function Fetch(Url)
            local Send = request or http_request or (syn and syn.request) or (fluxus and fluxus.request)

            if type(Send) == "function" then
                local OkSend, Response = pcall(Send, {
                    Url = Url,
                    Method = "GET"
                })

                if OkSend and type(Response) == "table" and type(Response.Body) == "string" then
                    return Response.Body, Response.StatusCode
                end
            end

            local Ok, Body = pcall(function()
                return game:HttpGet(Url)
            end)

            if Ok and type(Body) == "string" then
                return Body, 200
            end

            return nil
        end

        -- JSON { valid / success / authenticated = true } or { status = "valid" / "ok" / "active" / "success" },
        -- otherwise a plain "true" / "valid" / "ok" / "success" / "1"
        local function ParseBody(Body)
            local Ok, Data = pcall(function()
                return HttpService:JSONDecode(Body)
            end)

            if Ok and type(Data) == "table" then
                local Status = type(Data.status) == "string" and string.lower(Data.status) or nil

                local Valid = Data.valid == true
                    or Data.success == true
                    or Data.authenticated == true
                    or (Status ~= nil and ValidStatus[Status] == true)

                local Message = Data.message or Data.error or Data.reason

                if type(Message) ~= "string" then
                    Message = nil
                end

                return Valid, Message, Data
            end

            return TrueWords[string.lower(Trim(Body))] == true, nil, nil
        end

        -- returns "ok" / "bad" / "error", Message ("error" = the server could not be asked, it is not the key's fault)
        local function CheckRemote(Params, Key, Hwid, Info)
            local Url = Params.Endpoint
            local EncKey = HttpService:UrlEncode(Key)
            local EncHwid = HttpService:UrlEncode(Hwid)
            local HadKey = string.find(Url, "{key}", 1, true) ~= nil

            -- a function as replacement, because the encoded text contains % signs
            Url = string.gsub(Url, "{key}", function()
                return EncKey
            end)

            Url = string.gsub(Url, "{hwid}", function()
                return EncHwid
            end)

            if not HadKey then
                Url = Url .. (string.find(Url, "?", 1, true) and "&" or "?") .. "key=" .. EncKey .. "&hwid=" .. EncHwid
            end

            local Body, Code = Fetch(Url)

            if type(Body) ~= "string" or Body == "" then
                return "error", "Could not reach the key server."
            end

            Info.Body = Body
            Info.Code = Code

            if type(Code) == "number" and (Code >= 500 or Code == 429) then
                return "error", "The key server is busy. Try again in a moment."
            end

            if type(Params.ParseResponse) == "function" then
                local Ran, Ok, Message, Extra = pcall(Params.ParseResponse, Body, Key, Code)

                if not Ran then
                    warn(Ok)
                    return "error", "The key server sent an answer that could not be read."
                end

                if type(Extra) == "table" then
                    for Name, Value in pairs(Extra) do
                        Info[Name] = Value
                    end
                end

                return Ok and "ok" or "bad", type(Message) == "string" and Message or nil
            end

            if string.sub(Trim(Body), 1, 1) == "<" then
                return "error", "Could not reach the key server."
            end

            local Valid, Message, Data = ParseBody(Body)

            if Data then
                Info.Data = Data
                Info.Expires = Data.expires or Data.expiry or Data.expires_at
            end

            return Valid and "ok" or "bad", Message
        end

        -- an expiry as unix seconds; nil means "never" (nothing, 0, a negative number, or text that is not a date)
        -- accepted: seconds, milliseconds, "1767225600", "2027-06-01" and "2027-06-01T12:00:00Z"
        local function NormalizeExpiry(Value)
            if type(Value) == "string" then
                local Number = tonumber(Value)

                if Number then
                    Value = Number
                else
                    local Ok, Stamp = pcall(function()
                        local Year, Month, Day = string.match(Value, "^(%d%d%d%d)-(%d%d)-(%d%d)$")

                        if Year then
                            return DateTime.fromUniversalTime(tonumber(Year), tonumber(Month), tonumber(Day)).UnixTimestamp
                        end

                        return DateTime.fromIsoDate(Value).UnixTimestamp
                    end)

                    Value = Ok and Stamp or nil
                end
            end

            if type(Value) ~= "number" or Value <= 0 then return nil end

            if Value > 100000000000 then
                Value = Value / 1000
            end

            return math.floor(Value)
        end

        -- Ready-made key services: Provider = "luarmor" (ScriptId = "...") or "licensegate" (UserId = "...", Scope = optional).
        -- Each one is only a Validate function in disguise: it answers like function(Key, Hwid) -> Ok, Message, Extra, and
        -- raising an error means "could not ask the service" (not the key's fault). Written from the services' public APIs;
        -- try it with your own account before you ship.
        local KeyProviders = {
            luarmor = function(Params)
                local Api

                return function(Key, Hwid)
                    if not Params.ScriptId then
                        error("Provider luarmor needs ScriptId", 0)
                    end

                    if not Api then
                        Api = loadstring(game:HttpGet("https://sdkapi-public.luarmor.net/library.lua"))()
                    end

                    Api.script_id = Params.ScriptId

                    local Back = Api.check_key(Key)
                    local Code = type(Back) == "table" and Back.code or nil

                    if Code == "KEY_VALID" then
                        local Data = type(Back.data) == "table" and Back.data or { }

                        return true, nil, { Expires = Data.auth_expire, Note = Data.note }
                    end

                    if Code == "KEY_EXPIRED" then return false, "This key has expired." end
                    if Code == "KEY_BANNED" then return false, "This key was blacklisted." end
                    if Code == "KEY_HWID_LOCKED" then return false, "This key is locked to another device. Ask for a reset." end
                    if Code == "KEY_INCORRECT" or Code == "KEY_INVALID" then return false, "That key is not valid." end

                    error("luarmor answered " .. tostring(Code) .. " " .. tostring(type(Back) == "table" and Back.message or ""), 0)
                end
            end,

            licensegate = function(Params)
                local Words = {
                    EXPIRED = "This key has expired.",
                    NOT_ACTIVE = "This key is switched off.",
                    LICENSE_SCOPE_FAILED = "This key is for something else.",
                    IP_LIMIT_EXCEEDED = "This key is used in too many places.",
                    RATE_LIMIT_EXCEEDED = "Too many tries. Wait a moment."
                }

                return function(Key, Hwid)
                    if not Params.UserId then
                        error("Provider licensegate needs UserId", 0)
                    end

                    local Root = string.gsub(tostring(Params.Server or "https://api.licensegate.io"), "/+$", "")

                    local Url = Root .. "/license/" .. HttpService:UrlEncode(tostring(Params.UserId))
                        .. "/" .. HttpService:UrlEncode(Key) .. "/verify"
                        .. (Params.Scope and ("?scope=" .. HttpService:UrlEncode(tostring(Params.Scope))) or "")

                    local Body = Fetch(Url)

                    if type(Body) ~= "string" or Body == "" then
                        error("licensegate could not be reached", 0)
                    end

                    local Ok, Back = pcall(function()
                        return HttpService:JSONDecode(Body)
                    end)

                    if not Ok or type(Back) ~= "table" then
                        error("licensegate sent an answer that could not be read", 0)
                    end

                    if Back.valid == true then
                        return true, nil, { Plan = Params.Scope }
                    end

                    return false, Words[tostring(Back.result)] or "That key is not valid."
                end
            end
        }

        -- runs whatever check the script set up: returns "ok" / "bad" / "error", Message, Info
        local function RawCheck(Params, Key, Hwid)
            local Info = {
                Key = Key,
                Hwid = Hwid
            }

            if type(Params.Validate) == "function" then
                local Ran, Ok, Message, Extra = pcall(Params.Validate, Key, Hwid)

                if not Ran then
                    warn(Ok)
                    return "error", "The key could not be checked. Try again.", Info
                end

                if type(Extra) == "table" then
                    for Name, Value in pairs(Extra) do
                        Info[Name] = Value
                    end
                end

                if type(Message) ~= "string" then
                    Message = nil
                end

                Info.Message = Message

                return Ok and "ok" or "bad", Message, Info
            end

            local LocalMessage

            if type(Params.Keys) == "table" and #Params.Keys > 0 then
                local Matched, Message, Extra = MatchLocal(Params.Keys, Key, Params.CaseSensitive ~= false, Hwid)

                if Matched then
                    if type(Extra) == "table" then
                        for Name, Value in pairs(Extra) do
                            Info[Name] = Value
                        end
                    end

                    Info.Message = Message

                    return "ok", Message, Info
                end

                LocalMessage = Message

                if type(Params.Endpoint) ~= "string" or Params.Endpoint == "" then
                    return "bad", Message, Info
                end
            end

            if type(Params.Endpoint) == "string" and Params.Endpoint ~= "" then
                local Status, Message = CheckRemote(Params, Key, Hwid, Info)

                Info.Message = Message

                if Status == "bad" and not Message then
                    Message = LocalMessage or "That key is not valid."
                end

                return Status, Message, Info
            end

            return "bad", LocalMessage or "That key is not valid.", Info
        end

        -- RawCheck plus the expiry: a key that is accepted but already out of date counts as wrong
        local function Check(Params, Key, Hwid)
            local Status, Message, Info = RawCheck(Params, Key, Hwid)

            if Status == "ok" then
                Info.Expires = NormalizeExpiry(Info.Expires)
                Info.Lifetime = Info.Expires == nil

                if Info.Expires and os.time() >= Info.Expires then
                    return "bad", "This key has expired.", Info
                end
            end

            return Status, Message, Info
        end

        local function MakeKeyButton(Parent, Connections, Rect, Text, Fill, TextColor, OnTap)
            local Button = MakeFrame({
                Parent = Parent,
                Pos = UDim2.fromOffset(Rect.X, Rect.Y),
                Size = UDim2.fromOffset(Rect.W, Rect.H),
                Color = Fill,
                Round = 8,
                Clip = true,
                Z = 202
            })

            Button:OnHover(function()
                Button:Tween({ BackgroundColor3 = Fill == "Accent" and Library.Theme.Ripple or Library.Theme.Hover })
            end, function()
                Button:Tween({ BackgroundColor3 = Library.Theme[Fill] })
            end)

            local Label = MakeText({
                Parent = Button.Instance,
                Text = Text,
                TextSize = 14,
                Size = UDim2.new(1, 0, 1, 0),
                Color = TextColor,
                Align = Enum.TextXAlignment.Center,
                Truncate = true,
                Z = 203
            })

            local Hit = MakeButton({
                Parent = Button.Instance,
                Z = 206
            })

            table.insert(Connections, Hit:Connect("MouseButton1Down", OnTap))

            return Label
        end

        local function CopyText(Text)
            local Copy = setclipboard or toclipboard or set_clipboard

            if type(Copy) ~= "function" then return false end

            return pcall(Copy, Text)
        end

        Library.KeySystem = function(Self, Params)
            if type(Params) == "table" and Params.Provider and type(Params.Validate) ~= "function" then
                local Build = KeyProviders[string.lower(tostring(Params.Provider))]

                if Build then
                    Params.Validate = Build(Params)
                else
                    warn("Codexa: unknown key Provider '" .. tostring(Params.Provider) .. "' (use luarmor or licensegate, or your own Validate)")
                end
            end

            if type(Params) == "table" and type(Params.Plans) == "table" and #Params.Plans > 0 then
                Library.Plans = Params.Plans
            end

            Params = Params or { }

            if Library.Unloaded or not Library.PopupHolder then return false end

            local HasSource = type(Params.Validate) == "function"
                or (type(Params.Keys) == "table" and #Params.Keys > 0)
                or (type(Params.Endpoint) == "string" and Params.Endpoint ~= "")

            if not HasSource then
                warn("[Codexa] KeySystem needs Keys, Endpoint or Validate.")
                return false
            end

            if Library.ActiveKeyWindow and not Library.ActiveKeyWindow.Closed then
                warn("[Codexa] a key window is already open.")
                return false
            end

            local Title = Params.Name or Params.Title or "Key system"
            local Subtitle = Params.Subtitle or "Key required"
            local Description = Params.Description or "Enter your key to continue."
            local Icon = Params.Icon or "key-round"
            local Wait = Params.Wait ~= false
            local SaveKey = Params.SaveKey ~= false
            local MaxAttempts = math.max(1, math.floor(tonumber(Params.MaxAttempts) or 5))
            local Cooldown = math.max(1, tonumber(Params.Cooldown) or 30)
            local Hwid = GetHwid()
            local Path = SavePath(Params.SaveName or Title)

            local Controller = { Closed = false }
            local Result
            local Closing = false
            local Accepted = false
            local Busy = false
            local Connections = { }

            function Controller:IsOpen()
                return not Controller.Closed
            end

            -- a key with an end date: when it passes while the script runs, say so and shut the library down
            local function WatchExpiry(Info)
                if Params.KickOnExpire == false then return end
                if type(Info) ~= "table" or type(Info.Expires) ~= "number" then return end

                Library:Thread(function()
                    while not Library.Unloaded and os.time() < Info.Expires do
                        task.wait(1)
                    end

                    if Library.Unloaded then return end

                    Library.KeyVerified = false

                    if Params.OnExpire then
                        Library:SafeCall(Params.OnExpire, Info)
                    end

                    local function Leave()
                        if not Library.Unloaded then
                            Library:Unload()
                        end
                    end

                    Library:Dialog({
                        Title = "Key expired",
                        Content = "Your key has run out. Get a new one and run the script again.",
                        Icon = "clock",
                        ConfirmText = "OK",
                        ShowCancel = false,
                        OnConfirm = Leave,
                        OnCancel = Leave
                    })

                    -- a box that was already open would swallow the one above: leave anyway after a while
                    task.wait(30)
                    Leave()
                end)
            end

            -- the first answer is the final one: the callbacks run once, after the caller has been released
            local function Finish(Success, Key, Info)
                if Result then return end

                Result = { Success, Key, Info }

                if Success then
                    Library.Key = Key
                    Library.KeyInfo = Info
                    Library.KeyName = Params.SaveName or Title
                    Library.Plan = Info.Plan or Info.Tier or Info.Note
                    Library.KeyVerified = true

                    WatchExpiry(Info)

                    if Params.OnSuccess then
                        task.defer(function()
                            Library:SafeCall(Params.OnSuccess, Key, Info)
                        end)
                    end
                elseif Params.OnClose then
                    task.defer(function()
                        Library:SafeCall(Params.OnClose)
                    end)
                end
            end

            local function Await()
                while not Result and not Library.Unloaded do
                    task.wait(0.05)
                end

                if not Result then return false end

                return Result[1], Result[2], Result[3]
            end

            -- a key saved by an earlier run: checked without showing anything -------------------------------------
            local StartMessage

            local Saved = SaveKey and ReadSaved(Path) or nil

            if Saved then
                local Status, Message, Info = Check(Params, Saved, Hwid)

                if Status == "ok" then
                    Finish(true, Saved, Info)
                    Controller.Closed = true

                    if Params.Notify ~= false then
                        Library:Notification({
                            Name = "Welcome back",
                            Description = "Your saved key was accepted.",
                            Icon = "shield-check",
                            Duration = 3
                        })
                    end

                    if Wait then
                        return Await()
                    end

                    return Controller
                end

                if Status == "bad" then
                    ClearSaved(Path)

                    if Message and Message ~= "That key is not valid." then
                        StartMessage = Message
                    else
                        StartMessage = "Your saved key is no longer valid."
                    end
                else
                    StartMessage = Message
                end
            end

            -- window ----------------------------------------------------------------------------------------------
            local W = 372
            local Pad = 22
            local Inner = W - Pad * 2
            local BoxH = 40
            local ButtonH = 38

            local HasGet = type(Params.GetKeyLink) == "string" and Params.GetKeyLink ~= ""
            local HasDiscord = type(Params.DiscordLink) == "string" and Params.DiscordLink ~= ""

            local DescH = 0

            if Description ~= "" then
                DescH = math.ceil(MeasureText(Description, 14, Inner, UiFont).Y) + 4
            end

            local DescY = 76
            local BoxY = DescY + (DescH > 0 and (DescH + 12) or 0)
            local StatusY = BoxY + BoxH + 8
            local VerifyY = StatusY + 20 + 6
            local SecondY = VerifyY + ButtonH + 10
            local H = ((HasGet or HasDiscord) and (SecondY + ButtonH) or (VerifyY + ButtonH)) + Pad

            local ShiftUp = 0

            -- full-screen layer under the card: it takes the taps and clicks meant for whatever is behind it
            local Backdrop = MakeFrame({
                Parent = Library.PopupHolder.Instance,
                Size = UDim2.fromOffset(0, 0),
                Raw = Color3.new(0, 0, 0),
                Alpha = 0.45,
                Z = 200
            })

            Backdrop.Instance.Active = true

            local Card = MakeFrame({
                Parent = Backdrop.Instance,
                Size = UDim2.fromOffset(W, H),
                Color = "Section",
                Round = 14,
                Z = 201
            })

            Library:Create("UIStroke", {
                Parent = Card.Instance,
                Color = Library.Theme.Light,
                Thickness = 1
            }):AddToTheme({ Color = "Light" })

            MakeAccentShadow(Card.Instance, UDim2.fromOffset(0, 6), UDim.new(0, 26), 0.8)

            -- the window is placed by hand (like Library:Dialog) because the UI scale also scales a full-size frame
            local function Place(Extra)
                local PScale = Library:GetScreenScale()
                local Viewport = workspace.CurrentCamera.ViewportSize

                return UDim2.fromOffset(
                    Viewport.X / (2 * PScale) - W / 2,
                    Viewport.Y / (2 * PScale) - H / 2 + (Extra or 0) - ShiftUp
                )
            end

            local function Layout()
                local PScale = Library:GetScreenScale()
                local Viewport = workspace.CurrentCamera.ViewportSize

                Backdrop.Instance.Size = UDim2.fromOffset(Viewport.X / PScale, Viewport.Y / PScale)
                Card.Instance.Position = Place(0)
            end

            -- header
            local Tinted = type(Icon) == "string" and not string.find(Icon, "://", 1, true) and not string.match(Icon, "^%d+$")

            local Tile = MakeFrame({
                Parent = Card.Instance,
                Pos = UDim2.fromOffset(Pad, 20),
                Size = UDim2.fromOffset(38, 38),
                Color = "AccentSoft",
                Round = 10,
                Z = 202
            })

            MakeImage({
                Parent = Tile.Instance,
                Icon = Icon,
                Pos = UDim2.fromOffset(9, 9),
                Size = UDim2.fromOffset(20, 20),
                Color = Tinted and "Accent" or nil,
                Raw = (not Tinted) and Color3.new(1, 1, 1) or nil,
                Fit = true,
                Z = 203
            })

            MakeText({
                Parent = Card.Instance,
                Text = Title,
                TextSize = 17,
                Bold = true,
                Pos = UDim2.fromOffset(Pad + 50, 21),
                Size = UDim2.new(1, -(Pad * 2 + 50 + 34), 0, 20),
                Color = "Text",
                Truncate = true,
                Z = 202
            })

            MakeText({
                Parent = Card.Instance,
                Text = Subtitle,
                TextSize = 13,
                Pos = UDim2.fromOffset(Pad + 50, 41),
                Size = UDim2.new(1, -(Pad * 2 + 50 + 34), 0, 16),
                Color = "DimText",
                Truncate = true,
                Z = 202
            })

            if DescH > 0 then
                local Body = MakeText({
                    Parent = Card.Instance,
                    Text = Description,
                    TextSize = 14,
                    Pos = UDim2.fromOffset(Pad, DescY),
                    Size = UDim2.fromOffset(Inner, DescH),
                    Color = "DimText",
                    Wrap = true,
                    Z = 202
                })

                Body.Instance.TextYAlignment = Enum.TextYAlignment.Top
            end

            -- input box
            local Box = MakeFrame({
                Parent = Card.Instance,
                Pos = UDim2.fromOffset(Pad, BoxY),
                Size = UDim2.fromOffset(Inner, BoxH),
                Color = "Element",
                Round = 8,
                Clip = true,
                Z = 202
            })

            local Focused = false

            local BoxStroke = Library:Create("UIStroke", {
                Parent = Box.Instance,
                Color = Library.Theme.Light,
                Thickness = 1
            })

            BoxStroke:AddToTheme({
                Color = function()
                    return Focused and Library.Theme.Accent or Library.Theme.Light
                end
            })

            MakeImage({
                Parent = Box.Instance,
                Icon = "key-round",
                Pos = UDim2.fromOffset(12, 12),
                Size = UDim2.fromOffset(16, 16),
                Fit = true,
                Z = 203
            })

            local ReadClipboard = getclipboard or fromclipboard
            local HasPaste = type(ReadClipboard) == "function"

            local Input = MakeInput({
                Parent = Box.Instance,
                Placeholder = Params.Placeholder or "Paste your key here",
                Pos = UDim2.fromOffset(38, 0),
                Size = UDim2.new(1, -(38 + (HasPaste and 46 or 12)), 1, 0),
                TextSize = 15,
                Z = 203
            })

            -- status line under the box: grey hint, green when accepted, red when not
            local StatusKind = "hint"

            local function StatusColor()
                if StatusKind == "error" then return DialogDanger end
                if StatusKind == "ok" then return KeyGreen end

                return Library.Theme.DimText
            end

            local Status = MakeText({
                Parent = Card.Instance,
                Text = "",
                TextSize = 13,
                Pos = UDim2.fromOffset(Pad, StatusY),
                Size = UDim2.fromOffset(Inner, 20),
                Color = "DimText",
                Truncate = true,
                Z = 202
            })

            Status:ChangeItemTheme({ TextColor3 = StatusColor })

            local function SetStatus(Kind, Text)
                StatusKind = Kind
                Status.Instance.Text = Text or ""
                Status:Tween({ TextColor3 = StatusColor() })
            end

            local function Shake()
                Library:Thread(function()
                    local Base = Place(0)
                    local Info = TweenInfo.new(0.05, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

                    for _, Offset in ipairs({ -9, 8, -6, 4, 0 }) do
                        if Closing then return end

                        Card:Tween({ Position = UDim2.fromOffset(Base.X.Offset + Offset, Base.Y.Offset) }, Info)
                        task.wait(0.05)
                    end
                end)
            end

            local function Cleanup()
                pcall(function()
                    Library.TouchShields[Backdrop.Instance] = nil

                    for Index = #Library.TouchButtons, 1, -1 do
                        local Data = Library.TouchButtons[Index]

                        if not Data.Instance or Data.Instance:IsDescendantOf(Backdrop.Instance) then
                            table.remove(Library.TouchButtons, Index)
                        end
                    end

                    for _, Connection in ipairs(Connections) do
                        Connection:Disconnect()
                    end

                    Backdrop.Instance:Destroy()
                end)

                Controller.Closed = true

                if Library.ActiveKeyWindow == Controller then
                    Library.ActiveKeyWindow = nil
                end
            end

            local function CloseWindow(Delay)
                if Closing then return end

                Closing = true

                task.delay(Delay or 0, function()
                    Backdrop:FadeDescendants(false)
                    Card:Tween({ Position = Place(10) })

                    task.delay(Library.Animation.Time + 0.15, Cleanup)
                end)
            end

            function Controller:Close()
                if Closing then return end

                CloseWindow(0)
                Finish(false)
            end

            -- the X button: closes the window and, unless UnloadOnClose = false, removes the library with it
            local function Dismiss()
                if Closing or Accepted then return end

                CloseWindow(0)
                Finish(false)

                if Params.UnloadOnClose ~= false then
                    task.delay(Library.Animation.Time + 0.2, function()
                        Library:Unload()
                    end)
                end
            end

            local VerifyLabel
            local Attempts = 0
            local LockedUntil = 0

            local function SetBusy(State)
                Busy = State

                if VerifyLabel then
                    VerifyLabel.Instance.Text = State and "Checking..." or "Verify key"
                end
            end

            local function Submit()
                if Closing or Busy or Accepted then return end

                local Key = Trim(Input.Instance.Text)

                if Key == "" then
                    SetStatus("error", "Enter your key first.")
                    Shake()
                    return
                end

                local Left = LockedUntil - os.clock()

                if Left > 0 then
                    SetStatus("error", "Too many attempts. Try again in " .. math.ceil(Left) .. "s.")
                    Shake()
                    return
                end

                SetBusy(true)
                SetStatus("hint", "Checking your key...")

                Library:Thread(function()
                    local Ran, Outcome, Message, Info = pcall(Check, Params, Key, Hwid)

                    if not Ran then
                        warn(Outcome)
                        Outcome, Message, Info = "error", "Something went wrong while checking the key.", { Key = Key, Hwid = Hwid }
                    end

                    if Closing then
                        Busy = false
                        return
                    end

                    SetBusy(false)

                    if Outcome == "ok" then
                        Accepted = true

                        SetStatus("ok", Message or "Key accepted.")

                        if SaveKey then
                            WriteSaved(Path, Key)
                        end

                        task.wait(0.55)

                        Finish(true, Key, Info)
                        CloseWindow(0)
                        return
                    end

                    if Outcome == "error" then
                        SetStatus("error", Message or "The key could not be checked.")
                        return
                    end

                    Attempts = Attempts + 1

                    if Params.OnFail then
                        task.defer(function()
                            Library:SafeCall(Params.OnFail, Key, Message)
                        end)
                    end

                    Shake()

                    if Attempts >= MaxAttempts then
                        Attempts = 0
                        LockedUntil = os.clock() + Cooldown

                        while not Closing do
                            local Remaining = math.ceil(LockedUntil - os.clock())

                            if Remaining <= 0 then break end

                            SetStatus("error", "Too many attempts. Try again in " .. Remaining .. "s.")
                            task.wait(0.25)
                        end

                        if not Closing then
                            SetStatus("hint", "You can try again now.")
                        end

                        return
                    end

                    local AttemptsLeft = MaxAttempts - Attempts

                    SetStatus("error", (Message or "That key is not valid.")
                        .. " (" .. AttemptsLeft .. (AttemptsLeft == 1 and " try left)" or " tries left)"))
                end)
            end

            -- X button
            if Params.Closable ~= false then
                local Close = MakeFrame({
                    Parent = Card.Instance,
                    Pos = UDim2.fromOffset(W - Pad - 26, 26),
                    Size = UDim2.fromOffset(26, 26),
                    Color = "Element",
                    Round = 7,
                    Z = 202
                })

                Close:OnHover(function()
                    Close:Tween({ BackgroundColor3 = Library.Theme.Hover })
                end, function()
                    Close:Tween({ BackgroundColor3 = Library.Theme.Element })
                end)

                MakeImage({
                    Parent = Close.Instance,
                    Icon = "x",
                    Pos = UDim2.fromOffset(6, 6),
                    Size = UDim2.fromOffset(14, 14),
                    Fit = true,
                    Z = 203
                })

                local CloseHit = MakeButton({
                    Parent = Close.Instance,
                    Z = 206
                })

                table.insert(Connections, CloseHit:Connect("MouseButton1Down", Dismiss))
            end

            -- paste button (only where the executor can read the clipboard)
            if HasPaste then
                local Paste = MakeFrame({
                    Parent = Box.Instance,
                    Pos = UDim2.new(1, -37, 0.5, -13),
                    Size = UDim2.fromOffset(26, 26),
                    Color = "Light",
                    Round = 6,
                    Z = 203
                })

                Paste:OnHover(function()
                    Paste:Tween({ BackgroundColor3 = Library.Theme.Hover })
                end, function()
                    Paste:Tween({ BackgroundColor3 = Library.Theme.Light })
                end)

                MakeImage({
                    Parent = Paste.Instance,
                    Icon = "clipboard-paste",
                    Pos = UDim2.fromOffset(6, 6),
                    Size = UDim2.fromOffset(14, 14),
                    Fit = true,
                    Z = 204
                })

                local PasteHit = MakeButton({
                    Parent = Paste.Instance,
                    Z = 207
                })

                table.insert(Connections, PasteHit:Connect("MouseButton1Down", function()
                    local Ok, Text = pcall(ReadClipboard)

                    if Ok and type(Text) == "string" and Trim(Text) ~= "" then
                        Input.Instance.Text = Trim(Text)
                        SetStatus("hint", "Pasted from the clipboard.")
                    else
                        SetStatus("error", "The clipboard is empty.")
                    end
                end))
            end

            -- verify + link buttons
            VerifyLabel = MakeKeyButton(Card.Instance, Connections, {
                X = Pad,
                Y = VerifyY,
                W = Inner,
                H = ButtonH
            }, "Verify key", "Accent", "Background", Submit)

            local function CopyLink(Link, What)
                if CopyText(Link) then
                    SetStatus("hint", What .. " link copied. Open it in your browser.")
                else
                    SetStatus("hint", Link)
                end
            end

            if HasGet and HasDiscord then
                local Half = math.floor((Inner - 10) / 2)

                MakeKeyButton(Card.Instance, Connections, {
                    X = Pad,
                    Y = SecondY,
                    W = Half,
                    H = ButtonH
                }, "Get key", "Light", "Text", function()
                    CopyLink(Params.GetKeyLink, "Key")
                end)

                MakeKeyButton(Card.Instance, Connections, {
                    X = Pad + Half + 10,
                    Y = SecondY,
                    W = Inner - Half - 10,
                    H = ButtonH
                }, "Discord", "Light", "Text", function()
                    CopyLink(Params.DiscordLink, "Discord")
                end)
            elseif HasGet or HasDiscord then
                MakeKeyButton(Card.Instance, Connections, {
                    X = Pad,
                    Y = SecondY,
                    W = Inner,
                    H = ButtonH
                }, HasGet and "Get key" or "Discord", "Light", "Text", function()
                    if HasGet then
                        CopyLink(Params.GetKeyLink, "Key")
                    else
                        CopyLink(Params.DiscordLink, "Discord")
                    end
                end)
            end

            -- events
            table.insert(Connections, Input:Connect("Focused", function()
                Focused = true
                BoxStroke:Tween({ Color = Library.Theme.Accent })

                -- on a phone the keyboard covers the lower half: lift the card above it
                if IsMobile then
                    local PScale = Library:GetScreenScale()

                    ShiftUp = math.min(workspace.CurrentCamera.ViewportSize.Y / PScale * 0.22, 140)
                    Card:Tween({ Position = Place(0) })
                end
            end))

            table.insert(Connections, Input:Connect("FocusLost", function(Enter)
                Focused = false
                BoxStroke:Tween({ Color = Library.Theme.Light })

                if IsMobile then
                    ShiftUp = 0
                    Card:Tween({ Position = Place(0) })
                end

                if Enter then
                    Submit()
                end
            end))

            table.insert(Connections, Library:Connect(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"), function()
                task.wait()

                if not Closing then
                    Layout()
                end
            end))

            table.insert(Connections, Library:Connect(Library.PopupScale.Instance:GetPropertyChangedSignal("Scale"), function()
                if not Closing then
                    Layout()
                end
            end))

            -- open
            Library.ActiveKeyWindow = Controller
            Library.TouchShields[Backdrop.Instance] = 199

            Layout()
            Card.Instance.Position = Place(14)
            Card:Tween({ Position = Place(0) })
            Backdrop:FadeDescendants(true)

            if StartMessage then
                SetStatus("error", StartMessage)
            end

            if not IsMobile then
                task.delay(Library.Animation.Time + 0.1, function()
                    if not Closing then
                        pcall(function()
                            Input.Instance:CaptureFocus()
                        end)
                    end
                end)
            end

            if Wait then
                return Await()
            end

            return Controller
        end
    end

    Library.Notification = function(Self, Params)
        if Library.Silent then return end

        Params = Params or { }

        local Title = Params.Name or Params.Title or "Notification"
        local Content = Params.Description or Params.Content or ""
        local Icon = Params.Icon or "bell"
        local Accent = Params.Color or Library.Theme.Accent
        local Duration = Params.Duration or 5

        local CardW = 300
        local Bounds = Vector2.new(0, 0)

        if Content ~= "" then
            Bounds = MeasureText(Content, 14, CardW - 26, UiFont)
        end

        local CardH = 38 + (Content ~= "" and Bounds.Y + 6 or 0) + 18
        local ActionsY = CardH - 18
        local Actions = type(Params.Actions) == "table" and Params.Actions or { }

        if #Actions > 3 then Actions = { Actions[1], Actions[2], Actions[3] } end
        if #Actions > 0 then CardH += 32 end

        local Items = { }

        Items.Frame = MakeFrame({
            Parent = Library.Holder.Instance,
            Anchor = Vector2.new(1, 0),
            Pos = UDim2.new(1, 340, 0, 15),
            Size = UDim2.fromOffset(CardW, CardH),
            Color = "Section",
            Round = 10,
            Z = 80
        })

        Items.Icon = MakeImage({
            Parent = Items.Frame.Instance,
            Icon = Icon,
            Pos = UDim2.fromOffset(13, 11),
            Size = UDim2.fromOffset(18, 18),
            Raw = Accent,
            Z = 81
        })

        Items.Title = MakeText({
            Parent = Items.Frame.Instance,
            Text = Title,
            TextSize = 15,
            Pos = UDim2.fromOffset(40, 10),
            Size = UDim2.new(1, -70, 0, 20),
            Color = "Text",
            Truncate = true,
            Z = 81
        })

        Items.Close = MakeImage({
            Parent = Items.Frame.Instance,
            Icon = "x",
            Anchor = Vector2.new(1, 0),
            Pos = UDim2.new(1, -13, 0, 13),
            Size = UDim2.fromOffset(14, 14),
            Color = "DimText",
            Z = 82
        })

        Items.CloseHit = MakeButton({
            Parent = Items.Frame.Instance,
            Anchor = Vector2.new(1, 0),
            Pos = UDim2.new(1, -8, 0, 8),
            Size = UDim2.fromOffset(24, 24),
            Z = 83
        })

        if Content ~= "" then
            Items.Body = MakeText({
                Parent = Items.Frame.Instance,
                Text = Content,
                TextSize = 14,
                Pos = UDim2.fromOffset(13, 35),
                Size = UDim2.new(1, -26, 0, Bounds.Y),
                Color = "DimText",
                Wrap = true,
                Z = 81
            })

            Items.Body.Instance.TextYAlignment = Enum.TextYAlignment.Top
        end

        Items.BarBack = MakeFrame({
            Parent = Items.Frame.Instance,
            Pos = UDim2.new(0, 13, 1, -12),
            Size = UDim2.new(1, -26, 0, 5),
            Color = "Element",
            Round = 4,
            Z = 81
        })

        Items.BarFill = MakeFrame({
            Parent = Items.BarBack.Instance,
            Size = UDim2.new(1, 0, 1, 0),
            Raw = Color3.new(1, 1, 1),
            Round = 4,
            Z = 82
        })

        Library:RegisterGradient(Library:Create("UIGradient", {
            Parent = Items.BarFill.Instance
        }).Instance)

        local Notif = {
            Items = Items,
            Dead = false,
            Height = CardH
        }

        table.insert(Library.Notifs, Notif)

        local function StackHeight(Stop)
            local Y = 15

            for _, Value in Library.Notifs do
                if Value == Stop then break end
                if Value.Dead then continue end

                Y += Value.Height + 10
            end

            return Y
        end

        local function Reflow()
            local Info = TweenInfo.new(0.3, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
            local Y = 15

            for _, Value in Library.Notifs do
                if Value.Dead then continue end

                Library:Tween({ Position = UDim2.new(1, -15, 0, Y) }, Info, Value.Items.Frame.Instance)
                Y += Value.Height + 10
            end
        end

        local StartY = StackHeight(Notif)
        local SlideIn = TweenInfo.new(0.45, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)

        Items.Frame.Instance.Position = UDim2.new(1, 340, 0, StartY)
        Items.Frame:Tween({ Position = UDim2.new(1, -15, 0, StartY) }, SlideIn)

        local function Dismiss()
            if Notif.Dead then return end
            Notif.Dead = true

            local Fade = TweenInfo.new(0.25, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
            local Current = Items.Frame.Instance.Position
            local Lift = UDim2.new(1, -15, 0, Current.Y.Offset - 14)

            Library:Tween({ Position = Lift }, Fade, Items.Frame.Instance)
            Items.Frame:FadeDescendants(false)

            task.delay(0.3, function()
                local Index = table.find(Library.Notifs, Notif)
                if Index then table.remove(Library.Notifs, Index) end

                Items.Frame.Instance:Destroy()
                Reflow()
            end)
        end

        Items.CloseHit:Connect("MouseButton1Down", Dismiss)

        -- Actions = { { Text = "Undo", Callback = function() end }, ... } (up to three buttons under the text)
        if #Actions > 0 then
            local Gap = 8
            local ButtonW = (CardW - 26 - Gap * (#Actions - 1)) / #Actions

            for Index, Action in Actions do
                local Button = MakeFrame({
                    Parent = Items.Frame.Instance,
                    Pos = UDim2.fromOffset(13 + (Index - 1) * (ButtonW + Gap), ActionsY),
                    Size = UDim2.fromOffset(ButtonW, 26),
                    Color = "Element",
                    Round = 6,
                    Z = 81
                })

                MakeText({
                    Parent = Button.Instance,
                    Text = tostring(Action.Text or Action.Name or "OK"),
                    TextSize = 13,
                    Size = UDim2.new(1, 0, 1, 0),
                    Color = "Text",
                    Align = Enum.TextXAlignment.Center,
                    Truncate = true,
                    Z = 82
                })

                local Hit = MakeButton({
                    Parent = Button.Instance,
                    Z = 83
                })

                Button:OnHover(function()
                    Button:Tween({ BackgroundColor3 = Library.Theme.Light })
                end, function()
                    Button:Tween({ BackgroundColor3 = Library.Theme.Element })
                end)

                Hit:Connect("MouseButton1Down", function()
                    if Notif.Dead then return end

                    if type(Action.Callback) == "function" then
                        Library:SafeCall(Action.Callback)
                    end

                    Dismiss()
                end)
            end
        end

        local Countdown = TweenInfo.new(Duration, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
        Library:Tween({ Size = UDim2.new(0, 0, 1, 0) }, Countdown, Items.BarFill.Instance)

        task.delay(Duration, Dismiss)
    end

    -- Codexa:Notice({ ... }) shows an in-window notice in the first window (see Window:Notice)
    Library.Notice = function(Self, Params)
        local First = Library.Windows[1]

        if First and First.Notice then
            return First:Notice(Params)
        end
    end

    Library.MobileHolder = nil
    Library.MobileObjects = { }
    Library.MobileToggleCount = 0
    Library.MobileBindCount = 0

    local MobileSize = 46
    local MobileGap = 8

    local function EnsureMobileHolder()
        if Library.MobileHolder then return Library.MobileHolder end

        Library.MobileHolder = Library:Create("ScreenGui", {
            Parent = GetHui(),
            Name = "\0",
            ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
            ResetOnSpawn = false,
            IgnoreGuiInset = true,
            DisplayOrder = 1002
        })

        return Library.MobileHolder
    end

    local function AnyWindowOpen()
        for _, Window in Library.Windows do
            if Window.IsOpen then return true end
        end

        return false
    end

    local function ShortLabel(Name)
        Name = tostring(Name or "")

        local Words = string.split(Name, " ")

        if #Words > 1 then
            local Letters = ""

            for _, Word in Words do
                if Word ~= "" and #Letters < 3 then
                    Letters ..= string.upper(string.sub(Word, 1, 1))
                end
            end

            if Letters ~= "" then return Letters end
        end

        return string.upper(string.sub(Name, 1, 3))
    end

    local function MakeFloatButton(Params)
        local Holder = EnsureMobileHolder()

        local Object = {
            Visible = true,
            Active = false,
            Pos = Vector2.new(0, 0)
        }

        local Button = Library:Create("TextButton", {
            Parent = Holder.Instance,
            Name = "\0",
            Text = "",
            AutoButtonColor = false,
            Size = UDim2.fromOffset(MobileSize, MobileSize),
            BackgroundTransparency = 0.1,
            BorderSizePixel = 0,
            ZIndex = 2
        })

        Button:AddToTheme({
            BackgroundColor3 = function()
                return Object.Active and Library.Theme.AccentSoft or Library.Theme.Section
            end
        })

        Corner(Button.Instance, MobileSize / 2)

        local Stroke = Library:Create("UIStroke", {
            Parent = Button.Instance,
            Thickness = 1.5,
            Transparency = 0.25,
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        })

        Stroke:AddToTheme({
            Color = function()
                return Object.Active and Library.Theme.Accent or Library.Theme.DimText
            end
        })

        if Params.Icon then
            MakeImage({
                Parent = Button.Instance,
                Icon = Params.Icon,
                Anchor = Vector2.new(0.5, 0.5),
                Pos = UDim2.fromScale(0.5, 0.5),
                Size = UDim2.fromOffset(24, 24),
                Color = "Text",
                Z = 3
            })
        else
            MakeText({
                Parent = Button.Instance,
                Text = Params.Label or "",
                TextSize = 14,
                Bold = true,
                Size = UDim2.new(1, 0, 1, 0),
                Color = "Text",
                Align = Enum.TextXAlignment.Center,
                Z = 3
            })
        end

        if Params.Caption then
            local Caption = MakeText({
                Parent = Button.Instance,
                Text = Params.Caption,
                TextSize = 11,
                Anchor = Vector2.new(0.5, 0),
                Pos = UDim2.new(0.5, 0, 1, 3),
                Size = UDim2.fromOffset(90, 14),
                Color = "DimText",
                Align = Enum.TextXAlignment.Center,
                Truncate = true,
                Z = 3
            })

            Caption.Instance.TextStrokeTransparency = 0.6
        end

        local function Clamp(Vec)
            local Vp = workspace.CurrentCamera.ViewportSize

            return Vector2.new(
                math.clamp(Vec.X, 0, math.max(Vp.X - MobileSize, 0)),
                math.clamp(Vec.Y, 0, math.max(Vp.Y - MobileSize, 0))
            )
        end

        function Object:SetPosition(Vec)
            Object.Pos = Clamp(Vec)
            Button.Instance.Position = UDim2.fromOffset(Object.Pos.X, Object.Pos.Y)
        end

        function Object:Reset()
            if Params.GetDefault then
                Object:SetPosition(Params.GetDefault())
            end
        end

        function Object:SetVisible(Bool)
            Object.Visible = Bool and true or false
            Button.Instance.Visible = Object.Visible
        end

        function Object:SetActive(Bool)
            Object.Active = Bool and true or false

            local Info = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

            Library:Tween({
                BackgroundColor3 = Object.Active and Library.Theme.AccentSoft or Library.Theme.Section
            }, Info, Button.Instance)

            Library:Tween({
                Color = Object.Active and Library.Theme.Accent or Library.Theme.DimText
            }, Info, Stroke.Instance)
        end

        function Object:Destroy()
            for Index, Value in Library.MobileObjects do
                if Value == Object then
                    table.remove(Library.MobileObjects, Index)
                    break
                end
            end

            Button.Instance:Destroy()
        end

        local Press

        Library:Connect(Button.Instance.InputBegan, function(Input)
            local IsTouch = Input.UserInputType == Enum.UserInputType.Touch
            local IsClick = Input.UserInputType == Enum.UserInputType.MouseButton1

            if not IsTouch and not IsClick then return end
            if Press then return end

            local Drag = Params.CanDrag == nil or Params.CanDrag()

            Press = {
                Input = Input,
                Origin = Input.Position,
                Start = Object.Pos,
                Moved = false,
                Drag = Drag
            }

            if not Drag and Params.OnPress then
                Library:SafeCall(Params.OnPress)
            end

            local Watch

            Watch = Input.Changed:Connect(function()
                if Input.UserInputState ~= Enum.UserInputState.End then return end

                Watch:Disconnect()

                local Done = Press
                Press = nil

                if not Done then return end

                if Done.Drag then
                    if not Done.Moved and Params.OnTap then
                        Library:SafeCall(Params.OnTap)
                    end
                elseif Params.OnRelease then
                    Library:SafeCall(Params.OnRelease)
                end
            end)
        end)

        Library:Connect(UserInputService.InputChanged, function(Input)
            if not Press or not Press.Drag then return end

            local Same = Input == Press.Input
            or (Press.Input.UserInputType == Enum.UserInputType.MouseButton1
            and Input.UserInputType == Enum.UserInputType.MouseMovement)

            if not Same then return end

            local Delta = Input.Position - Press.Origin

            if not Press.Moved and Delta.Magnitude < 8 then return end

            Press.Moved = true
            Object:SetPosition(Vector2.new(Press.Start.X + Delta.X, Press.Start.Y + Delta.Y))
        end)

        Object:Reset()
        table.insert(Library.MobileObjects, Object)

        return Object
    end

    Library.ResetMobileLayout = function(Self)
        for _, Object in Library.MobileObjects do
            Object:Reset()
        end
    end

    Library:Connect(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"), function()
        task.wait()

        for _, Object in Library.MobileObjects do
            Object:SetPosition(Object.Pos)
        end
    end)

    -- floating button that opens / closes a window (a phone has no menu key)
    Library.MakeMobileToggle = function(Self, Window)
        Library.MobileToggleCount += 1

        local Index = Library.MobileToggleCount

        local Float = MakeFloatButton({
            Icon = Window.Icon,
            GetDefault = function()
                local Vp = workspace.CurrentCamera.ViewportSize
                local Safe = Library:GetSafeInsets()

                return Vector2.new(
                    Safe.Left + 14 + (Index - 1) * (MobileSize + MobileGap),
                    Vp.Y * 0.28
                )
            end,
            OnTap = function()
                Window:SetOpen(not Window.IsOpen)
            end
        })

        Float:SetActive(Window.IsOpen)

        return Float
    end

    -- on-screen stand-in for a keyboard keybind
    Library.AddMobileBind = function(Self, Params)
        Params = Params or { }

        local Bind = { Visible = false }

        if not Floating then
            function Bind:SetVisible() end
            function Bind:SetActive() end
            function Bind:Destroy() end

            return Bind
        end

        Library.MobileBindCount += 1

        local Index = Library.MobileBindCount

        local Float = MakeFloatButton({
            Label = ShortLabel(Params.Name),
            Caption = Params.Name,
            GetDefault = function()
                local Vp = workspace.CurrentCamera.ViewportSize
                local Safe = Library:GetSafeInsets()
                local Step = MobileSize + MobileGap + 14
                local PerColumn = math.max(1, math.floor((Vp.Y * 0.6) / Step))
                local Column = math.floor((Index - 1) / PerColumn)
                local Row = (Index - 1) % PerColumn

                return Vector2.new(
                    Vp.X - Safe.Right - 14 - MobileSize - Column * (MobileSize + MobileGap),
                    Vp.Y * 0.18 + Row * Step
                )
            end,
            CanDrag = AnyWindowOpen,
            OnPress = Params.OnPress,
            OnRelease = Params.OnRelease
        })

        Float:SetVisible(Params.Visible == true)
        Bind.Visible = Float.Visible

        function Bind:SetVisible(Bool)
            Float:SetVisible(Bool)
            Bind.Visible = Float.Visible
        end

        function Bind:SetActive(Bool)
            Float:SetActive(Bool)
        end

        function Bind:Destroy()
            Float:Destroy()
        end

        return Bind
    end

    Library.Window = function(Self, Params)
        Params = Params or { }

        local W = Library.WindowWidth
        local H = Library.WindowHeight
        local TopH = 51
        local Gap = 10
        local RailH = 50
        local RailMinW = 120
        local MainX = 0
        local RailGap = 14
        local RailY = H + RailGap
        local RootW = W
        local RootH = RailY + RailH
        local ColW = math.floor((W - 46) / 2)
        local Col2X = ColW + 16
        local RailCenterX = math.floor(W / 2)
        local MaxRailW = W - 60
        local SubX = 262
        local SubH = TopH - 1
        local MaxSubW = 262

        local Window = {
            Name = Params.Name or "codexa",
            Icon = Params.Icon or Library.DefaultIcon,
            IsOpen = true,
            Tabs = { },
            Current = nil,
            ContentW = W - 30,
            ContentH = H - 80,
            ColW = ColW,
            Col2X = Col2X,
            Items = { }
        }

        if Params.Accent then
            Library.ScriptAccent = Params.Accent
        end

        if Params.Accent and not Library.AutoAccentLoaded then
            Library:SetAccent(Params.Accent)
        end

        local Items = { }
        local Viewport = workspace.CurrentCamera.ViewportSize
        local Scale = Library:GetScreenScale()

        Items.Root = MakeFrame({
            Parent = Library.Holder.Instance,
            Pos = UDim2.fromOffset(
                Viewport.X / (2 * Scale) - RootW / 2,
                Viewport.Y / (2 * Scale) - RootH / 2
            ),
            Size = UDim2.fromOffset(RootW, RootH),
            Z = 1
        })

        Items.Main = MakeFrame({
            Parent = Items.Root.Instance,
            Pos = UDim2.fromOffset(MainX, 0),
            Size = UDim2.fromOffset(W, H),
            Color = "Background",
            Round = 10,
            Clip = true,
            Z = 1
        })

        Items.Rail = MakeFrame({
            Parent = Items.Root.Instance,
            Pos = UDim2.fromOffset(RailCenterX - math.floor(RailMinW / 2), RailY),
            Size = UDim2.fromOffset(RailMinW, RailH),
            Color = "Section",
            Round = 14,
            Clip = true,
            Z = 20
        })

        Library:Create("UIStroke", {
            Parent = Items.Rail.Instance,
            Color = Library.Theme.Element,
            Thickness = 1
        }):AddToTheme({ Color = "Element" })

        Items.TopBar = MakeFrame({
            Parent = Items.Main.Instance,
            Size = UDim2.fromOffset(W, TopH),
            Color = "Section",
            Round = 10,
            Z = 2
        })

        MakeFrame({
            Parent = Items.TopBar.Instance,
            Pos = UDim2.fromOffset(0, TopH - 12),
            Size = UDim2.fromOffset(W, 12),
            Color = "Section",
            Z = 2
        })

        Items.SubBar = MakeFrame({
            Parent = Items.TopBar.Instance,
            Pos = UDim2.fromOffset(SubX, 0),
            Size = UDim2.fromOffset(MaxSubW, SubH),
            Clip = true,
            Z = 20
        })

        Items.TopLine = MakeFrame({
            Parent = Items.Main.Instance,
            Pos = UDim2.fromOffset(0, 50),
            Size = UDim2.fromOffset(W, 1),
            Color = "Element",
            Z = 3
        })

        Items.HubIcon = MakeImage({
            Parent = Items.TopBar.Instance,
            Icon = Window.Icon,
            Pos = UDim2.fromOffset(10, 10),
            Size = UDim2.fromOffset(30, 30),
            Raw = Color3.new(1, 1, 1),
            Fit = true,
            Z = 3
        })

        Items.Search = MakeFrame({
            Parent = Items.TopBar.Instance,
            Pos = UDim2.fromOffset(50, 11),
            Size = UDim2.fromOffset(200, 30),
            Color = "Element",
            Round = 5,
            Z = 3
        })

        MakeImage({
            Parent = Items.Search.Instance,
            Icon = "search",
            Pos = UDim2.fromOffset(7, 7),
            Size = UDim2.fromOffset(16, 16),
            Color = "DimText",
            Z = 4
        })

        Items.SearchBox = MakeInput({
            Parent = Items.Search.Instance,
            Placeholder = "search",
            Pos = UDim2.fromOffset(30, -1),
            Size = UDim2.new(1, -62, 1, 0),
            TextSize = 15,
            Z = 4
        })

        -- opens the command palette (Ctrl+K on a keyboard)
        Items.PaletteIcon = MakeImage({
            Parent = Items.Search.Instance,
            Icon = "command",
            Anchor = Vector2.new(1, 0.5),
            Pos = UDim2.new(1, -7, 0.5, 0),
            Size = UDim2.fromOffset(15, 15),
            Color = "DimText",
            Z = 4
        })

        Items.PaletteHit = MakeButton({
            Parent = Items.Search.Instance,
            Anchor = Vector2.new(1, 0.5),
            Pos = UDim2.new(1, -2, 0.5, 0),
            Size = UDim2.fromOffset(26, 26),
            Z = 6
        })

        Items.PaletteHit:OnHover(function()
            Items.PaletteIcon:Tween({ ImageColor3 = Library.Theme.Text })
        end, function()
            Items.PaletteIcon:Tween({ ImageColor3 = Library.Theme.DimText })
        end)

        Items.Username = MakeText({
            Parent = Items.TopBar.Instance,
            Text = LocalPlayer.DisplayName,
            TextSize = 15,
            Anchor = Vector2.new(1, 0),
            Pos = UDim2.new(1, -56, 0, 8),
            Size = UDim2.fromOffset(130, 18),
            Color = "Text",
            Align = Enum.TextXAlignment.Right,
            Truncate = true,
            Z = 3
        })

        Items.Version = MakeFrame({
            Parent = Items.TopBar.Instance,
            Anchor = Vector2.new(1, 0),
            Pos = UDim2.new(1, -56, 0, 29),
            Size = UDim2.fromOffset(36, 14),
            Color = "Background",
            Round = 3,
            Z = 3
        })

        Library:Create("UIStroke", {
            Parent = Items.Version.Instance,
            Color = Library.Theme.Element,
            Thickness = 1
        }):AddToTheme({ Color = "Element" })

        MakeText({
            Parent = Items.Version.Instance,
            Text = "v" .. Library.Version,
            TextSize = 12,
            Size = UDim2.new(1, 0, 1, 0),
            Color = "DimText",
            Align = Enum.TextXAlignment.Center,
            Z = 4
        })

        local function MakeAvatar(Parent, Props)
            local Avatar = Library:Create("ImageLabel", {
                Parent = Parent,
                Name = "\0",
                AnchorPoint = Props.Anchor or Vector2.new(0, 0),
                Position = Props.Pos,
                Size = UDim2.fromOffset(Props.Size, Props.Size),
                BackgroundColor3 = Library.Theme.Element,
                ZIndex = Props.Z,
                BorderSizePixel = 0,
                Image = "rbxthumb://type=AvatarHeadShot&id="
                .. LocalPlayer.UserId
                .. "&w=" .. Props.Res .. "&h=" .. Props.Res
            }):AddToTheme({ BackgroundColor3 = "Element" })

            Corner(Avatar.Instance, Props.Round)
            return Avatar
        end

        Items.Avatar = MakeAvatar(Items.TopBar.Instance, {
            Anchor = Vector2.new(1, 0.5),
            Pos = UDim2.new(1, -10, 0.5, 0),
            Size = 30,
            Res = 60,
            Round = 20,
            Z = 3
        })

        Items.ProfileHit = MakeButton({
            Parent = Items.TopBar.Instance,
            Anchor = Vector2.new(1, 0),
            Pos = UDim2.new(1, -4, 0, 8),
            Size = UDim2.fromOffset(42, 36),
            Z = 5
        })

        -- Profile window ------------------------------------------------------------------------------------------------
        -- Tapping the avatar in the top bar slides the main window aside and opens a profile window next to it: the player's
        -- 3D character (drag it to turn it), the account, the key / license information of Codexa:KeySystem and the
        -- interface settings. When the screen is too narrow for two windows side by side (phones), the profile window
        -- slides in over the right side of the main window instead.
        local Profile = {
            IsOpen = false,
            Debounce = false,
            Overlay = false
        }

        local ScalePercent = 100
        local ScaleValue, ScaleFill, ScaleKnob, KeyText
        local RefreshProfilePos

        do
            local ProfW = 300
            local ProfGap = 12
            local ProfPad = 12
            local CardH = math.clamp(H - 300, 160, 200)
            local Inner = ProfW - ProfPad * 2
            local CardPad = 12
            local CW = Inner - 8 - CardPad * 2
            local ShiftApplied = 0

            local KeyGreen = Color3.fromRGB(72, 214, 168)
            local KeyOrange = Color3.fromRGB(255, 170, 60)
            local KeyRed = Color3.fromRGB(235, 87, 87)

            local SlideBase = TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)

            local function GetSlide()
                return Library.ReduceMotion and TweenInfo.new(0.01) or SlideBase
            end

            local ProfileWin = MakeFrame({
                Parent = Items.Root.Instance,
                Pos = UDim2.fromOffset(W - 24, 0),
                Size = UDim2.fromOffset(ProfW, H),
                Color = "Background",
                Round = 10,
                Clip = true,
                Z = 41
            })

            ProfileWin.Instance.Visible = false
            ProfileWin.Instance.Active = true

            Library:Create("UIStroke", {
                Parent = ProfileWin.Instance,
                Color = Library.Theme.Element,
                Thickness = 1
            }):AddToTheme({ Color = "Element" })

            -- helpers ---------------------------------------------------------------------------------------------------

            local function CopyText(Text, What)
                local Set = setclipboard or toclipboard or set_clipboard

                if Set and pcall(Set, tostring(Text)) then
                    Library:Notification({
                        Name = What .. " copied",
                        Description = "It is in your clipboard.",
                        Icon = "copy",
                        Duration = 3
                    })
                else
                    Library:Notification({
                        Name = "Could not copy",
                        Description = "This executor cannot write to the clipboard.",
                        Icon = "triangle-alert",
                        Duration = 3
                    })
                end
            end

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

            -- 3D character card ------------------------------------------------------------------------------------------

            local ViewCard = MakeFrame({
                Parent = ProfileWin.Instance,
                Pos = UDim2.fromOffset(ProfPad, ProfPad),
                Size = UDim2.fromOffset(Inner, CardH),
                Color = "Section",
                Round = 10,
                Clip = true,
                Z = 42
            })

            local Glow = MakeFrame({
                Parent = ViewCard.Instance,
                Size = UDim2.new(1, 0, 1, 0),
                Color = "Accent",
                Z = 42
            })

            Library:Create("UIGradient", {
                Parent = Glow.Instance,
                Rotation = 90,
                Transparency = NumberSequence.new({
                    NumberSequenceKeypoint.new(0, 1),
                    NumberSequenceKeypoint.new(1, 0.72)
                })
            })

            -- shown while the 3D model is not there (still loading, or the character could not be copied)
            local Bust = Library:Create("ImageLabel", {
                Parent = ViewCard.Instance,
                Name = "\0",
                BackgroundTransparency = 1,
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.new(0.5, 0, 0.5, 0),
                Size = UDim2.fromOffset(150, 150),
                ZIndex = 43,
                BorderSizePixel = 0,
                Image = "rbxthumb://type=AvatarBust&id=" .. LocalPlayer.UserId .. "&w=150&h=150"
            })

            local Viewport = Library:Create("ViewportFrame", {
                Parent = ViewCard.Instance,
                Name = "\0",
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 1, 0),
                ZIndex = 44,
                BorderSizePixel = 0,
                Ambient = Color3.fromRGB(150, 150, 165),
                LightColor = Color3.fromRGB(255, 246, 236),
                LightDirection = Vector3.new(-0.4, -0.7, 1),
                ImageTransparency = 1
            })

            Corner(Viewport.Instance, 10)

            local ViewCamera = Instance.new("Camera")
            ViewCamera.FieldOfView = 32
            ViewCamera.Parent = Viewport.Instance
            Viewport.Instance.CurrentCamera = ViewCamera

            local World = Instance.new("WorldModel")
            World.Parent = Viewport.Instance

            local Hint = MakeText({
                Parent = ViewCard.Instance,
                Text = "Drag to rotate",
                TextSize = 12,
                Anchor = Vector2.new(0.5, 1),
                Pos = UDim2.new(0.5, 0, 1, -8),
                Size = UDim2.fromOffset(Inner - 20, 14),
                Color = "DimText",
                Align = Enum.TextXAlignment.Center,
                Z = 46
            })

            local Viewer = {
                Angle = math.rad(25),
                ResumeAt = 0,
                Dragging = false,
                LastX = 0,
                Offset = Vector3.zero,
                Token = 0,
                Track = nil
            }

            local Model

            local Strip = {
                Script = true, LocalScript = true, ModuleScript = true, Sound = true, BillboardGui = true,
                ForceField = true, Highlight = true, ParticleEmitter = true, Fire = true, Smoke = true,
                Sparkles = true, Beam = true, Trail = true, PointLight = true, SpotLight = true,
                SurfaceLight = true, Tool = true
            }

            local function ClearModel()
                Viewer.Token += 1

                if Viewer.Track then
                    pcall(function() Viewer.Track:Stop() end)
                    Viewer.Track = nil
                end

                if Model then
                    pcall(function() Model:Destroy() end)
                    Model = nil
                end

                Bust.Instance.Visible = true
            end

            local function Mount(Clone)
                if not Clone then return end

                for _, Item in Clone:GetDescendants() do
                    if Strip[Item.ClassName] then
                        pcall(function() Item:Destroy() end)
                    end
                end

                local RootPart = Clone:FindFirstChild("HumanoidRootPart") or Clone.PrimaryPart
                local Hum = Clone:FindFirstChildOfClass("Humanoid")

                if RootPart then RootPart.Anchored = true end

                if Hum then
                    Hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
                    Hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
                end

                Clone:PivotTo(CFrame.new(0, 0, 0))

                local Box, Size = Clone:GetBoundingBox()
                Viewer.Offset = Box.Position - Clone:GetPivot().Position

                -- the character's face points at -Z, so the camera stands on that side
                local Dist = (Size.Y * 0.5) / math.tan(math.rad(ViewCamera.FieldOfView / 2)) * 1.25
                + math.max(Size.X, Size.Z) * 0.5

                -- the camera looks a little below the middle, so the character sits higher and the hint stays clear of the feet
                local Drop = Size.Y * 0.09

                ViewCamera.CFrame = CFrame.lookAt(Vector3.new(0, -Drop, -Dist), Vector3.new(0, -Drop, 0))

                Clone.Parent = World
                Model = Clone
                Bust.Instance.Visible = false

                if Hum then
                    local Token = Viewer.Token

                    task.spawn(function()
                        pcall(function()
                            local Animator = Hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", Hum)
                            local Anim = Instance.new("Animation")

                            Anim.AnimationId = Hum.RigType == Enum.HumanoidRigType.R15
                                and "rbxassetid://507766388"
                                or "rbxassetid://180435571"

                            local Track = Animator:LoadAnimation(Anim)
                            Track.Looped = true

                            if Token ~= Viewer.Token then return end

                            Track:Play()
                            Viewer.Track = Track
                        end)
                    end)
                end
            end

            local BodyParts = {
                HumanoidRootPart = true, Head = true, Torso = true, ["Left Arm"] = true, ["Right Arm"] = true,
                ["Left Leg"] = true, ["Right Leg"] = true, UpperTorso = true, LowerTorso = true,
                LeftUpperArm = true, LeftLowerArm = true, LeftHand = true, RightUpperArm = true, RightLowerArm = true,
                RightHand = true, LeftUpperLeg = true, LeftLowerLeg = true, LeftFoot = true, RightUpperLeg = true,
                RightLowerLeg = true, RightFoot = true
            }

            -- only used when the avatar cannot be fetched: a copy of the live character with everything the game added
            -- (tools in the hand, models, loose parts) removed; only the body, clothes and accessories stay
            local function CleanLiveCopy()
                local Character = LocalPlayer.Character

                if not Character then return nil end

                local Was = Character.Archivable
                Character.Archivable = true

                local Ok, Clone = pcall(function()
                    return Character:Clone()
                end)

                Character.Archivable = Was

                if not Ok or not Clone then return nil end

                for _, Child in Clone:GetChildren() do
                    local Keep = Child:IsA("Humanoid") or Child:IsA("Accoutrement") or Child:IsA("Shirt")
                        or Child:IsA("Pants") or Child:IsA("ShirtGraphic") or Child:IsA("BodyColors")
                        or Child:IsA("CharacterMesh") or (Child:IsA("BasePart") and BodyParts[Child.Name] == true)

                    if not Keep then
                        pcall(function() Child:Destroy() end)
                    end
                end

                return Clone
            end

            -- the preview is the player's avatar as Roblox has it (no tool in the hand, no game morph). It is fetched once
            -- and kept; until it arrives the headshot stays visible.
            local function LoadCharacter()
                ClearModel()

                local Token = Viewer.Token

                if Viewer.Template then
                    local Ok, Copy = pcall(function()
                        return Viewer.Template:Clone()
                    end)

                    if Ok and Copy then
                        Mount(Copy)
                        return
                    end
                end

                task.spawn(function()
                    local Ok, Built = pcall(function()
                        return Players:CreateHumanoidModelFromUserId(LocalPlayer.UserId)
                    end)

                    if Ok and Built then
                        Built.Archivable = true
                        Viewer.Template = Built

                        if Token == Viewer.Token and Profile.IsOpen and not Model then
                            Mount(Built:Clone())
                        end

                        return
                    end

                    if Token == Viewer.Token and Profile.IsOpen and not Model then
                        Mount(CleanLiveCopy())
                    end
                end)
            end

            Library:Connect(RunService.RenderStepped, function(Delta)
                if not Model or not Model.Parent then return end
                if not ProfileWin.Instance.Visible then return end

                if Viewer.Spin ~= false and not Viewer.Dragging and os.clock() >= Viewer.ResumeAt then
                    Viewer.Angle += Delta * 0.55
                end

                local Turn = CFrame.Angles(0, Viewer.Angle, 0)

                Model:PivotTo(CFrame.new(-Turn:VectorToWorldSpace(Viewer.Offset)) * Turn)
            end)

            local TurnHit = MakeButton({
                Parent = ViewCard.Instance,
                Z = 45
            })

            TurnHit:Connect("InputBegan", function(Input)
                local IsClick = Input.UserInputType == Enum.UserInputType.MouseButton1
                local IsTouch = Input.UserInputType == Enum.UserInputType.Touch

                if not IsClick and not IsTouch then return end

                Viewer.Dragging = true
                Viewer.LastX = Input.Position.X

                if Hint.Instance.Visible then
                    Hint.Instance.Visible = false
                end
            end)

            Library:Connect(UserInputService.InputChanged, function(Input)
                if not Viewer.Dragging then return end

                local IsMove = Input.UserInputType == Enum.UserInputType.MouseMovement
                local IsTouch = Input.UserInputType == Enum.UserInputType.Touch

                if not IsMove and not IsTouch then return end

                Viewer.Angle += (Input.Position.X - Viewer.LastX) * 0.012 / Library:GetScreenScale()
                Viewer.LastX = Input.Position.X
            end)

            Library:Connect(UserInputService.InputEnded, function(Input)
                local IsClick = Input.UserInputType == Enum.UserInputType.MouseButton1
                local IsTouch = Input.UserInputType == Enum.UserInputType.Touch

                if (IsClick or IsTouch) and Viewer.Dragging then
                    Viewer.Dragging = false
                    Viewer.ResumeAt = os.clock() + 1.5
                end
            end)

            local CloseIcon = MakeImage({
                Parent = ViewCard.Instance,
                Icon = "x",
                Anchor = Vector2.new(1, 0),
                Pos = UDim2.new(1, -12, 0, 12),
                Size = UDim2.fromOffset(16, 16),
                Color = "DimText",
                Z = 47
            })

            local CloseHit = MakeButton({
                Parent = ViewCard.Instance,
                Anchor = Vector2.new(1, 0),
                Pos = UDim2.new(1, -6, 0, 6),
                Size = UDim2.fromOffset(28, 28),
                Z = 48
            })

            CloseHit:OnHover(function()
                CloseIcon:Tween({ ImageColor3 = Library.Theme.Text })
            end, function()
                CloseIcon:Tween({ ImageColor3 = Library.Theme.DimText })
            end)

            CloseHit:Connect("MouseButton1Down", function()
                Profile:SetOpen(false)
            end)

            local function ToolButton(Icon, OffsetX, OnTap)
                local Glyph = MakeImage({
                    Parent = ViewCard.Instance,
                    Icon = Icon,
                    Anchor = Vector2.new(1, 1),
                    Pos = UDim2.new(1, OffsetX, 1, -12),
                    Size = UDim2.fromOffset(16, 16),
                    Color = "DimText",
                    Z = 47
                })

                local Hit = MakeButton({
                    Parent = ViewCard.Instance,
                    Anchor = Vector2.new(1, 1),
                    Pos = UDim2.new(1, OffsetX + 6, 1, -6),
                    Size = UDim2.fromOffset(28, 28),
                    Z = 48
                })

                Hit:OnHover(function()
                    Glyph:Tween({ ImageColor3 = Library.Theme.Text })
                end, function()
                    Glyph:Tween({ ImageColor3 = Library.Theme.DimText })
                end)

                Hit:Connect("MouseButton1Down", OnTap)

                return Glyph
            end

            local SpinGlyph

            SpinGlyph = ToolButton("pause", -44, function()
                Viewer.Spin = not (Viewer.Spin ~= false)
                ApplyIcon(SpinGlyph.Instance, Viewer.Spin and "pause" or "play")
            end)

            ToolButton("rotate-ccw", -14, function()
                Viewer.Angle = math.rad(25)
                Viewer.Spin = true
                ApplyIcon(SpinGlyph.Instance, "pause")
            end)

            -- name -------------------------------------------------------------------------------------------------------

            MakeText({
                Parent = ProfileWin.Instance,
                Text = LocalPlayer.DisplayName,
                TextSize = 17,
                Bold = true,
                Pos = UDim2.fromOffset(ProfPad + 2, ProfPad + CardH + 10),
                Size = UDim2.fromOffset(Inner - 4, 22),
                Color = "Text",
                Truncate = true,
                Z = 42
            })

            if Library.Plan then
                local PlanName = tostring(Library.Plan)
                local PlanShade = string.lower(PlanName) == "free" and Color3.fromRGB(150, 156, 168) or Color3.fromRGB(255, 196, 64)

                MakeTag(ProfileWin.Instance, ResolveTag({ Text = PlanName, Color = PlanShade }), 43, UDim2.fromOffset(ProfW - ProfPad - 2, ProfPad + CardH + 13), Vector2.new(1, 0))
            end

            MakeText({
                Parent = ProfileWin.Instance,
                Text = "@" .. LocalPlayer.Name,
                TextSize = 13,
                Pos = UDim2.fromOffset(ProfPad + 2, ProfPad + CardH + 33),
                Size = UDim2.fromOffset(Inner - 4, 16),
                Color = "DimText",
                Truncate = true,
                Z = 42
            })

            MakeFrame({
                Parent = ProfileWin.Instance,
                Pos = UDim2.fromOffset(ProfPad, ProfPad + CardH + 58),
                Size = UDim2.fromOffset(Inner, 1),
                Color = "Element",
                Z = 42
            })

            -- scrolling body ---------------------------------------------------------------------------------------------

            local ScrollY = ProfPad + CardH + 66

            local Scroller = Library:Create("ScrollingFrame", {
                Parent = ProfileWin.Instance,
                Name = "\0",
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(ProfPad, ScrollY),
                Size = UDim2.fromOffset(Inner, H - ScrollY - ProfPad),
                ScrollBarThickness = 2,
                ScrollBarImageColor3 = Library.Theme.Accent,
                ScrollingDirection = Enum.ScrollingDirection.Y,
                ElasticBehavior = Enum.ElasticBehavior.Never,
                CanvasSize = UDim2.fromOffset(0, 0),
                Selectable = false,
                Active = true,
                BorderSizePixel = 0,
                ZIndex = 44
            }):AddToTheme({ ScrollBarImageColor3 = "Accent" })

            local Scroll = Scroller.Instance
            local CY = 2

            local Body = MakeFrame({
                Parent = Scroll,
                Pos = UDim2.fromOffset(CardPad, 0),
                Size = UDim2.fromOffset(CW, 10),
                Z = 44
            })

            local function Heading(Text)
                MakeText({
                    Parent = Body.Instance,
                    Text = string.upper(Text),
                    TextSize = 12,
                    Bold = true,
                    Pos = UDim2.fromOffset(2, CY),
                    Size = UDim2.fromOffset(CW, 14),
                    Color = "DimText",
                    Z = 45
                })

                CY += 22
            end

            local function Divider()
                MakeFrame({
                    Parent = Body.Instance,
                    Pos = UDim2.fromOffset(0, CY + 4),
                    Size = UDim2.fromOffset(CW, 1),
                    Color = "Element",
                    Z = 45
                })

                CY += 14
            end

            local function Stat(Name, Value, OnTap)
                MakeText({
                    Parent = Body.Instance,
                    Text = Name,
                    TextSize = 14,
                    Pos = UDim2.fromOffset(2, CY),
                    Size = UDim2.fromOffset(110, 18),
                    Color = "DimText",
                    Z = 45
                })

                local Text = MakeText({
                    Parent = Body.Instance,
                    Text = tostring(Value),
                    TextSize = 14,
                    Anchor = Vector2.new(1, 0),
                    Pos = UDim2.fromOffset(CW - 2, CY),
                    Size = UDim2.fromOffset(CW - 118, 18),
                    Color = "Text",
                    Align = Enum.TextXAlignment.Right,
                    Truncate = true,
                    Z = 45
                })

                if OnTap then
                    MakeButton({
                        Parent = Body.Instance,
                        Pos = UDim2.fromOffset(0, CY - 3),
                        Size = UDim2.fromOffset(CW, 24),
                        Z = 46
                    }):Connect("MouseButton1Down", OnTap)
                end

                CY += 24

                return Text
            end

            local function SetStatColor(Text, Color)
                Text.Instance.TextColor3 = Color
                Text:ChangeItemTheme({ TextColor3 = function() return Color end })
            end

            local function Action(Text, OnTap)
                local Button = MakeFrame({
                    Parent = Body.Instance,
                    Pos = UDim2.fromOffset(2, CY),
                    Size = UDim2.fromOffset(CW - 4, 28),
                    Color = "Light",
                    Round = 6,
                    Clip = true,
                    Z = 45
                })

                MakeText({
                    Parent = Button.Instance,
                    Text = Text,
                    TextSize = 14,
                    Size = UDim2.new(1, 0, 1, 0),
                    Color = "Text",
                    Align = Enum.TextXAlignment.Center,
                    Z = 46
                })

                local Hit = MakeButton({
                    Parent = Button.Instance,
                    Z = 47
                })

                Button:OnHover(function()
                    Button:Tween({ BackgroundColor3 = Library.Theme.Hover })
                end, function()
                    Button:Tween({ BackgroundColor3 = Library.Theme.Light })
                end)

                Hit:Connect("MouseButton1Down", OnTap)

                CY += 34

                return Button
            end

            -- cards ---------------------------------------------------------------------------------------------------
            local CardTop = 0

            local function CardStart(Title, Icon)
                CY += 4
                CardTop = CY

                MakeImage({
                    Parent = Body.Instance,
                    Icon = Icon,
                    Pos = UDim2.fromOffset(2, CY + 11),
                    Size = UDim2.fromOffset(15, 15),
                    Color = "DimIcon",
                    Z = 45
                })

                MakeText({
                    Parent = Body.Instance,
                    Text = Title,
                    TextSize = 14,
                    Bold = true,
                    Pos = UDim2.fromOffset(24, CY + 10),
                    Size = UDim2.fromOffset(CW - 30, 18),
                    Color = "Text",
                    Z = 45
                })

                CY += 40
            end

            local function CardEnd()
                CY += 4

                MakeFrame({
                    Parent = Body.Instance,
                    Pos = UDim2.fromOffset(-CardPad, CardTop),
                    Size = UDim2.fromOffset(CW + CardPad * 2, CY - CardTop),
                    Color = "Section",
                    Round = 10,
                    Z = 44
                })

                CY += 10
            end

            -- up to two tiles in a row: { Icon = "clock", Name = "Session", Value = "3m", OnTap = function() end }
            local function TileRow(Specs)
                local TileW = math.floor((CW - 8) / #Specs)

                for Index, Spec in Specs do
                    local Tile = MakeFrame({
                        Parent = Body.Instance,
                        Pos = UDim2.fromOffset((Index - 1) * (TileW + 8), CY),
                        Size = UDim2.fromOffset(TileW, 50),
                        Color = "Element",
                        Round = 8,
                        Z = 45
                    })

                    MakeImage({
                        Parent = Tile.Instance,
                        Icon = Spec.Icon,
                        Pos = UDim2.fromOffset(10, 9),
                        Size = UDim2.fromOffset(13, 13),
                        Color = "DimIcon",
                        Z = 46
                    })

                    MakeText({
                        Parent = Tile.Instance,
                        Text = Spec.Name,
                        TextSize = 12,
                        Pos = UDim2.fromOffset(29, 7),
                        Size = UDim2.fromOffset(TileW - 36, 16),
                        Color = "DimText",
                        Truncate = true,
                        Z = 46
                    })

                    Spec.Text = MakeText({
                        Parent = Tile.Instance,
                        Text = tostring(Spec.Value),
                        TextSize = 15,
                        Bold = true,
                        Pos = UDim2.fromOffset(10, 25),
                        Size = UDim2.fromOffset(TileW - 20, 20),
                        Color = "Text",
                        Truncate = true,
                        Z = 46
                    })

                    if Spec.OnTap then
                        Tile:OnHover(function()
                            Tile:Tween({ BackgroundColor3 = Library.Theme.Light })
                        end, function()
                            Tile:Tween({ BackgroundColor3 = Library.Theme.Element })
                        end)

                        MakeButton({
                            Parent = Tile.Instance,
                            Z = 47
                        }):Connect("MouseButton1Down", Spec.OnTap)
                    end
                end

                CY += 58
            end

            -- a button with a small icon: { Icon, Text, OnTap, Danger } laid out side by side
            local function IconButtons(Specs)
                local Gap = 6
                local ButtonW = math.floor((CW - 4 - Gap * (#Specs - 1)) / #Specs)

                for Index, Spec in Specs do
                    local Button = MakeFrame({
                        Parent = Body.Instance,
                        Pos = UDim2.fromOffset(2 + (Index - 1) * (ButtonW + Gap), CY),
                        Size = UDim2.fromOffset(ButtonW, 32),
                        Color = "Element",
                        Round = 7,
                        Clip = true,
                        Z = 45
                    })

                    local Glyph = { Parent = Button.Instance, Icon = Spec.Icon, Anchor = Vector2.new(0, 0.5), Pos = UDim2.new(0, 9, 0.5, 0), Size = UDim2.fromOffset(14, 14), Z = 46 }

                    if Spec.Danger then Glyph.Raw = KeyRed else Glyph.Color = "DimIcon" end

                    MakeImage(Glyph)

                    local Label = MakeText({
                        Parent = Button.Instance,
                        Text = Spec.Text,
                        TextSize = 13,
                        Pos = UDim2.fromOffset(28, 0),
                        Size = UDim2.new(1, -32, 1, 0),
                        Color = "Text",
                        Truncate = true,
                        Z = 46
                    })

                    if Spec.Danger then SetStatColor(Label, KeyRed) end

                    Button:OnHover(function()
                        Button:Tween({ BackgroundColor3 = Library.Theme.Light })
                    end, function()
                        Button:Tween({ BackgroundColor3 = Library.Theme.Element })
                    end)

                    MakeButton({
                        Parent = Button.Instance,
                        Z = 47
                    }):Connect("MouseButton1Down", Spec.OnTap)
                end

                CY += 40
            end

            -- account
            local StartedAt = os.clock()

            local function SessionText()
                local Minutes = math.floor((os.clock() - StartedAt) / 60)

                if Minutes >= 60 then
                    return math.floor(Minutes / 60) .. "h " .. Minutes % 60 .. "m"
                end

                return Minutes .. "m"
            end

            local AgeDays = LocalPlayer.AccountAge
            local AgeText = AgeDays >= 365
                and (math.floor(AgeDays / 365) .. "y " .. math.floor(AgeDays % 365 / 30) .. "m")
                or (AgeDays .. " days")

            CardStart("Account", "user")

            local SessionTile = { Icon = "clock", Name = "Session", Value = SessionText() }

            TileRow({
                { Icon = "calendar", Name = "Account age", Value = AgeText },
                SessionTile
            })

            TileRow({
                {
                    Icon = "hash",
                    Name = "User ID",
                    Value = LocalPlayer.UserId,
                    OnTap = function()
                        CopyText(LocalPlayer.UserId, "User ID")
                    end
                },
                { Icon = Library.IsMobile and "smartphone" or "monitor", Name = "Platform", Value = Library.IsMobile and "Mobile" or "PC" }
            })

            CardEnd()

            Library:Thread(function()
                while task.wait(1) do
                    if Library.Unloaded then return end

                    if ProfileWin.Instance.Visible and SessionTile.Text then
                        SessionTile.Text.Instance.Text = SessionText()
                    end
                end
            end)

            -- license (the key window result: Codexa:KeySystem fills Library.Key / Library.KeyInfo)
            local KeyInfo = Library.KeyInfo
            local UsedKey = Library.Key
            local SavedKeyName = Library.KeyName

            if type(KeyInfo) == "table" and UsedKey then
                local Expires = KeyInfo.Expires
                local Hwid = KeyInfo.Hwid or (Library.GetHwid and Library:GetHwid()) or "n/a"
                local Plan = KeyInfo.Plan or KeyInfo.Tier or KeyInfo.Note or (Expires and "Standard" or "Lifetime")

                local SavedOk, SavedFile = pcall(function()
                    return isfile(Library:GetKeyPath(SavedKeyName or Params.Name))
                end)

                local AutoOn = SavedOk and SavedFile == true

                CardStart("License", "key-round")

                -- status on the left, plan badge on the right
                local StatusDot = MakeFrame({
                    Parent = Body.Instance,
                    Pos = UDim2.fromOffset(2, CY + 6),
                    Size = UDim2.fromOffset(9, 9),
                    Raw = KeyGreen,
                    Round = 20,
                    Z = 45
                })

                local StatusText = MakeText({
                    Parent = Body.Instance,
                    Text = "Active",
                    TextSize = 14,
                    Bold = true,
                    Pos = UDim2.fromOffset(17, CY + 1),
                    Size = UDim2.fromOffset(110, 18),
                    Color = "Text",
                    Z = 45
                })

                local PlanColor = string.lower(tostring(Plan)) == "free" and Color3.fromRGB(150, 156, 168) or Color3.fromRGB(255, 196, 64)

                MakeTag(Body.Instance, ResolveTag({ Text = tostring(Plan), Color = PlanColor }), 45, UDim2.fromOffset(CW - 2, CY + 2), Vector2.new(1, 0))

                CY += 28

                -- how much of the key is left (a full bar is 30 days or more)
                local Track = MakeFrame({
                    Parent = Body.Instance,
                    Pos = UDim2.fromOffset(2, CY),
                    Size = UDim2.fromOffset(CW - 4, 8),
                    Color = "Element",
                    Round = 4,
                    Z = 45
                })

                local Fill = MakeFrame({
                    Parent = Track.Instance,
                    Size = UDim2.new(1, 0, 1, 0),
                    Raw = KeyGreen,
                    Round = 4,
                    Z = 46
                })

                CY += 16

                local LeftText = MakeText({
                    Parent = Body.Instance,
                    Text = "",
                    TextSize = 13,
                    Bold = true,
                    Pos = UDim2.fromOffset(2, CY),
                    Size = UDim2.fromOffset(CW / 2, 16),
                    Color = "Text",
                    Z = 45
                })

                MakeText({
                    Parent = Body.Instance,
                    Text = Expires and ("Ends " .. os.date("%d %b %Y", Expires)) or "No expiry",
                    TextSize = 13,
                    Anchor = Vector2.new(1, 0),
                    Pos = UDim2.fromOffset(CW - 2, CY),
                    Size = UDim2.fromOffset(CW / 2 - 4, 16),
                    Color = "DimText",
                    Align = Enum.TextXAlignment.Right,
                    Z = 45
                })

                CY += 26

                local function PaintLeft()
                    if not Expires then
                        LeftText.Instance.Text = "Unlimited"
                        Fill.Instance.Size = UDim2.new(1, 0, 1, 0)
                        return
                    end

                    local Left = Expires - os.time()
                    local Color = Left < 86400 and KeyRed or (Left < 3 * 86400 and KeyOrange or KeyGreen)

                    LeftText.Instance.Text = FormatLeft(Left) .. (Left > 0 and " left" or "")
                    Fill.Instance.Size = UDim2.new(math.clamp(Left / (30 * 86400), Left > 0 and 0.04 or 0, 1), 0, 1, 0)
                    Fill.Instance.BackgroundColor3 = Color
                    StatusDot.Instance.BackgroundColor3 = Left <= 0 and KeyRed or (Left < 3 * 86400 and Color or KeyGreen)

                    if Left <= 0 then
                        StatusText.Instance.Text = "Expired"
                    elseif Left < 3 * 86400 then
                        StatusText.Instance.Text = "Expiring soon"
                    end
                end

                PaintLeft()

                Stat("Key", MaskKey(UsedKey), function()
                    CopyText(UsedKey, "Key")
                end)

                Stat("Device ID", ShortId(Hwid), function()
                    CopyText(Hwid, "Device ID")
                end)

                local AutoStat = Stat("Auto sign-in", AutoOn and "On" or "Off")
                if AutoOn then SetStatColor(AutoStat, KeyGreen) end

                CY += 6

                IconButtons({
                    {
                        Icon = "copy",
                        Text = "Key",
                        OnTap = function()
                            CopyText(UsedKey, "Key")
                        end
                    },
                    {
                        Icon = "fingerprint",
                        Text = "Device",
                        OnTap = function()
                            CopyText(Hwid, "Device ID")
                        end
                    },
                    {
                        Icon = "log-out",
                        Text = "Log out",
                        Danger = true,
                        OnTap = function()
                            Library:Dialog({
                                Title = "Log out?",
                                Content = "The saved key is removed and the menu closes. You will be asked for a key the next time you run the script.",
                                Icon = "log-out",
                                ConfirmText = "Log out",
                                Danger = true,
                                OnConfirm = function()
                                    Library:ForgetKey(SavedKeyName or Params.Name)
                                    Window:SetOpen(false)

                                    task.delay(Library.Animation.Time + 0.12, function()
                                        Library:Unload()
                                    end)
                                end
                            })
                        end
                    }
                })

                CardEnd()

                -- one tick per second: the countdown, the bar and their colors
                Library:Thread(function()
                    while task.wait(1) do
                        if Library.Unloaded then return end

                        if Expires and ProfileWin.Instance.Visible then
                            PaintLeft()
                        end
                    end
                end)
            end

            -- interface settings
            CardStart("Interface", "sliders-horizontal")

            MakeText({
                Parent = Body.Instance,
                Text = "Interface scale",
                TextSize = 14,
                Pos = UDim2.fromOffset(2, CY),
                Size = UDim2.fromOffset(140, 18),
                Color = "DimText",
                Z = 45
            })

            ScaleValue = MakeText({
                Parent = Body.Instance,
                Text = "100%",
                TextSize = 14,
                Anchor = Vector2.new(1, 0),
                Pos = UDim2.fromOffset(CW - 2, CY),
                Size = UDim2.fromOffset(60, 18),
                Color = "Text",
                Align = Enum.TextXAlignment.Right,
                Z = 45
            })

            local ScaleTrack = MakeFrame({
                Parent = Body.Instance,
                Pos = UDim2.fromOffset(2, CY + 28),
                Size = UDim2.fromOffset(CW - 4, 8),
                Color = "Light",
                Round = 20,
                Z = 45
            })

            ScaleFill = MakeFrame({
                Parent = ScaleTrack.Instance,
                Size = UDim2.new(0.5, 0, 1, 0),
                Raw = Color3.new(1, 1, 1),
                Round = 20,
                Z = 46
            })

            Library:RegisterGradient(Library:Create("UIGradient", {
                Parent = ScaleFill.Instance
            }).Instance)

            ScaleKnob = MakeFrame({
                Parent = ScaleTrack.Instance,
                Anchor = Vector2.new(0.5, 0.5),
                Pos = UDim2.new(0.5, 0, 0.5, 0),
                Size = UDim2.fromOffset(12, 12),
                Raw = Color3.fromRGB(197, 197, 197),
                Round = 20,
                Z = 47
            })

            local ScaleHit = MakeButton({
                Parent = Body.Instance,
                Pos = UDim2.fromOffset(-4, CY + 22),
                Size = UDim2.fromOffset(CW + 8, 22),
                Z = 48
            })

            CY += 48

            local ScaleGrab = false

            local function ApplyScale(Input)
                local Base = ScaleTrack.Instance
                local Span = (Input.Position.X - Base.AbsolutePosition.X) / Base.AbsoluteSize.X

                ScalePercent = Library:Round(50 + math.clamp(Span, 0, 1) * 100, 5)

                local Normal = (ScalePercent - 50) / 100

                ScaleValue.Instance.Text = tostring(ScalePercent) .. "%"
                ScaleFill.Instance.Size = UDim2.new(Normal, 0, 1, 0)
                ScaleKnob.Instance.Position = UDim2.new(Normal, 0, 0.5, 0)
            end

            ScaleHit:Connect("InputBegan", function(Input)
                local IsClick = Input.UserInputType == Enum.UserInputType.MouseButton1
                local IsTouch = Input.UserInputType == Enum.UserInputType.Touch

                if not IsClick and not IsTouch then return end

                ScaleGrab = true
                ApplyScale(Input)
            end)

            Library:Connect(UserInputService.InputEnded, function(Input)
                local IsClick = Input.UserInputType == Enum.UserInputType.MouseButton1
                local IsTouch = Input.UserInputType == Enum.UserInputType.Touch

                if (IsClick or IsTouch) and ScaleGrab then
                    ScaleGrab = false
                    Library.UserScale = ScalePercent / 100
                    UpdateScale()

                    if RefreshProfilePos then RefreshProfilePos() end
                end
            end)

            Library:Connect(UserInputService.InputChanged, function(Input)
                local IsMove = Input.UserInputType == Enum.UserInputType.MouseMovement
                local IsTouch = Input.UserInputType == Enum.UserInputType.Touch

                if (IsMove or IsTouch) and ScaleGrab then
                    ApplyScale(Input)
                end
            end)

            -- menu key (PC) / menu button (phone)
            MakeText({
                Parent = Body.Instance,
                Text = Floating and "Menu button" or "Menu toggle",
                TextSize = 14,
                Anchor = Vector2.new(0, 0.5),
                Pos = UDim2.fromOffset(2, CY + 10),
                Size = UDim2.fromOffset(110, 20),
                Color = "DimText",
                Z = 45
            })

            local KeyIcon = MakeImage({
                Parent = Body.Instance,
                Icon = "command",
                Anchor = Vector2.new(1, 0.5),
                Pos = UDim2.fromOffset(CW - 2, CY + 10),
                Size = UDim2.fromOffset(16, 16),
                Color = "DimText",
                Z = 45
            })

            local KeyIconHit = MakeButton({
                Parent = Body.Instance,
                Anchor = Vector2.new(1, 0.5),
                Pos = UDim2.fromOffset(CW + 4, CY + 10),
                Size = UDim2.fromOffset(26, 26),
                Z = 48
            })

            CY += 34

            KeyIconHit:OnHover(function()
                KeyIcon:Tween({ ImageColor3 = Library.Theme.Text })
            end, function()
                KeyIcon:Tween({ ImageColor3 = Library.Theme.DimText })
            end)

            local KeyPanelW = 170

            local KeyPanel = MakeFrame({
                Parent = Library.UnusedHolder.Instance,
                Size = UDim2.fromOffset(KeyPanelW, 72),
                Color = "Section",
                Round = 8,
                Z = 46
            })

            KeyPanel.Instance.Visible = false

            MakeText({
                Parent = KeyPanel.Instance,
                Text = Floating and "Menu button" or "Menu keybind",
                TextSize = 12,
                Pos = UDim2.fromOffset(11, 8),
                Size = UDim2.fromOffset(KeyPanelW - 22, 14),
                Color = "DimText",
                Truncate = true,
                Z = 47
            })

            local KeyBox = MakeFrame({
                Parent = KeyPanel.Instance,
                Pos = UDim2.fromOffset(9, 32),
                Size = UDim2.fromOffset(KeyPanelW - 18, 30),
                Color = "Light",
                Round = 5,
                Clip = true,
                Z = 47
            })

            KeyText = MakeText({
                Parent = KeyBox.Instance,
                Text = Floating and "Reset position" or KeyName(Library.MenuKeybind),
                TextSize = 13,
                Size = UDim2.new(1, 0, 1, 0),
                Color = "Text",
                Align = Enum.TextXAlignment.Center,
                Truncate = true,
                Z = 48
            })

            local KeyBoxHit = MakeButton({
                Parent = KeyBox.Instance,
                Z = 49
            })

            local KeyState = {
                IsOpen = false,
                Debounce = false,
                Picking = false,
                Host = Profile
            }

            -- the keybind box opens on the LEFT of the icon: the icon sits at the right edge of the profile window
            local function RetreatRight(Current)
                return UDim2.fromOffset(Current.X.Offset + 8, Current.Y.Offset)
            end

            local function KeyPlace(Off)
                local Anchor = KeyIcon.Instance
                local PScale = Library:GetScreenScale()
                local PX = Anchor.AbsolutePosition.X / PScale - KeyPanelW - 10 + (Off or 0)
                local PY = (Anchor.AbsolutePosition.Y + GuiInset) / PScale - 4

                return UDim2.fromOffset(PX, PY)
            end

            AttachPopup({
                Popup = KeyState,
                Frame = KeyPanel,
                Level = 60,
                GetAnchor = function()
                    return KeyIconHit.Instance
                end,
                Place = KeyPlace,
                From = 6,
                To = -2,
                Retreat = RetreatRight
            })

            KeyIconHit:Connect("MouseButton1Down", function()
                KeyState:SetOpen(not KeyState.IsOpen)
            end)

            KeyBoxHit:Connect("MouseButton1Click", function()
                if Floating then
                    Library:ResetMobileLayout()
                    KeyText.Instance.Text = "Done!"

                    task.delay(1, function()
                        if KeyText.Instance.Parent then
                            KeyText.Instance.Text = "Reset position"
                        end
                    end)

                    return
                end

                if KeyState.Picking then return end

                KeyState.Picking = true
                Library.Binding = true
                KeyText.Instance.Text = ". . ."

                task.wait()

                local Connection

                Connection = UserInputService.InputBegan:Connect(function(Input)
                    if Input.UserInputType ~= Enum.UserInputType.Keyboard then return end

                    Connection:Disconnect()

                    if Input.KeyCode ~= Enum.KeyCode.Escape then
                        Library.MenuKeybind = Input.KeyCode
                    end

                    KeyText.Instance.Text = KeyName(Library.MenuKeybind)
                    KeyState.Picking = false

                    task.defer(function()
                        Library.Binding = false
                    end)
                end)
            end)

            MakeText({
                Parent = Body.Instance,
                Text = "Reduce animations",
                TextSize = 14,
                Anchor = Vector2.new(0, 0.5),
                Pos = UDim2.fromOffset(2, CY + 10),
                Size = UDim2.fromOffset(150, 20),
                Color = "DimText",
                Z = 45
            })

            local Switch = MakeFrame({
                Parent = Body.Instance,
                Anchor = Vector2.new(1, 0.5),
                Pos = UDim2.fromOffset(CW - 2, CY + 10),
                Size = UDim2.fromOffset(34, 18),
                Color = "Light",
                Round = 9,
                Z = 45
            })

            local SwitchKnob = MakeFrame({
                Parent = Switch.Instance,
                Anchor = Vector2.new(0, 0.5),
                Pos = UDim2.new(0, 3, 0.5, 0),
                Size = UDim2.fromOffset(12, 12),
                Raw = Color3.fromRGB(235, 235, 235),
                Round = 6,
                Z = 46
            })

            local SwitchHit = MakeButton({
                Parent = Switch.Instance,
                Z = 47
            })

            local function PaintSwitch(Instant)
                local On = Library.ReduceMotion
                local Info = TweenInfo.new(Instant and 0 or 0.15, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)

                Switch:ChangeItemTheme({ BackgroundColor3 = On and "Accent" or "Light" })
                Library:Tween({ Position = UDim2.new(0, On and 19 or 3, 0.5, 0) }, Info, SwitchKnob.Instance)
                Library:Tween({ BackgroundColor3 = On and Library.Theme.Accent or Library.Theme.Light }, Info, Switch.Instance)
            end

            PaintSwitch(true)

            SwitchHit:Connect("MouseButton1Down", function()
                Library:SetReduceMotion(not Library.ReduceMotion)
                PaintSwitch()
            end)

            table.insert(Library.ResetHooks, function()
                PaintSwitch(true)
            end)

            CY += 34

            Action("Reset settings", function()
                Library:Dialog({
                    Title = "Reset settings?",
                    Content = "Every option, the theme, the UI scale, the menu key and the window position go back to their defaults. Saved configs are not touched.",
                    Icon = "triangle-alert",
                    ConfirmText = "Reset",
                    Danger = true,
                    OnConfirm = function()
                        Library:ResetSettings()
                    end
                })
            end)

            Action("Unload", function()
                Library:Dialog({
                    Title = "Unload Codexa?",
                    Content = Library.AutoSaveEnabled
                        and "The menu closes and everything it switched on is turned off. Your settings are saved and come back next time."
                        or "The menu closes and everything it switched on is turned off.",
                    Icon = "triangle-alert",
                    ConfirmText = "Unload",
                    Danger = true,
                    OnConfirm = function()
                        Window:SetOpen(false)

                        task.delay(Library.Animation.Time + 0.12, function()
                            Library:Unload()
                        end)
                    end
                })
            end)

            CardEnd()

            Scroll.CanvasSize = UDim2.fromOffset(0, CY + 8)

            -- open / close: only the main window slides aside (the pill below it stays where it is) and the profile window
            -- slides out next to it. The resize grip belongs to the main window, so it travels with it. -----------------

            local function Layout()
                local CScale = Library:GetScreenScale()
                local Vp = workspace.CurrentCamera.ViewportSize
                local Safe = Library:GetSafeInsets()
                local ScreenW = (Vp.X - Safe.Left - Safe.Right) / CScale
                local Total = W + ProfGap + ProfW

                return Total <= ScreenW + 0.5, ScreenW, Safe.Left / CScale, Total
            end

            -- how far the main window has to move left so both windows are centred on the pill and stay on the screen
            -- (nil: the screen is too narrow for two windows side by side)
            local function SideShift()
                local Fits, ScreenW, Left = Layout()

                if not Fits then return nil end

                local RootX = Items.Root.Instance.Position.X.Offset
                local Pair = ProfGap + ProfW
                local Lo = Pair - (Left + ScreenW - RootX - W)
                local Hi = RootX - Left

                return math.max(math.min(math.max(Pair / 2, Lo), Hi), 0)
            end

            local function MoveMain(Shift, Info)
                Info = Info or TweenInfo.new(0)

                Library:Tween({ Position = UDim2.fromOffset(MainX - Shift, 0) }, Info, Items.Main.Instance)

                if Items.GripArc then
                    Library:Tween({ Position = UDim2.fromOffset(W - 12 - Shift, H - 12) }, Info, Items.GripArc.Instance)
                end

                if Items.Grip then
                    Library:Tween({ Position = UDim2.fromOffset(W - 40 - Shift, H - 40) }, Info, Items.Grip.Instance)
                end
            end

            function Profile:SetOpen(Bool, Force)
                if Profile.Debounce and not Force then return end
                if Profile.IsOpen == Bool then return end

                Profile.IsOpen = Bool
                Profile.Debounce = true

                if Bool then
                    Library:CloseAllPopups()
                    LoadCharacter()

                    local Shift = SideShift()

                    Profile.Overlay = Shift == nil
                    ShiftApplied = Shift or 0

                    Viewport.Instance.ImageTransparency = 1

                    if Shift then
                        ProfileWin.Instance.Position = UDim2.fromOffset(W - 24, 0)

                        MoveMain(Shift, GetSlide())
                        Library:Tween({ Position = UDim2.fromOffset(W + ProfGap - Shift, 0) }, GetSlide(), ProfileWin.Instance)
                    else
                        ProfileWin.Instance.Position = UDim2.fromOffset(W + 6, 0)

                        Library:Tween({ Position = UDim2.fromOffset(W - ProfW - 10, 0) }, GetSlide(), ProfileWin.Instance)
                    end

                    ProfileWin.Instance.Visible = true

                    Library:Tween({ ImageTransparency = 0 }, TweenInfo.new(0.5), Viewport.Instance)

                    ProfileWin:FadeDescendants(true, function()
                        Profile.Debounce = false
                    end)
                else
                    if not Profile.Overlay then
                        ShiftApplied = 0

                        MoveMain(0, GetSlide())
                        Library:Tween({ Position = UDim2.fromOffset(W - 24, 0) }, GetSlide(), ProfileWin.Instance)
                    else
                        Library:Tween({ Position = UDim2.fromOffset(W + 6, 0) }, GetSlide(), ProfileWin.Instance)
                    end

                    Library:Tween({ ImageTransparency = 1 }, TweenInfo.new(0.25), Viewport.Instance)

                    ProfileWin:FadeDescendants(false, function()
                        Profile.Debounce = false

                        if Profile.IsOpen then return end

                        ProfileWin.Instance.Visible = false
                        ClearModel()
                    end)
                end
            end

            -- the scale changed while the profile window is open: make sure both windows still fit
            RefreshProfilePos = function()
                if not Profile.IsOpen then return end

                local Shift = SideShift()

                if Shift then
                    Profile.Overlay = false
                    ShiftApplied = Shift

                    MoveMain(Shift)
                    ProfileWin.Instance.Position = UDim2.fromOffset(W + ProfGap - Shift, 0)
                else
                    Profile.Overlay = true
                    ShiftApplied = 0

                    MoveMain(0)
                    ProfileWin.Instance.Position = UDim2.fromOffset(W - ProfW - 10, 0)
                end
            end
        end

        Window.Profile = Profile

        Items.ProfileHit:Connect("MouseButton1Down", function()
            Profile:SetOpen(not Profile.IsOpen)
        end)

        -- resize grip: drag the curved arc at the bottom-right corner of the window
        Items.GripArc = MakeFrame({
            Parent = Items.Root.Instance,
            Pos = UDim2.fromOffset(W - 12, H - 12),
            Size = UDim2.fromOffset(1, 1),
            Z = 30
        })

        for Step = 0, 8 do
            local A1 = math.rad(8 + Step * 8.2)
            local A2 = math.rad(8 + Step * 8.2 + 9)
            local X1, Y1 = math.cos(A1) * 24, math.sin(A1) * 24
            local X2, Y2 = math.cos(A2) * 24, math.sin(A2) * 24
            local Seg = MakeFrame({
                Parent = Items.GripArc.Instance,
                Anchor = Vector2.new(0.5, 0.5),
                Pos = UDim2.fromOffset((X1 + X2) / 2, (Y1 + Y2) / 2),
                Size = UDim2.fromOffset(math.sqrt((X2 - X1) ^ 2 + (Y2 - Y1) ^ 2) + 1, 3),
                Color = "DimText",
                Round = 2,
                Z = 31
            })
            Seg.Instance.Rotation = math.deg(math.atan2(Y2 - Y1, X2 - X1))
        end

        Items.Grip = MakeButton({
            Parent = Items.Root.Instance,
            Pos = UDim2.fromOffset(W - 40, H - 40),
            Size = UDim2.fromOffset(56, 56),
            Z = 32
        })

        local Resizing = false
        local RStart, RUser, RScale, RTopLeft

        local function SyncScaleSlider()
            ScalePercent = math.clamp(Library:Round(Library.UserScale * 100, 5), 50, 150)

            local Normal = (ScalePercent - 50) / 100

            ScaleValue.Instance.Text = tostring(ScalePercent) .. "%"
            ScaleFill.Instance.Size = UDim2.new(Normal, 0, 1, 0)
            ScaleKnob.Instance.Position = UDim2.new(Normal, 0, 0.5, 0)
        end

        SyncScaleSlider()

        table.insert(Library.ResetHooks, function()
            SyncScaleSlider()
            KeyText.Instance.Text = Floating and "Reset position" or KeyName(Library.MenuKeybind)
        end)

        Library:Connect(Items.Grip.Instance.InputBegan, function(Input)
            local IsClick = Input.UserInputType == Enum.UserInputType.MouseButton1
            local IsTouch = Input.UserInputType == Enum.UserInputType.Touch

            if not IsClick and not IsTouch then return end

            if Profile.IsOpen then Profile:SetOpen(false) end
            Library:CloseAllPopups()

            Resizing = true
            RStart = Vector2.new(Input.Position.X, Input.Position.Y)
            RUser = Library.UserScale
            RScale = Library:GetScreenScale()

            local P = Items.Root.Instance.Position
            RTopLeft = Vector2.new(P.X.Offset, P.Y.Offset) * RScale
        end)

        Library:Connect(UserInputService.InputChanged, function(Input)
            if not Resizing then return end

            local IsMove = Input.UserInputType == Enum.UserInputType.MouseMovement
            local IsTouch = Input.UserInputType == Enum.UserInputType.Touch

            if not IsMove and not IsTouch then return end

            local Delta = Vector2.new(Input.Position.X, Input.Position.Y) - RStart
            local Change = (Delta.X * W + Delta.Y * H) / (W * W + H * H)

            Library.UserScale = math.clamp(RUser * (RScale + Change) / RScale, 0.5, 1.5)
            UpdateScale(true)

            local NewScale = Library:GetScreenScale()

            Items.Root.Instance.Position = UDim2.fromOffset(
                RTopLeft.X / NewScale,
                RTopLeft.Y / NewScale
            )
        end)

        Library:Connect(UserInputService.InputEnded, function(Input)
            local IsClick = Input.UserInputType == Enum.UserInputType.MouseButton1
            local IsTouch = Input.UserInputType == Enum.UserInputType.Touch

            if (IsClick or IsTouch) and Resizing then
                Resizing = false
                SyncScaleSlider()
            end
        end)

        Items.Content = MakeFrame({
            Parent = Items.Main.Instance,
            Pos = UDim2.fromOffset(15, 65),
            Size = UDim2.fromOffset(W - 30, H - 80),
            Clip = true,
            Z = 2
        })

        Window.Items = Items

        Items.Root:MakeDraggable(Items.Main.Instance)
        Items.Root:MakeDraggable(Items.Rail.Instance)

        Window.RailRow = Library:Create("ScrollingFrame", {
            Parent = Items.Rail.Instance,
            Name = "\0",
            BackgroundTransparency = 1,
            ScrollBarThickness = 0,
            ScrollBarImageColor3 = Library.Theme.Accent,
            ScrollingDirection = Enum.ScrollingDirection.X,
            ScrollingEnabled = false,
            Selectable = false,
            Active = true,
            AutomaticCanvasSize = Enum.AutomaticSize.X,
            CanvasSize = UDim2.fromOffset(0, 0),
            Size = UDim2.new(1, 0, 1, 0),
            ZIndex = 21,
            BorderSizePixel = 0
        }):AddToTheme({ ScrollBarImageColor3 = "Accent" }).Instance

        local RailList = Library:Create("UIListLayout", {
            Parent = Window.RailRow,
            FillDirection = Enum.FillDirection.Horizontal,
            HorizontalAlignment = Enum.HorizontalAlignment.Left,
            VerticalAlignment = Enum.VerticalAlignment.Center,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 6)
        })

        Window.RailLayout = RailList.Instance

        Library:Create("UIPadding", {
            Parent = Window.RailRow,
            PaddingLeft = UDim.new(0, 8),
            PaddingRight = UDim.new(0, 8)
        })

        Items.Root:MakeDraggable(Window.RailRow)

        Library:Connect(Window.RailLayout:GetPropertyChangedSignal("AbsoluteContentSize"), function()
            Window:LayoutRail(true)
        end)

        table.insert(Library.Windows, Window)

        function Window:Center()
            if Window.BodyHidden then return end

            local CScale = Library:GetScreenScale()
            local Vp = workspace.CurrentCamera.ViewportSize
            local Safe = Library:GetSafeInsets()

            Items.Root.Instance.Position = UDim2.fromOffset(
                (Vp.X + Safe.Left - Safe.Right) / (2 * CScale) - RootW / 2,
                (Vp.Y + Safe.Top - Safe.Bottom) / (2 * CScale) - RootH / 2
            )
        end

        if IsMobile then
            Window:Center()
        end

        -- the position the window had when the script was last unloaded (phones keep the window centered).
        -- Stored as a share of the free screen space, so it still fits another screen size.
        if not IsMobile and type(Library.AutoWindowPos) == "table" then
            local Saved = Library.AutoWindowPos[tostring(#Library.Windows)]

            if type(Saved) == "table" and tonumber(Saved.x) and tonumber(Saved.y) then
                local CScale = Library:GetScreenScale()
                local Vp = workspace.CurrentCamera.ViewportSize
                local FreeX = math.max(Vp.X / CScale - RootW, 0)
                local FreeY = math.max(Vp.Y / CScale - RootH, 0)

                Items.Root.Instance.Position = UDim2.fromOffset(
                    math.clamp(tonumber(Saved.x), 0, 1) * FreeX,
                    math.clamp(tonumber(Saved.y), 0, 1) * FreeY
                )
            end
        end

        local function SetNow(Object, Properties)
            for Property, Value in Properties do
                Object[Property] = Value
            end

            Library:Tween(Properties, TweenInfo.new(0), Object)
        end

        function Window:LayoutRail(Instant)
            if not Window.RailLayout then return end

            local ContentScale = Library:GetScreenScale()
            local Content = Window.RailLayout.AbsoluteContentSize.X / ContentScale + 16

            if Content <= 16 then return end

            local Overflow = Content > MaxRailW
            local Target = math.max(math.min(Content, MaxRailW), RailMinW)
            local NewX = RailCenterX - math.floor(Target / 2)

            local Info = Instant and TweenInfo.new(0)
            or TweenInfo.new(0.24, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)

            Window.RailTargetX = NewX
            Window.RailTargetW = Target

            if Window.BodyHidden then
                local OldW = Items.Root.Instance.Size.X.Offset
                local Shift = (OldW - Target) / 2
                local RootPos = Items.Root.Instance.Position
                local MainPos = Items.Main.Instance.Position

                SetNow(Items.Root.Instance, {
                    Position = UDim2.fromOffset(RootPos.X.Offset + Shift, RootPos.Y.Offset),
                    Size = UDim2.fromOffset(Target, RailH)
                })

                Items.Main.Instance.Position = UDim2.fromOffset(MainPos.X.Offset - Shift, MainPos.Y.Offset)

                Library:Tween({
                    Position = UDim2.fromOffset(0, 0),
                    Size = UDim2.fromOffset(Target, RailH)
                }, Info, Items.Rail.Instance)
            else
                Library:Tween({
                    Position = UDim2.fromOffset(NewX, RailY),
                    Size = UDim2.fromOffset(Target, RailH)
                }, Info, Items.Rail.Instance)
            end

            Window.RailRow.ScrollingEnabled = Overflow
            Window.RailRow.ScrollBarThickness = Overflow and 3 or 0
        end

        function Window:FitSubBar(Instant)
            local Tab = Window.Current
            if not Tab or not Tab.SubLayout then return end
            if #Tab.Subs == 0 then return end

            local ContentScale = Library:GetScreenScale()
            local Content = Tab.SubLayout.AbsoluteContentSize.X / ContentScale + 16

            if Content <= 16 then return end

            local Overflow = Content > MaxSubW
            local Target = math.min(Content, MaxSubW)

            local Info = Instant and TweenInfo.new(0)
            or TweenInfo.new(0.24, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)

            Library:Tween({
                Size = UDim2.fromOffset(Target, SubH)
            }, Info, Items.SubBar.Instance)

            local Row = Tab.Items.SubRow.Instance
            Row.ScrollingEnabled = Overflow
            Row.ScrollBarThickness = Overflow and 3 or 0
        end

        function Window:LayoutSubBar(Instant)
            Window:FitSubBar(Instant)
        end

        -- while the window body is hidden the root shrinks to just the pill, so the pill can be
        -- dragged anywhere (and clamped to the screen) on its own
        function Window:Dock(Hidden)
            local Pos = Items.Root.Instance.Position
            local RailW = Window.RailTargetW or RailMinW

            if Hidden then
                -- root shrinks to the pill; Main is shifted back so the (fading) window stays where it was
                local OffX = RailCenterX - math.floor(RailW / 2)

                SetNow(Items.Root.Instance, {
                    Position = UDim2.fromOffset(Pos.X.Offset + OffX, Pos.Y.Offset + RailY),
                    Size = UDim2.fromOffset(RailW, RailH)
                })

                Items.Main.Instance.Position = UDim2.fromOffset(-OffX, -RailY)

                SetNow(Items.Rail.Instance, {
                    Position = UDim2.fromOffset(0, 0),
                    Size = UDim2.fromOffset(RailW, RailH)
                })
            else
                -- the pill keeps its place on screen: it is always centred in the full root
                local DockW = Items.Root.Instance.Size.X.Offset

                SetNow(Items.Root.Instance, {
                    Position = UDim2.fromOffset(Pos.X.Offset + DockW / 2 - RailCenterX, Pos.Y.Offset - RailY),
                    Size = UDim2.fromOffset(RootW, RootH)
                })

                Items.Main.Instance.Position = UDim2.fromOffset(MainX, 0)

                Window:LayoutRail(true)
            end
        end

        -- only the current sub-tab's page may sit in the content area. Anything still fading out is
        -- finished instantly, so a window-wide fade-in can never revive an old page on top of the new one
        function Window:SettleInactive()
            local Unused = Library.UnusedHolder.Instance

            for _, Tab in Window.Tabs do
                for _, Sub in Tab.Subs do
                    local Shown = Window.Current == Tab and Tab.Current == Sub

                    if not Shown and Sub.HideNow
                    and (Sub.Active or Sub.Items.Page.Instance.Parent ~= Unused) then
                        Sub:HideNow()
                    end
                end
            end
        end

        function Window:SetPill(Bool)
            Window.PillHidden = not Bool

            Library:CloseAllPopups()
            Items.Rail:FadeDescendants(Bool)
        end

        function Window:SetBody(Bool)
            if Window.BodyHidden == (not Bool) then return end

            Window.BodyHidden = not Bool

            -- window hidden: every tab collapses to its icon, window shown: active tab shows its label again
            if Window.Current then
                Window.Current:SetVisual(Bool)
            end

            if Profile.IsOpen then Profile:SetOpen(false, true) end
            if Window.Palette and Window.Palette.IsOpen then Window.Palette:Close(true) end
            if Window.ClearNotices then Window:ClearNotices() end
            Library:CloseAllPopups()

            local Sub = Window.Current and Window.Current.Current
            if Sub and Sub.SnapVisible then
                Sub:SnapVisible()
            end

            Items.GripArc.Instance.Visible = Bool
            Items.Grip.Instance.Visible = Bool

            if Bool then
                Window:SettleInactive()
                Window:Dock(false)
                Items.Main:FadeDescendants(true)
            else
                Items.Main:FadeDescendants(false)
                Window:Dock(true)
            end
        end

        function Window:SetOpen(Bool)
            Window.IsOpen = Bool

            if Bool then
                Window:SettleInactive()
            end

            if Bool and Window.BodyHidden then
                Window.BodyHidden = false
                Window:Dock(false)
                Items.Main.Instance.Visible = true
                Items.GripArc.Instance.Visible = true
                Items.Grip.Instance.Visible = true

                if Window.Current then
                    Window.Current:SetVisual(true)
                end
            end

            if Window.MobileToggle then
                Window.MobileToggle:SetActive(Bool)
            end

            if not Bool then
                if Profile.IsOpen then Profile:SetOpen(false, true) end
                Library:CloseAllPopups()
            end

            local Sub = Window.Current and Window.Current.Current
            if Sub and Sub.SnapVisible then
                Sub:SnapVisible()
            end

            if Bool and Window.PlayIntro then
                Window:PlayIntro()
            else
                Items.Root:FadeDescendants(Bool)
            end
        end

        if Floating then
            Window.MobileToggle = Library:MakeMobileToggle(Window)
        end

        Library:Connect(UserInputService.InputBegan, function(Input, Processed)
            if Processed or Library.Binding then return end

            if Input.KeyCode == Library.MenuKeybind then
                Window:SetOpen(not Window.IsOpen)
            end
        end)

        -- In-window notices ---------------------------------------------------------------------------------------------
        -- Window:Notice({ Level = "info" | "success" | "warning" | "danger", Title = "...", Text = "...", Duration = 6, Key = "x" })
        -- A small banner in the bottom right corner of the window (not a screen notification). The same Key refreshes the banner
        -- that is already there instead of stacking a second one; at most three banners are visible at once.
        do
            local NoticeW = math.min(W - 36, 300)
            local BodyW = NoticeW - 38 - 30
            local Margin = 18
            local Gap = 6
            local Active = { }

            local function Quick(Seconds)
                return TweenInfo.new(Library.ReduceMotion and 0.01 or Seconds, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
            end

            -- newest at the bottom, older ones are pushed up
            local function Relayout()
                local Y = H - Margin

                for Index = #Active, 1, -1 do
                    local Notice = Active[Index]

                    Library:Tween({ Position = UDim2.fromOffset(W - Margin, Y) }, Quick(0.25), Notice.Gui.Instance)

                    Y -= Notice.Height + Gap
                end
            end

            function Window:Notice(Params)
                if Library.Silent then return end

                Params = Params or { }

                local LevelName = Library.NoticeLevels[Params.Level or "warning"] and (Params.Level or "warning") or "warning"
                local Style = Library.NoticeLevels[LevelName]
                local Title = Params.Title or Params.Name or Style.Title
                local Text = Params.Text or Params.Description or Params.Content or ""
                local Duration = Params.Duration or (LevelName == "danger" and 8 or 6)
                local Key = Params.Key

                if Key then
                    for _, Existing in Active do
                        if Existing.Key == Key then
                            Existing.Restart(Duration)
                            return Existing
                        end
                    end
                end

                while #Active >= 3 do
                    Active[1].Close(true)
                end

                -- first guess of the text height; the real one is read from TextBounds below
                local Bounds = Text ~= "" and MeasureText(Text, 13, BodyW - 8, UiFont) or Vector2.zero
                local Height = 29 + (Text ~= "" and math.ceil(Bounds.Y) or 0) + 12

                local Notice = {
                    Key = Key,
                    Height = Height,
                    Token = 0,
                    Closed = false
                }

                local Gui = Library:Create("CanvasGroup", {
                    Parent = Items.Main.Instance,
                    Name = "\0",
                    AnchorPoint = Vector2.new(1, 1),
                    Position = UDim2.fromOffset(W - Margin, H - Margin + 12),
                    Size = UDim2.fromOffset(NoticeW, Height),
                    BackgroundColor3 = Library.Theme.Element,
                    BorderSizePixel = 0,
                    GroupTransparency = 1,
                    Active = true,
                    ZIndex = 50
                }):AddToTheme({ BackgroundColor3 = "Element" })

                Notice.Gui = Gui

                Corner(Gui.Instance, 9)

                Library:Create("UIStroke", {
                    Parent = Gui.Instance,
                    Color = Style.Color,
                    Thickness = 1,
                    Transparency = 0.6
                })

                local SideBar = MakeFrame({
                    Parent = Gui.Instance,
                    Size = UDim2.fromOffset(3, Height),
                    Raw = Style.Color,
                    Z = 51
                })

                MakeImage({
                    Parent = Gui.Instance,
                    Icon = Params.Icon or Style.Icon,
                    Pos = UDim2.fromOffset(14, 10),
                    Size = UDim2.fromOffset(17, 17),
                    Raw = Style.Color,
                    Z = 52
                })

                MakeText({
                    Parent = Gui.Instance,
                    Text = Title,
                    TextSize = 14,
                    Bold = true,
                    Pos = UDim2.fromOffset(38, 9),
                    Size = UDim2.fromOffset(NoticeW - 38 - 30, 19),
                    Color = "Text",
                    Truncate = true,
                    Z = 52
                })

                if Text ~= "" then
                    local Body = MakeText({
                        Parent = Gui.Instance,
                        Text = Text,
                        TextSize = 13,
                        Pos = UDim2.fromOffset(38, 29),
                        Size = UDim2.fromOffset(BodyW, math.ceil(Bounds.Y)),
                        Color = "DimText",
                        Wrap = true,
                        Z = 52
                    })

                    Body.Instance.TextYAlignment = Enum.TextYAlignment.Top

                    -- the measured height can be a line short (the text got cut off): follow what the label really needs
                    local function Fit()
                        local Real = math.ceil(Body.Instance.TextBounds.Y)

                        if Real <= 0 or Notice.Closed then return end

                        local NewHeight = 29 + Real + 12

                        if NewHeight == Notice.Height then return end

                        Notice.Height = NewHeight
                        Body.Instance.Size = UDim2.fromOffset(BodyW, Real)
                        Gui.Instance.Size = UDim2.fromOffset(NoticeW, NewHeight)
                        SideBar.Instance.Size = UDim2.fromOffset(3, NewHeight)

                        Relayout()
                    end

                    Library:Connect(Body.Instance:GetPropertyChangedSignal("TextBounds"), Fit)
                    task.defer(Fit)
                end

                local CloseIcon = MakeImage({
                    Parent = Gui.Instance,
                    Icon = "x",
                    Anchor = Vector2.new(1, 0),
                    Pos = UDim2.new(1, -10, 0, 12),
                    Size = UDim2.fromOffset(12, 12),
                    Color = "DimText",
                    Z = 53
                })

                local CloseHit = MakeButton({
                    Parent = Gui.Instance,
                    Anchor = Vector2.new(1, 0),
                    Pos = UDim2.new(1, -4, 0, 6),
                    Size = UDim2.fromOffset(24, 24),
                    Z = 54
                })

                CloseHit:OnHover(function()
                    CloseIcon:Tween({ ImageColor3 = Library.Theme.Text })
                end, function()
                    CloseIcon:Tween({ ImageColor3 = Library.Theme.DimText })
                end)

                local Bar = MakeFrame({
                    Parent = Gui.Instance,
                    Anchor = Vector2.new(0, 1),
                    Pos = UDim2.new(0, 3, 1, 0),
                    Size = UDim2.new(1, -3, 0, 2),
                    Raw = Style.Color,
                    Alpha = 0.35,
                    Z = 52
                })

                function Notice.Restart(Seconds)
                    Notice.Token += 1

                    local Token = Notice.Token

                    Bar.Instance.Size = UDim2.new(1, -3, 0, 2)
                    Library:Tween({ Size = UDim2.new(0, 0, 0, 2) }, TweenInfo.new(Seconds, Enum.EasingStyle.Linear), Bar.Instance)

                    task.delay(Seconds, function()
                        if Notice.Token == Token then
                            Notice.Close()
                        end
                    end)
                end

                function Notice.Close(Instant)
                    if Notice.Closed then return end
                    Notice.Closed = true
                    Notice.Token += 1

                    local Index = table.find(Active, Notice)
                    if Index then table.remove(Active, Index) end

                    local Pos = Gui.Instance.Position

                    Library:Tween(
                        { GroupTransparency = 1, Position = UDim2.fromOffset(Pos.X.Offset + 10, Pos.Y.Offset) },
                        Quick(Instant and 0.01 or 0.18),
                        Gui.Instance
                    )

                    task.delay(Instant and 0.05 or 0.22, function()
                        Gui.Instance:Destroy()
                    end)

                    Relayout()
                end

                CloseHit:Connect("MouseButton1Down", function()
                    Notice.Close()
                end)

                table.insert(Active, Notice)

                Relayout()

                Library:Tween({ GroupTransparency = 0 }, Quick(0.25), Gui.Instance)

                Notice.Restart(Duration)

                return Notice
            end

            function Window:ClearNotices()
                while #Active > 0 do
                    Active[1].Close(true)
                end
            end
        end

        -- Command palette (Ctrl+K, or the small command icon in the search box) --------------------------------------------
        -- A search box that jumps to any tab, sub tab or control of this window. Up / Down move, Enter opens, Esc closes.
        do
            local PalW = 420
            local RowH = 38
            local MaxRows = 6
            local HeadH = 56
            local ArrowKeys = { }

            local Palette = {
                IsOpen = false,
                Results = { },
                Index = 1
            }

            local Panel = Library:Create("CanvasGroup", {
                Parent = Items.Root.Instance,
                Name = "\0",
                AnchorPoint = Vector2.new(0.5, 0),
                Position = UDim2.fromOffset(W / 2, 70),
                Size = UDim2.fromOffset(PalW, HeadH),
                BackgroundColor3 = Library.Theme.Section,
                BorderSizePixel = 0,
                GroupTransparency = 1,
                Visible = false,
                Active = true,
                ZIndex = 60
            }):AddToTheme({ BackgroundColor3 = "Section" })

            Corner(Panel.Instance, 12)

            Library:Create("UIStroke", {
                Parent = Panel.Instance,
                Color = Library.Theme.Element,
                Thickness = 1
            }):AddToTheme({ Color = "Element" })

            MakeImage({
                Parent = Panel.Instance,
                Icon = "search",
                Pos = UDim2.fromOffset(16, 19),
                Size = UDim2.fromOffset(18, 18),
                Color = "DimText",
                Z = 62
            })

            local Input = MakeInput({
                Parent = Panel.Instance,
                Placeholder = "Jump to a tab or feature...",
                Pos = UDim2.fromOffset(44, 0),
                Size = UDim2.new(1, -60, 0, HeadH - 2),
                TextSize = 16,
                Z = 62
            })

            MakeFrame({
                Parent = Panel.Instance,
                Pos = UDim2.fromOffset(0, HeadH - 1),
                Size = UDim2.fromOffset(PalW, 1),
                Color = "Element",
                Z = 62
            })

            local EmptyText = MakeText({
                Parent = Panel.Instance,
                Text = "No results",
                TextSize = 14,
                Pos = UDim2.fromOffset(18, HeadH + 12),
                Size = UDim2.fromOffset(PalW - 36, 18),
                Color = "DimText",
                Z = 62
            })

            EmptyText.Instance.Visible = false

            local Rows = { }

            local function GoTo(Entry)
                if not Entry then return end

                Palette:Close()

                local Sub = Entry.SubTab

                if Sub and Sub.Tab then
                    Sub.Tab:Select()
                    Sub:Select()
                end
            end

            local function Paint()
                for Index, Row in Rows do
                    local Selected = Index == Palette.Index

                    Row.Frame.Instance.BackgroundTransparency = Selected and 0 or 1
                    Row.Name.Instance.TextColor3 = Selected and Library.Theme.Text or Library.Theme.Text
                    Row.Path.Instance.TextColor3 = Library.Theme.DimText
                end
            end

            for Index = 1, MaxRows do
                local Row = { }

                Row.Frame = MakeFrame({
                    Parent = Panel.Instance,
                    Pos = UDim2.fromOffset(6, HeadH + 4 + (Index - 1) * RowH),
                    Size = UDim2.fromOffset(PalW - 12, RowH - 2),
                    Color = "Element",
                    Round = 8,
                    Z = 62
                })

                Row.Frame.Instance.Visible = false

                Row.Name = MakeText({
                    Parent = Row.Frame.Instance,
                    Text = "",
                    TextSize = 15,
                    Pos = UDim2.fromOffset(12, 3),
                    Size = UDim2.new(1, -24, 0, 18),
                    Color = "Text",
                    Truncate = true,
                    Z = 63
                })

                Row.Path = MakeText({
                    Parent = Row.Frame.Instance,
                    Text = "",
                    TextSize = 12,
                    Pos = UDim2.fromOffset(12, 20),
                    Size = UDim2.new(1, -24, 0, 14),
                    Color = "DimText",
                    Truncate = true,
                    Z = 63
                })

                Row.Hit = MakeButton({
                    Parent = Row.Frame.Instance,
                    Z = 64
                })

                Row.Hit:OnHover(function()
                    if Palette.Index ~= Index then
                        Palette.Index = Index
                        Paint()
                    end
                end, function() end)

                Row.Hit:Connect("MouseButton1Down", function()
                    GoTo(Palette.Results[Index])
                end)

                Rows[Index] = Row
            end

            local function Collect(Query)
                Query = string.lower(Query)

                local Found = { }
                local Seen = { }

                local function Add(Name, Path, Sub, Score)
                    local Key = tostring(Sub) .. "|" .. Name

                    if Seen[Key] then return end
                    Seen[Key] = true

                    table.insert(Found, {
                        Name = Name,
                        Path = Path,
                        SubTab = Sub,
                        Score = Score,
                        Order = #Found
                    })
                end

                local function Score(Text, Base)
                    Text = string.lower(Text)

                    if Query == "" then return Base end
                    if Text == Query then return Base + 3 end
                    if string.sub(Text, 1, #Query) == Query then return Base + 2 end
                    if string.find(Text, Query, 1, true) then return Base + 1 end

                    return nil
                end

                -- pages first
                for _, Tab in Window.Tabs do
                    for _, Sub in Tab.Subs do
                        local Match = Score(Sub.Name, 20) or Score(Tab.Name, 10)

                        if Match then
                            Add(Sub.Name, "Page  ›  " .. Tab.Name, Sub, Match)
                        end
                    end
                end

                -- then every control that was created with a name
                if Query ~= "" then
                    for _, Data in Library.Searchables do
                        if Data.Window ~= Window or not Data.Section then continue end

                        local Sub = Data.Section.SubTab
                        if not Sub or not Sub.Tab then continue end

                        local Match = Score(Data.Name, 5) or Score(Data.Section.Name, 0)

                        if Match then
                            Add(
                                Data.Name,
                                Sub.Tab.Name .. "  ›  " .. Sub.Name .. "  ›  " .. Data.Section.Name,
                                Sub,
                                Match
                            )
                        end
                    end
                end

                table.sort(Found, function(A, B)
                    if A.Score ~= B.Score then return A.Score > B.Score end
                    return A.Order < B.Order
                end)

                local Out = { }

                for Index = 1, math.min(#Found, MaxRows) do
                    Out[Index] = Found[Index]
                end

                return Out
            end

            local function Refresh()
                Palette.Results = Collect(Input.Instance.Text)
                Palette.Index = math.clamp(Palette.Index, 1, math.max(#Palette.Results, 1))

                for Index, Row in Rows do
                    local Entry = Palette.Results[Index]

                    Row.Frame.Instance.Visible = Entry ~= nil

                    if Entry then
                        Row.Name.Instance.Text = Entry.Name
                        Row.Path.Instance.Text = Entry.Path
                    end
                end

                local Count = #Palette.Results

                EmptyText.Instance.Visible = Count == 0 and Input.Instance.Text ~= ""

                local Height = HeadH

                if Count > 0 then
                    Height += Count * RowH + 8
                elseif Input.Instance.Text ~= "" then
                    Height += 44
                end

                Library:Tween({ Size = UDim2.fromOffset(PalW, Height) }, TweenInfo.new(0.15, Enum.EasingStyle.Quart), Panel.Instance)
                Paint()
            end

            function Palette:Open()
                if Palette.IsOpen then return end
                if Window.BodyHidden or not Window.IsOpen then return end

                Library:CloseAllPopups()

                Palette.IsOpen = true
                Palette.Index = 1
                Input.Instance.Text = ""

                local CenterX = Items.Main.Instance.Position.X.Offset + W / 2

                Panel.Instance.Position = UDim2.fromOffset(CenterX, 58)
                Panel.Instance.Visible = true

                Refresh()

                local Info = TweenInfo.new(Library.ReduceMotion and 0.01 or 0.22, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)

                Library:Tween({ GroupTransparency = 0, Position = UDim2.fromOffset(CenterX, 70) }, Info, Panel.Instance)

                task.defer(function()
                    if Palette.IsOpen then Input.Instance:CaptureFocus() end
                end)
            end

            function Palette:Close(Instant)
                if not Palette.IsOpen then return end

                Palette.IsOpen = false

                pcall(function() Input.Instance:ReleaseFocus() end)

                local Info = TweenInfo.new(Instant and 0 or (Library.ReduceMotion and 0.01 or 0.16), Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
                local Pos = Panel.Instance.Position

                Library:Tween({ GroupTransparency = 1, Position = UDim2.fromOffset(Pos.X.Offset, 62) }, Info, Panel.Instance)

                task.delay(Instant and 0 or 0.2, function()
                    if not Palette.IsOpen then
                        Panel.Instance.Visible = false
                    end
                end)
            end

            function Palette:Toggle()
                if Palette.IsOpen then Palette:Close() else Palette:Open() end
            end

            Window.Palette = Palette

            Library:Connect(Input.Instance:GetPropertyChangedSignal("Text"), function()
                if not Palette.IsOpen then return end

                Palette.Index = 1
                Refresh()
            end)

            Library:Connect(Input.Instance.FocusLost, function(Enter)
                if Enter and Palette.IsOpen then
                    GoTo(Palette.Results[Palette.Index])
                end
            end)

            Library:Connect(UserInputService.InputBegan, function(Input_, Processed)
                if Library.Binding then return end

                local Key = Input_.KeyCode

                if Palette.IsOpen then
                    if Key == Enum.KeyCode.Escape then
                        Palette:Close()
                    elseif Key == Enum.KeyCode.Down then
                        Palette.Index = Palette.Index % math.max(#Palette.Results, 1) + 1
                        Paint()
                    elseif Key == Enum.KeyCode.Up then
                        Palette.Index = (Palette.Index - 2) % math.max(#Palette.Results, 1) + 1
                        Paint()
                    end
                end

                if Key == Enum.KeyCode.K then
                    local Ctrl = UserInputService:IsKeyDown(Enum.KeyCode.LeftControl)
                        or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)
                        or UserInputService:IsKeyDown(Enum.KeyCode.LeftMeta)
                        or UserInputService:IsKeyDown(Enum.KeyCode.RightMeta)

                    if Ctrl and (not Processed or Palette.IsOpen) then
                        Palette:Toggle()
                    end
                end

                -- a click outside the palette closes it
                local IsClick = Input_.UserInputType == Enum.UserInputType.MouseButton1
                local IsTouch = Input_.UserInputType == Enum.UserInputType.Touch

                if (IsClick or IsTouch) and Palette.IsOpen then
                    if not Panel:IsMouseOverFrame(Input_.Position)
                    and not (Items.PaletteHit and Items.PaletteHit:IsMouseOverFrame(Input_.Position)) then
                        Palette:Close()
                    end
                end
            end)

            if Items.PaletteHit then
                Items.PaletteHit:Connect("MouseButton1Down", function()
                    Palette:Toggle()
                end)
            end
        end

        local function RunSearch(Query)
            Query = string.lower(Query)

            for _, Data in Library.Searchables do
                if Data.Window ~= Window then continue end

                local Match = Query == ""
                or string.find(string.lower(Data.Name), Query, 1, true) ~= nil

                if not Match and Data.Section then
                    Match = string.find(string.lower(Data.Section.Name), Query, 1, true) ~= nil
                end

                Data.Visible = Match

                if Data.Section then
                    Data.Section.Dirty = true
                end
            end

            for _, Tab in Window.Tabs do
                for _, Sub in Tab.Subs do
                    for _, Section in Sub.Sections do
                        if Section.Dirty then
                            Section.Dirty = false
                            Section:Reflow()
                        end
                    end
                end
            end

            local Tab = Window.Current
            local Sub = Tab and Tab.Current

            if Sub and #Sub.Sections > 0 then
                local Sig = tostring(Sub)

                for _, Section in Sub.Sections do
                    for _, Data in Section.Rows do
                        Sig ..= Data.Visible ~= false and "1" or "0"
                    end
                end

                if Sig ~= Window.SearchSig then
                    Window.SearchSig = Sig
                    Sub:Show()
                end
            end
        end

        local SearchToken = 0

        Library:Connect(Items.SearchBox.Instance:GetPropertyChangedSignal("Text"), function()
            SearchToken += 1

            local Token = SearchToken

            task.delay(0.1, function()
                if Token ~= SearchToken then return end
                RunSearch(Items.SearchBox.Instance.Text)
            end)
        end)

        function Window:PlayIntro()
            -- the box slides up 24 px while it fades in; a save taken in that moment would store the wrong spot
            Window.IntroUntil = os.clock() + 0.6

            local Base = Items.Root.Instance.Position
            local Rise = TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

            Items.Root.Instance.Position = UDim2.fromOffset(
                Base.X.Offset,
                Base.Y.Offset + 24
            )

            Items.Root:FadeDescendants(true)
            Library:Tween({ Position = Base }, Rise, Items.Root.Instance)
        end

        task.defer(function()
            Window:PlayIntro()
        end)

        return setmetatable(Window, Library)
    end

    Library.Tab = function(Self, Params)
        Params = Params or { }

        local Window = Self

        local Tab = {
            Name = Params.Name or "Tab",
            Icon = Params.Icon or "circle",
            Window = Window,
            Subs = { },
            Current = nil,
            Active = false,
            Items = { }
        }

        local Items = { }
        local TabH = 34
        local TextW = math.ceil(MeasureText(Tab.Name, 15, 300, UiFont).X)
        local CollapsedW = 40
        local ExpandedW = 40 + TextW + 14

        Tab.CollapsedW = CollapsedW
        Tab.ExpandedW = ExpandedW

        Items.Row = MakeFrame({
            Parent = Window.RailRow,
            Size = UDim2.fromOffset(CollapsedW, TabH),
            Color = "Element",
            Round = 9,
            Clip = true,
            Z = 22
        })

        SetRest(Items.Row.Instance, "BackgroundTransparency", 1)
        Items.Row.Instance.LayoutOrder = #Window.Tabs

        Items.Icon = MakeImage({
            Parent = Items.Row.Instance,
            Icon = Tab.Icon,
            Anchor = Vector2.new(0, 0.5),
            Pos = UDim2.new(0, 10, 0.5, 0),
            Size = UDim2.fromOffset(20, 20),
            Color = "DimIcon",
            Z = 23
        })

        Items.Label = MakeText({
            Parent = Items.Row.Instance,
            Text = Tab.Name,
            TextSize = 15,
            Bold = true,
            Anchor = Vector2.new(0, 0.5),
            Pos = UDim2.new(0, 40, 0.5, 0),
            Size = UDim2.fromOffset(TextW + 8, 20),
            Color = "Text",
            Z = 23
        })

        SetRest(Items.Label.Instance, "TextTransparency", 1)

        local function SyncTabWidth()
            local Bounds = math.ceil(MeasureText(Tab.Name, 15, 300, UiFontBold).X) + 2
            if Bounds <= 2 then return end

            ExpandedW = 40 + Bounds + 14
            Tab.ExpandedW = ExpandedW
            Items.Label.Instance.Size = UDim2.fromOffset(Bounds + 8, 20)

            if Tab.Active then
                Items.Row.Instance.Size = UDim2.fromOffset(ExpandedW, TabH)
            end
        end

        Library:Connect(Items.Label.Instance:GetPropertyChangedSignal("TextBounds"), SyncTabWidth)
        task.defer(SyncTabWidth)
        Library:Connect(Library.UIScale.Instance:GetPropertyChangedSignal("Scale"), SyncTabWidth)

        Items.Hit = MakeButton({
            Parent = Items.Row.Instance,
            Z = 26
        })

        Items.SubRow = Library:Create("ScrollingFrame", {
            Parent = Window.Items.SubBar.Instance,
            Name = "\0",
            BackgroundTransparency = 1,
            ScrollBarThickness = 0,
            ScrollBarImageColor3 = Library.Theme.Accent,
            ScrollingDirection = Enum.ScrollingDirection.X,
            ScrollingEnabled = false,
            Selectable = false,
            Active = true,
            AutomaticCanvasSize = Enum.AutomaticSize.X,
            CanvasSize = UDim2.fromOffset(0, 0),
            Size = UDim2.new(1, 0, 1, 0),
            ZIndex = 21,
            BorderSizePixel = 0
        }):AddToTheme({ ScrollBarImageColor3 = "Accent" })

        Items.SubRow.Instance.Visible = false

        Items.SubLayout = Library:Create("UIListLayout", {
            Parent = Items.SubRow.Instance,
            FillDirection = Enum.FillDirection.Horizontal,
            HorizontalAlignment = Enum.HorizontalAlignment.Left,
            VerticalAlignment = Enum.VerticalAlignment.Center,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 6)
        })

        Library:Create("UIPadding", {
            Parent = Items.SubRow.Instance,
            PaddingLeft = UDim.new(0, 8),
            PaddingRight = UDim.new(0, 8)
        })

        Window.Items.Root:MakeDraggable(Items.SubRow.Instance)

        Tab.SubLayout = Items.SubLayout.Instance

        Library:Connect(Tab.SubLayout:GetPropertyChangedSignal("AbsoluteContentSize"), function()
            if Window.Current == Tab then
                Window:FitSubBar(true)
            end
        end)

        Tab.Items = Items

        function Tab:SetVisual(Active, Instant)
            Tab.Active = Active

            Library:StampResting(Items.Row.Instance, "BackgroundTransparency", Active and 0 or 1)
            Library:StampResting(Items.Label.Instance, "TextTransparency", Active and 0 or 1)

            local Info = Instant and TweenInfo.new(0)
            or TweenInfo.new(0.28, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)

            Library:Tween({
                Size = UDim2.fromOffset(Active and ExpandedW or CollapsedW, TabH)
            }, Info, Items.Row.Instance)

            Library:Tween({ TextTransparency = Active and 0 or 1 }, Info, Items.Label.Instance)

            Items.Icon:ChangeItemTheme({ ImageColor3 = Active and "Accent" or "DimIcon" })
            Items.Icon:Tween({
                ImageColor3 = Active and Library.Theme.Accent or Library.Theme.DimIcon
            }, Info)

            Items.Row:Tween({ BackgroundTransparency = Active and 0 or 1 }, Info)
        end

        Items.Row:OnHover(function()
            if Tab.Active then return end
            Items.Icon:Tween({ ImageColor3 = Library.Theme.Text })
        end, function()
            if Tab.Active then return end
            Items.Icon:Tween({ ImageColor3 = Library.Theme.DimIcon })
        end)

        local function EnterFirstSub()
            local Sub = Tab.Current or Tab.Subs[1]
            if not Sub then return end

            Tab.Current = Sub

            for _, Other in Tab.Subs do
                Other:SetVisual(Other == Sub)
            end

            Sub:Show()
        end

        function Tab:Select()
            if Window.Current == Tab then return end

            Library:CloseAllPopups()

            if Window.Current then
                Window.Current:SetVisual(false)
                Window.Current.Items.SubRow.Instance.Visible = false

                if Window.Current.Current then
                    Window.Current.Current:Hide()
                end
            end

            Window.Current = Tab
            Tab:SetVisual(true)
            Items.SubRow.Instance.Visible = true

            EnterFirstSub()
            Window:LayoutSubBar()
        end

        -- the pill can be dragged from any tab; a drag never counts as a tap
        Window.Items.Root:MakeDraggable(Items.Hit.Instance)

        local Pressed, PressPos, Moved = false, Vector2.zero, false

        Library:Connect(Items.Hit.Instance.InputBegan, function(Input)
            local IsClick = Input.UserInputType == Enum.UserInputType.MouseButton1
            local IsTouch = Input.UserInputType == Enum.UserInputType.Touch

            if not IsClick and not IsTouch then return end

            Pressed = true
            Moved = false
            PressPos = Vector2.new(Input.Position.X, Input.Position.Y)
        end)

        Library:Connect(UserInputService.InputChanged, function(Input)
            if not Pressed then return end

            local IsMove = Input.UserInputType == Enum.UserInputType.MouseMovement
            local IsTouch = Input.UserInputType == Enum.UserInputType.Touch

            if not IsMove and not IsTouch then return end

            if (Vector2.new(Input.Position.X, Input.Position.Y) - PressPos).Magnitude > 8 then
                Moved = true
            end
        end)

        Library:Connect(UserInputService.InputEnded, function(Input)
            local IsClick = Input.UserInputType == Enum.UserInputType.MouseButton1
            local IsTouch = Input.UserInputType == Enum.UserInputType.Touch

            if IsClick or IsTouch then
                Pressed = false
            end
        end)

        Items.Hit:Connect("MouseButton1Click", function()
            if Moved then return end

            if Window.BodyHidden then
                Tab:Select()
                Window:SetBody(true)
            elseif Window.Current == Tab then
                Window:SetBody(false)
            else
                Tab:Select()
            end
        end)

        table.insert(Window.Tabs, Tab)
        Window:LayoutRail()

        if #Window.Tabs == 1 then
            Window.Current = Tab
            Tab:SetVisual(true, true)
            Items.SubRow.Instance.Visible = true

            task.defer(function()
                EnterFirstSub()
                Window:LayoutSubBar()
            end)
        end

        return setmetatable(Tab, Library)
    end

    Library.SubTab = function(Self, Params)
        Params = Params or { }

        local Tab = Self
        local Window = Tab.Window

        local SubTab = {
            Name = Params.Name or "SubTab",
            Icon = Params.Icon or "circle",
            Tab = Tab,
            Window = Window,
            Sections = { },
            Columns = { },
            Active = false,
            ShowToken = 0,
            Items = { }
        }

        local Items = { }
        local ContentW = Window.ContentW
        local ContentH = Window.ContentH
        local ColW = Window.ColW
        local Col2X = Window.Col2X

        local TextW = math.ceil(MeasureText(SubTab.Name, 15, 300, UiFont).X)
        local CollapsedW = 40
        local ExpandedW = 37 + TextW + 12

        SubTab.CollapsedW = CollapsedW
        SubTab.ExpandedW = ExpandedW

        Items.Pill = MakeFrame({
            Parent = Tab.Items.SubRow.Instance,
            Size = UDim2.fromOffset(CollapsedW, 30),
            Color = "Element",
            Round = 5,
            Clip = true,
            Z = 22
        })

        SetRest(Items.Pill.Instance, "BackgroundTransparency", 1)
        Items.Pill.Instance.LayoutOrder = #Tab.Subs

        Items.Icon = MakeImage({
            Parent = Items.Pill.Instance,
            Icon = SubTab.Icon,
            Anchor = Vector2.new(0, 0.5),
            Pos = UDim2.new(0, 11, 0.5, 0),
            Size = UDim2.fromOffset(18, 18),
            Color = "DimIcon",
            Z = 23
        })

        Items.Label = MakeText({
            Parent = Items.Pill.Instance,
            Text = SubTab.Name,
            TextSize = 15,
            Anchor = Vector2.new(0, 0.5),
            Pos = UDim2.new(0, 37, 0.5, 0),
            Size = UDim2.fromOffset(TextW + 8, 20),
            Color = "Text",
            Z = 23
        })

        SetRest(Items.Label.Instance, "TextTransparency", 1)

        local function SyncWidth()
            local Bounds = math.ceil(MeasureText(SubTab.Name, 15, 300, UiFont).X) + 2
            if Bounds <= 2 then return end

            ExpandedW = 37 + Bounds + 12
            SubTab.ExpandedW = ExpandedW
            Items.Label.Instance.Size = UDim2.fromOffset(Bounds + 8, 20)

            if Tab.Current == SubTab then
                Items.Pill.Instance.Size = UDim2.fromOffset(ExpandedW, 30)
                Window:FitSubBar(true)
            end
        end

        Library:Connect(Items.Label.Instance:GetPropertyChangedSignal("TextBounds"), SyncWidth)
        task.defer(SyncWidth)
        Library:Connect(Library.UIScale.Instance:GetPropertyChangedSignal("Scale"), SyncWidth)

        Items.Hit = MakeButton({
            Parent = Items.Pill.Instance,
            Z = 25
        })

        Items.Page = MakeFrame({
            Parent = Library.UnusedHolder.Instance,
            Size = UDim2.fromOffset(ContentW, ContentH),
            Z = 3
        })

        Items.Page.Instance.Visible = false

        local function MakeColumn(X)
            local Scroll = Library:Create("ScrollingFrame", {
                Parent = Items.Page.Instance,
                Name = "\0",
                BackgroundTransparency = 1,
                ScrollBarThickness = 0,
                ScrollBarImageTransparency = 1,
                Selectable = false,
                Active = true,
                Position = UDim2.fromOffset(X, 0),
                Size = UDim2.fromOffset(ColW, ContentH),
                CanvasSize = UDim2.fromOffset(0, 0),
                ZIndex = 3,
                BorderSizePixel = 0
            })

            local Column = {
                Scroll = Scroll,
                Width = ColW,
                Sections = { }
            }

            function Column:Reflow()
                local Y = 0

                for _, Section in Column.Sections do
                    Section.Y = Y
                    Section.Items.Holder.Instance.Position = UDim2.fromOffset(0, Y)
                    Y += Section.Height + 16
                end

                Scroll.Instance.CanvasSize = UDim2.fromOffset(0, math.max(Y - 16, 0))
            end

            return Column
        end

        SubTab.Columns[1] = MakeColumn(0)
        SubTab.Columns[2] = MakeColumn(Col2X)
        SubTab.Items = Items

        function SubTab:SetVisual(Active, Instant)
            Library:StampResting(Items.Pill.Instance, "BackgroundTransparency", Active and 0 or 1)
            Library:StampResting(Items.Label.Instance, "TextTransparency", Active and 0 or 1)

            local Info = Instant and TweenInfo.new(0)
            or TweenInfo.new(0.28, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)

            local Width = Active and ExpandedW or CollapsedW

            Library:Tween({ Size = UDim2.fromOffset(Width, 30) }, Info, Items.Pill.Instance)
            Library:Tween({ TextTransparency = Active and 0 or 1 }, Info, Items.Label.Instance)

            Items.Icon:ChangeItemTheme({ ImageColor3 = Active and "Accent" or "DimIcon" })
            Items.Icon:Tween({
                ImageColor3 = Active and Library.Theme.Accent or Library.Theme.DimIcon
            }, Info)

            Items.Pill:Tween({ BackgroundTransparency = Active and 0 or 1 }, Info)
        end

        Items.Pill:OnHover(function()
            if Tab.Current == SubTab then return end
            Items.Icon:Tween({ ImageColor3 = Library.Theme.Text })
        end, function()
            if Tab.Current == SubTab then return end
            Items.Icon:Tween({ ImageColor3 = Library.Theme.DimIcon })
        end)

        local RowIn = TweenInfo.new(0.3, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
        local Sink = TweenInfo.new(0.28, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)

        local PageSlide = 22
        local RowSlide = 18
        local SectionStep = 0.07
        local RowStep = 0.045

        local function ForEachSectionPart(Section, Handler)
            local Parts = Section.Items

            local Objects = {
                Parts.Header.Instance,
                Parts.HeaderFill.Instance,
                Parts.Label.Instance,
                Parts.Frame.Instance,
                Parts.BodyFill.Instance
            }

            for _, Object in Objects do
                local Properties = Library:GetTweenProperty(Object)
                if not Properties then continue end

                for _, Property in Properties do
                    Handler(Object, Property)
                end
            end
        end

        local function PrimeParts(Section)
            ForEachSectionPart(Section, function(Object, Property)
                Library:CaptureResting(Object, Property)
                Object[Property] = 1
            end)
        end

        local function RevealParts(Section)
            ForEachSectionPart(Section, function(Object, Property)
                local Resting = Library:CaptureResting(Object, Property)
                Library:Tween({ [Property] = Resting }, nil, Object)
            end)
        end

        local function ForEachRow(Handler)
            for _, Column in SubTab.Columns do
                for _, Section in Column.Sections do
                    for _, Data in Section.Rows do
                        Handler(Data, Section)
                    end
                end
            end
        end

        local PageTween

        local function StopTween(Handle)
            if not Handle then return end

            pcall(function()
                Handle:Cancel()
            end)
        end

        local function StopPageTween()
            StopTween(PageTween)
            PageTween = nil
        end

        local function StopRowTweens()
            ForEachRow(function(Data)
                StopTween(Data.Move)
                Data.Move = nil
            end)
        end

        local function LayoutPage()
            for _, Column in SubTab.Columns do
                for _, Section in Column.Sections do
                    Section.Items.Holder.Instance.Position = UDim2.fromOffset(0, Section.Y)
                    Section.Items.Frame.Instance.Position = UDim2.fromOffset(0, 26)

                    for _, Data in Section.Rows do
                        Data.Frame:CancelFade()
                        Data.Frame.Instance.Visible = Data.Visible ~= false
                    end
                end
            end
        end

        local function CleanPage()
            Items.Page.Instance.Position = UDim2.fromOffset(0, 0)
            Items.Page:HardRestore()

            LayoutPage()

            ForEachRow(function(Data)
                Data.Frame.Instance.Position = UDim2.fromOffset(0, Data.Y)
            end)
        end

        function SubTab:Show()
            SubTab.ShowToken += 1

            local Token = SubTab.ShowToken
            SubTab.Active = true

            StopPageTween()
            StopRowTweens()

            Items.Page:CancelFade()
            Items.Page:HardRestore()
            Items.Page.Instance.Parent = Window.Items.Content.Instance
            Items.Page.Instance.Position = UDim2.fromOffset(0, 0)
            Items.Page.Instance.Visible = true

            Library:SafeCall(SubTab.PageIntro)

            if #SubTab.Sections == 0 then return end

            LayoutPage()

            local Order = 0

            for _, Column in SubTab.Columns do
                for _, Section in Column.Sections do
                    Order += 1
                    PrimeParts(Section)

                    for _, Data in Section.Rows do
                        Data.Frame:CancelFade()
                        Data.Frame.Instance.Visible = false
                    end

                    local Slot = Order

                    task.delay((Slot - 1) * SectionStep, function()
                        if SubTab.ShowToken ~= Token or not SubTab.Active then return end

                        RevealParts(Section)

                        for RowIndex, Data in Section.Rows do
                            if Data.Visible == false then continue end

                            task.delay(RowIndex * RowStep, function()
                                if SubTab.ShowToken ~= Token or not SubTab.Active then return end

                                local Home = UDim2.fromOffset(0, Data.Y)

                                Data.Frame.Instance.Visible = true

                                Data.Frame.Instance.Position = UDim2.fromOffset(RowSlide, Data.Y)
                                Data.Move = Library:Tween({ Position = Home }, RowIn, Data.Frame.Instance)
                                Data.Frame:FadeDescendants(true)
                            end)
                        end
                    end)
                end
            end
        end

        function SubTab:Hide(OnDone)
            SubTab.Active = false
            SubTab.ShowToken += 1

            Library:SafeCall(SubTab.PageOutro)

            StopRowTweens()

            ForEachRow(function(Data)
                Data.Frame:CancelFade()
            end)

            StopPageTween()

            PageTween = Library:Tween({
                Position = UDim2.fromOffset(-PageSlide, 0)
            }, Sink, Items.Page.Instance)

            Items.Page:FadeDescendants(false, function()
                if not SubTab.Active then
                    StopPageTween()
                    Items.Page:ResetFade()
                    CleanPage()

                    Items.Page.Instance.Visible = false
                    Items.Page.Instance.Parent = Library.UnusedHolder.Instance
                end

                if OnDone then Library:SafeCall(OnDone) end
            end)
        end

        -- finish a hide with no animation: the page leaves the content area immediately
        function SubTab:HideNow()
            SubTab.Active = false
            SubTab.ShowToken += 1

            StopRowTweens()
            StopPageTween()

            ForEachRow(function(Data)
                Data.Frame:CancelFade()
            end)

            Items.Page:ResetFade()
            CleanPage()

            Items.Page.Instance.Visible = false
            Items.Page.Instance.Parent = Library.UnusedHolder.Instance
        end

        function SubTab:SnapVisible()
            SubTab.ShowToken += 1
            SubTab.Active = true

            StopPageTween()
            StopRowTweens()

            Items.Page:CancelFade()
            CleanPage()

            Items.Page.Instance.Visible = true
        end

        function SubTab:Select()
            if Tab.Current == SubTab then return end

            Library:CloseAllPopups()

            if Tab.Current then
                Tab.Current:SetVisual(false)
                Tab.Current:Hide()
            end

            Tab.Current = SubTab
            SubTab:SetVisual(true)
            SubTab:Show()

            Window:LayoutSubBar()
        end

        Items.Hit:Connect("MouseButton1Down", function()
            SubTab:Select()
        end)

        table.insert(Tab.Subs, SubTab)

        if #Tab.Subs == 1 then
            Tab.Current = SubTab
            SubTab:SetVisual(true, true)
        end

        if Window.Current == Tab then
            Window:LayoutSubBar()
        end

        return setmetatable(SubTab, Library)
    end

    Library.Section = function(Self, Params)
        Params = Params or { }

        local SubTab = Self
        local Side = Params.Side or 1

        if Side == "Right" then Side = 2 end
        if Side == "Left" then Side = 1 end

        local Column = SubTab.Columns[Side] or SubTab.Columns[1]

        local Section = {
            Name = Params.Name or "Section",
            SubTab = SubTab,
            Column = Column,
            Width = Column.Width,
            Y = 0,
            Height = 0,
            Rows = { },
            Dirty = false,
            Items = { }
        }

        local Items = { }

        Items.Holder = MakeFrame({
            Parent = Column.Scroll.Instance,
            Size = UDim2.fromOffset(Column.Width, 40),
            Z = 3
        })

        local HeaderTextW = math.ceil(MeasureText(Section.Name, 15, 240, UiFont).X)
        local HeaderW = HeaderTextW + 38 + math.ceil(HeaderTextW * 0.14)

        Items.Header = MakeFrame({
            Parent = Items.Holder.Instance,
            Pos = UDim2.fromOffset(0, 1),
            Size = UDim2.fromOffset(HeaderW, 25),
            Color = "Section",
            Round = 10,
            Z = 3
        })

        Items.HeaderFill = MakeFrame({
            Parent = Items.Header.Instance,
            Pos = UDim2.fromOffset(0, 15),
            Size = UDim2.fromOffset(HeaderW, 10),
            Color = "Section",
            Z = 3
        })

        Items.Label = MakeText({
            Parent = Items.Header.Instance,
            Text = Section.Name,
            TextSize = 15,
            Anchor = Vector2.new(0, 0.5),
            Pos = UDim2.new(0, 22, 0.5, 1),
            Size = UDim2.fromOffset(HeaderTextW + math.ceil(HeaderTextW * 0.14) + 6, 20),
            Color = "Text",
            Z = 4
        })

        Items.HeaderBar = MakeFrame({
            Parent = Items.Header.Instance,
            Anchor = Vector2.new(0, 0.5),
            Pos = UDim2.new(0, 12, 0.5, 1),
            Size = UDim2.fromOffset(3, 13),
            Color = "Accent",
            Round = 20,
            Z = 4
        })

        local function SyncHeader()
            local Bounds = math.ceil(Items.Label.Instance.TextBounds.X)
            if Bounds <= 0 then return end

            HeaderTextW = Bounds
            HeaderW = Bounds + 38 + math.ceil(Bounds * 0.14)

            Items.Label.Instance.Size = UDim2.fromOffset(Bounds + math.ceil(Bounds * 0.14) + 6, 20)
            Items.Header.Instance.Size = UDim2.fromOffset(HeaderW, 25)
            Items.HeaderFill.Instance.Size = UDim2.fromOffset(HeaderW, 10)
        end

        Library:Connect(Items.Label.Instance:GetPropertyChangedSignal("TextBounds"), SyncHeader)
        task.defer(SyncHeader)

        Items.Frame = MakeFrame({
            Parent = Items.Holder.Instance,
            Pos = UDim2.fromOffset(0, 26),
            Size = UDim2.fromOffset(Column.Width, 14),
            Color = "Section",
            Round = 10,
            Z = 3
        })

        Items.BodyFill = MakeFrame({
            Parent = Items.Frame.Instance,
            Pos = UDim2.fromOffset(0, 0),
            Size = UDim2.fromOffset(10, 10),
            Color = "Section",
            Z = 3
        })

        Section.Items = Items

        function Section:Reflow()
            local Y = 8
            local Visible = 0

            for _, Data in Section.Rows do
                local Shown = Data.Visible ~= false

                Data.Frame.Instance.Visible = Shown

                if not Shown then continue end

                Data.Y = Y
                Data.Frame.Instance.Position = UDim2.fromOffset(0, Y)
                Y += Data.Height
                Visible += 1
            end

            local FrameHeight = Visible > 0 and (Y + 8) or 0

            Items.Frame.Instance.Size = UDim2.fromOffset(Section.Width, FrameHeight)
            Items.Holder.Instance.Visible = Visible > 0
            Section.Height = Visible > 0 and (26 + FrameHeight) or 0
            Items.Holder.Instance.Size = UDim2.fromOffset(Section.Width, math.max(Section.Height, 1))

            Column:Reflow()
        end

        function Section:AddRow(Height, SearchName)
            local Frame = MakeFrame({
                Parent = Items.Frame.Instance,
                Size = UDim2.fromOffset(Section.Width, Height),
                Z = 4
            })

            local Data = {
                Frame = Frame,
                Height = Height,
                Y = 0,
                Visible = true,
                Name = SearchName or Section.Name,
                Section = Section,
                Window = SubTab.Window
            }

            table.insert(Section.Rows, Data)
            table.insert(Library.Searchables, Data)

            Section:Reflow()
            return Frame, Data
        end

        table.insert(SubTab.Sections, Section)
        table.insert(Column.Sections, Section)
        Section:Reflow()

        return setmetatable(Section, Library)
    end

    Library.Toggle = function(Self, Params)
        Params = Params or { }

        local Section = Self

        local Toggle = {
            Name = Params.Name or "Toggle",
            Default = Params.Default or false,
            Flag = Params.Flag,
            Callback = Params.Callback or function() end,
            Value = false,
            Visual = nil,
            Token = 0,
            Items = { }
        }

        -- Tag = "Beta", Risk = "warning" | "danger", Notice = "text shown inside the window when it is switched on"
        local RiskLevel = Params.Risk == true and "warning"
            or (type(Params.Risk) == "string" and string.lower(Params.Risk) or nil)

        local TagSpec = ResolveTag(Params.Tag)

        if RiskLevel and not TagSpec then
            TagSpec = ResolveTag({ Text = RiskLevel == "danger" and "Ban risk" or "Risky", Level = RiskLevel })
        end

        local NoticeLevel = RiskLevel or (TagSpec and TagSpec.Level)
        local NoticeText = Params.Notice or (TagSpec and TagSpec.Notice)
        local WantsNotice = NoticeText ~= nil or NoticeLevel == "warning" or NoticeLevel == "danger"

        local Row = Section:AddRow(32, Toggle.Name)
        local Items = { Row = Row }

        Items.Label = MakeText({
            Parent = Row.Instance,
            Text = Toggle.Name,
            TextSize = 15,
            Anchor = Vector2.new(0, 0.5),
            Pos = UDim2.new(0, 15, 0.5, 0),
            Size = UDim2.fromOffset(Section.Width - 80, 20),
            Color = "DimText",
            Truncate = true,
            Z = 5
        })

        Items.Box = MakeFrame({
            Parent = Row.Instance,
            Anchor = Vector2.new(1, 0.5),
            Pos = UDim2.new(1, -15, 0.5, 0),
            Size = UDim2.fromOffset(35, 21),
            Color = "Element",
            Round = 10,
            Clip = true,
            Z = 5
        })

        Library:Create("UIStroke", {
            Parent = Items.Box.Instance,
            Color = Library.Theme.DimText,
            Thickness = 1,
            Transparency = 0.62
        }):AddToTheme({ Color = "DimText" })

        if TagSpec then
            local TextW = math.ceil(MeasureText(Toggle.Name, 15, 500, UiFont).X) + 4
            local LabelW = math.min(TextW, math.max(Section.Width - 150, 40))

            Items.Label.Instance.Size = UDim2.fromOffset(LabelW, 20)
            MakeTag(Row.Instance, TagSpec, 5, UDim2.new(0, 15 + LabelW + 8, 0.5, 0), Vector2.new(0, 0.5))
        end

        Items.Circle = MakeFrame({
            Parent = Items.Box.Instance,
            Anchor = Vector2.new(0, 0.5),
            Pos = UDim2.new(0, 4, 0.5, 0),
            Size = UDim2.fromOffset(13, 13),
            Color = "DimText",
            Round = 20,
            Z = 6
        })

        MakeAccentShadow(
            Items.Circle.Instance,
            UDim2.fromOffset(3, 3),
            UDim.new(0, 5),
            0.7
        )

        Items.Hit = MakeButton({
            Parent = Row.Instance,
            Size = UDim2.new(1, 0, 1, 0),
            Z = 8
        })

        Toggle.Items = Items

        local Pad = 4
        local InnerW = 35 - Pad * 2
        local LeftPos = UDim2.new(0, Pad, 0.5, 0)
        local RightPos = UDim2.new(1, -Pad, 0.5, 0)
        local Small = UDim2.fromOffset(13, 13)

        function Toggle.SetVisual(State, Instant)
            State = State and true or false
            if Toggle.Visual == State then return end
            Toggle.Visual = State

            Toggle.Token += 1
            local Token = Toggle.Token

            if Toggle.GrowTween then
                pcall(function()
                    Toggle.GrowTween:Cancel()
                end)
            end

            if Toggle.SnapTween then
                pcall(function()
                    Toggle.SnapTween:Cancel()
                end)
            end

            Toggle.GrowTween = nil
            Toggle.SnapTween = nil

            local function BoxFill()
                if State then
                    return Library.Theme.Light:Lerp(Library.Theme.Accent, 0.3)
                end

                return Library.Theme.Element
            end

            local CircleKey = State and "Accent" or "DimText"
            local CircleColor = Library.Theme[CircleKey]
            local LabelColor = State and "Text" or "DimText"

            local StartAnchor = State and Vector2.new(0, 0.5) or Vector2.new(1, 0.5)
            local StartPos = State and LeftPos or RightPos
            local EndAnchor = State and Vector2.new(1, 0.5) or Vector2.new(0, 0.5)
            local EndPos = State and RightPos or LeftPos

            Items.Box:ChangeItemTheme({ BackgroundColor3 = BoxFill })
            Items.Label:ChangeItemTheme({ TextColor3 = LabelColor })
            Items.Circle:ChangeItemTheme({ BackgroundColor3 = CircleKey })

            if Instant then
                Items.Box.Instance.BackgroundColor3 = BoxFill()
                Items.Label.Instance.TextColor3 = Library.Theme[LabelColor]
                Items.Circle.Instance.BackgroundColor3 = CircleColor
                Items.Circle.Instance.Size = Small
                Items.Circle.Instance.AnchorPoint = EndAnchor
                Items.Circle.Instance.Position = EndPos
                return
            end

            local Grow = TweenInfo.new(0.14, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
            local Snap = TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
            local Fade = TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)

            Library:Tween({ BackgroundColor3 = BoxFill() }, Fade, Items.Box.Instance)
            Library:Tween({ TextColor3 = Library.Theme[LabelColor] }, Fade, Items.Label.Instance)
            Library:Tween({ BackgroundColor3 = CircleColor }, Fade, Items.Circle.Instance)

            Items.Circle.Instance.AnchorPoint = StartAnchor
            Items.Circle.Instance.Position = StartPos
            Toggle.GrowTween = Library:Tween({ Size = UDim2.fromOffset(InnerW, 13) }, Grow, Items.Circle.Instance)

            task.delay(0.08, function()
                if Toggle.Token ~= Token then return end

                Items.Circle.Instance.AnchorPoint = EndAnchor
                Items.Circle.Instance.Position = EndPos
                Toggle.SnapTween = Library:Tween({ Size = Small }, Snap, Items.Circle.Instance)
            end)

            task.delay(0.3, function()
                if Toggle.Token ~= Token then return end
                if Items.Circle.Instance.Size == Small then return end

                Items.Circle.Instance.AnchorPoint = EndAnchor
                Items.Circle.Instance.Position = EndPos
                Items.Circle.Instance.Size = Small
            end)
        end

        function Toggle:Set(Bool)
            local Was = Toggle.Value

            Toggle.Value = Bool and true or false

            if Toggle.Value and not Was and WantsNotice then
                ShowRisk(Section, Toggle.Name, NoticeLevel or "warning", NoticeText, Params.NoticeTitle)
            end

            if Toggle.Flag then
                Library.Flags[Toggle.Flag] = Toggle.Value
            end

            Toggle.SetVisual(Toggle.Value, false)

            if Toggle.MobileSync then
                Toggle.MobileSync(Toggle.Value)
            end

            Library:SafeCall(Toggle.Callback, Toggle.Value)
        end

        function Toggle:Get()
            return Toggle.Value
        end

        Items.Hit:Connect("MouseButton1Down", function()
            Toggle:Set(not Toggle.Value)
        end)

        Toggle.SlotX = -58

        local function TakeSlot(Width)
            local X = Toggle.SlotX
            Toggle.SlotX -= Width + 8
            Items.Label.Instance.Size = UDim2.fromOffset(Section.Width + Toggle.SlotX - 15, 20)
            return X
        end

        local function SlotIcon(X, Icon)
            local Glyph = MakeImage({
                Parent = Row.Instance,
                Icon = Icon,
                Anchor = Vector2.new(1, 0.5),
                Pos = UDim2.new(1, X, 0.5, 0),
                Size = UDim2.fromOffset(16, 16),
                Color = "DimText",
                Z = 6
            })

            local Hit = MakeButton({
                Parent = Row.Instance,
                Anchor = Vector2.new(1, 0.5),
                Pos = UDim2.new(1, X + 2, 0.5, 0),
                Size = UDim2.fromOffset(22, 22),
                Z = 9
            })

            Hit:OnHover(function()
                Glyph:Tween({ ImageColor3 = Library.Theme.Text })
            end, function()
                Glyph:Tween({ ImageColor3 = Library.Theme.DimText })
            end)

            return Glyph, Hit
        end

        local function SidePlace(Anchor)
            return function(Off)
                local PScale = Library:GetScreenScale()
                local Right = Anchor.AbsolutePosition.X + Anchor.AbsoluteSize.X
                local PX = Right / PScale + 8 + (Off or 0)
                local PY = (Anchor.AbsolutePosition.Y + GuiInset) / PScale - 4

                return UDim2.fromOffset(PX, PY)
            end
        end

        function Toggle:Colorpicker(CParams)
            CParams = CParams or { }

            local Picker = {
                Color = CParams.Default or Library.Theme.Accent,
                Transparency = CParams.Transparency or 0
            }

            local X = TakeSlot(22)
            local Swatch = MakeSwatch(Row.Instance, X, Picker.Color, 6)

            local Inner = MakeColorPopup(function()
                return Swatch.Halo.Instance
            end, CParams.Name or Toggle.Name, Picker.Color, Picker.Transparency, function(Color, Alpha)
                Picker.Color = Color
                Picker.Transparency = Alpha
                Swatch:SetColor(Color, Alpha)

                if CParams.Flag then
                    Library.Flags[CParams.Flag] = {
                        __color = Color:ToHex(),
                        __alpha = Alpha
                    }
                end

                Library:SafeCall(CParams.Callback, Color, Alpha)
            end)

            Swatch.Hit:Connect("MouseButton1Down", function()
                Inner:SetOpen(not Inner.IsOpen)
            end)

            if CParams.Flag then
                Library.SetFlags[CParams.Flag] = function(Color, Alpha)
                    Inner:Set(Color, Alpha)
                end
            end

            function Picker:Set(Color, Alpha)
                Inner:Set(Color, Alpha)
            end

            Picker.Picker = Inner
            return Picker
        end

        function Toggle:Keybind(KParams)
            KParams = KParams or { }

            local Keybind = {
                Key = KParams.Default,
                Mode = KParams.Mode or "Toggle",
                Flag = KParams.Flag,
                Picking = false,
                IsOpen = false,
                Debounce = false
            }

            Keybind.Mobile = Library:AddMobileBind({
                Name = KParams.Name or Toggle.Name,
                Visible = KParams.MobileButton == true,
                OnPress = function()
                    if Keybind.Mode == "Hold" then
                        Toggle:Set(true)
                    else
                        Toggle:Set(not Toggle.Value)
                    end
                end,
                OnRelease = function()
                    if Keybind.Mode == "Hold" then
                        Toggle:Set(false)
                    end
                end
            })

            if Floating then
                Toggle.MobileSync = function(Value)
                    Keybind.Mobile:SetActive(Value)
                end

                Keybind.Mobile:SetActive(Toggle.Value)
            end

            local function MobileLabel()
                return Keybind.Mobile.Visible and "Button: ON" or "Button: OFF"
            end

            local X = TakeSlot(20)
            local BindIcon, BindHit = SlotIcon(X, "command")

            local PanelW = 160

            local Panel = MakeFrame({
                Parent = Library.UnusedHolder.Instance,
                Size = UDim2.fromOffset(PanelW, 128),
                Color = "Section",
                Round = 8,
                Z = 40
            })

            Panel.Instance.Visible = false

            MakeText({
                Parent = Panel.Instance,
                Text = "Keybind",
                TextSize = 12,
                Pos = UDim2.fromOffset(11, 7),
                Size = UDim2.fromOffset(PanelW - 22, 14),
                Color = "DimText",
                Z = 41
            })

            local KeyBox = MakeFrame({
                Parent = Panel.Instance,
                Pos = UDim2.fromOffset(8, 26),
                Size = UDim2.fromOffset(PanelW - 16, 26),
                Color = "Light",
                Round = 5,
                Z = 41
            })

            local PanelKey = MakeText({
                Parent = KeyBox.Instance,
                Text = "None",
                TextSize = 13,
                Size = UDim2.new(1, 0, 1, 0),
                Color = "Text",
                Align = Enum.TextXAlignment.Center,
                Truncate = true,
                Z = 42
            })

            local KeyHit = MakeButton({
                Parent = KeyBox.Instance,
                Z = 43
            })

            local ModeRows = { }

            local function ModeRow(Y, ModeName)
                local Built = MakeAccentRow({
                    Parent = Panel.Instance,
                    Pos = UDim2.fromOffset(8, Y),
                    Size = UDim2.fromOffset(PanelW - 16, 28),
                    Color = "Element",
                    Text = ModeName,
                    TextSize = 13,
                    LabelSize = UDim2.new(1, -18, 1, 0),
                    LineX = 6,
                    LineH = 14,
                    TextX = 10,
                    TextActiveX = 17,
                    SnapShadow = true,
                    Z = 41
                })

                Built.Hit:Connect("MouseButton1Down", function()
                    Keybind:SetMode(ModeName)
                end)

                table.insert(ModeRows, {
                    Name = ModeName,
                    SetActive = Built.SetActive
                })
            end

            ModeRow(60, "Toggle")
            ModeRow(92, "Hold")

            local function SaveFlag()
                if not Keybind.Flag then return end

                local Data = {
                    Key = Keybind.Key and tostring(Keybind.Key) or "None",
                    Mode = Keybind.Mode
                }

                if Floating then
                    Data.Button = Keybind.Mobile.Visible
                end

                Library.Flags[Keybind.Flag] = Data
            end

            function Keybind:SetMode(Mode, Instant)
                Keybind.Mode = Mode

                for _, Data in ModeRows do
                    Data.SetActive(Data.Name == Mode, Instant)
                end

                SaveFlag()
            end

            function Keybind:Set(Key)
                Keybind.Key = Key
                PanelKey.Instance.Text = Floating and MobileLabel() or KeyName(Key)
                Keybind.Picking = false

                SaveFlag()
            end

            AttachPopup({
                Popup = Keybind,
                Frame = Panel,
                Level = 40,
                GetAnchor = function()
                    return BindHit.Instance
                end,
                Place = SidePlace(BindIcon.Instance),
                From = -6,
                To = 2,
                Retreat = RetreatLeft
            })

            BindHit:Connect("MouseButton1Down", function()
                Keybind:SetOpen(not Keybind.IsOpen)
            end)

            KeyHit:Connect("MouseButton1Click", function()
                if Floating then
                    Keybind.Mobile:SetVisible(not Keybind.Mobile.Visible)
                    PanelKey.Instance.Text = MobileLabel()
                    SaveFlag()
                    return
                end

                CaptureKey(Keybind, PanelKey.Instance, function(Key)
                    Keybind:Set(Key)
                end)
            end)

            Library:Connect(UserInputService.InputBegan, function(Input, Processed)
                if Processed or Keybind.Picking or not Keybind.Key then return end
                if not KeyMatches(Input, Keybind.Key) then return end

                if Keybind.Mode == "Hold" then
                    Toggle:Set(true)
                else
                    Toggle:Set(not Toggle.Value)
                end
            end)

            Library:Connect(UserInputService.InputEnded, function(Input)
                if Keybind.Mode ~= "Hold" or not Keybind.Key then return end
                if not KeyMatches(Input, Keybind.Key) then return end

                Toggle:Set(false)
            end)

            if Keybind.Flag then
                Library.SetFlags[Keybind.Flag] = function(Value)
                    if type(Value) == "table" then
                        if Value.Mode then Keybind:SetMode(Value.Mode, true) end

                        if Value.Button ~= nil and Floating then
                            Keybind.Mobile:SetVisible(Value.Button)
                        end

                        Value = Value.Key
                    end

                    Keybind:Set(ParseKey(Value))
                end
            end

            Keybind:SetMode(Keybind.Mode, true)
            Keybind:Set(Keybind.Key)

            return Keybind
        end

        function Toggle:Extra(EParams)
            EParams = EParams or { }

            if Toggle.ExtraPanel then
                return Toggle.ExtraPanel
            end

            local Extra = {
                IsOpen = false,
                Debounce = false,
                NextY = 30,
                Width = EParams.Width or 220
            }

            local X = TakeSlot(20)
            local ExtraIcon, ExtraHit = SlotIcon(X, "settings-2")

            local Frame = MakeFrame({
                Parent = Library.UnusedHolder.Instance,
                Size = UDim2.fromOffset(Extra.Width, 38),
                Color = "Section",
                Round = 8,
                Z = 2
            })

            Frame.Instance.Visible = false

            MakeText({
                Parent = Frame.Instance,
                Text = Toggle.Name,
                TextSize = 12,
                Pos = UDim2.fromOffset(12, 8),
                Size = UDim2.fromOffset(Extra.Width - 24, 14),
                Color = "DimText",
                Truncate = true,
                Z = 3
            })

            local ChildDim = MakeFrame({
                Parent = Frame.Instance,
                Size = UDim2.new(1, 0, 1, 0),
                Raw = Color3.new(0, 0, 0),
                Alpha = 1,
                Round = 8,
                Z = 30
            })

            ChildDim.Instance.Visible = false
            Library:StampResting(ChildDim.Instance, "BackgroundTransparency", 1)

            local DimShown = false

            function Extra.SetChildDim(Bool)
                if DimShown == Bool then return end
                DimShown = Bool

                local Info = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
                local Target = Bool and 0.5 or 1

                Library:StampResting(ChildDim.Instance, "BackgroundTransparency", Target)

                if Bool then
                    ChildDim.Instance.Visible = true
                end

                Library:Tween({ BackgroundTransparency = Target }, Info, ChildDim.Instance)

                if Bool then return end

                task.delay(0.24, function()
                    if not DimShown then ChildDim.Instance.Visible = false end
                end)
            end

            function Extra:AddRow(Height, SearchName)
                local RowFrame = MakeFrame({
                    Parent = Frame.Instance,
                    Pos = UDim2.fromOffset(0, Extra.NextY),
                    Size = UDim2.fromOffset(Extra.Width, Height),
                    Z = 3
                })

                local Data = {
                    Frame = RowFrame,
                    Height = Height,
                    Y = Extra.NextY,
                    Visible = true,
                    Name = SearchName or Toggle.Name
                }

                Extra.NextY += Height
                Frame.Instance.Size = UDim2.fromOffset(Extra.Width, Extra.NextY + 8)

                return RowFrame, Data
            end

            local function HasOpenChild()
                for _, Value in Library.OpenFrames do
                    if Value.Host == Extra then return true end
                end

                return false
            end

            AttachPopup({
                Popup = Extra,
                Frame = Frame,
                Level = 2,
                GetAnchor = function()
                    return ExtraHit.Instance
                end,
                Place = SidePlace(ExtraIcon.Instance),
                From = -6,
                To = 2,
                Retreat = RetreatLeft,
                KeepOpen = function(Value)
                    return Value == Extra or Value.Host == Extra
                end,
                HoldOpen = HasOpenChild,
                OnClose = function()
                    for _, Value in Library.OpenFrames do
                        if Value.Host == Extra then Value:SetOpen(false) end
                    end
                end
            })

            ExtraHit:Connect("MouseButton1Down", function()
                Extra:SetOpen(not Extra.IsOpen)
            end)

            setmetatable(Extra, {
                __index = function(_, Key)
                    local Builder = Library[Key]
                    if type(Builder) ~= "function" then return nil end

                    return function(SelfArg, BuildParams)
                        local Element = Builder(SelfArg, BuildParams)

                        if type(Element) == "table" then
                            if rawget(Element, "Popup") then Element.Popup.Host = Extra end
                            if rawget(Element, "Picker") then Element.Picker.Host = Extra end
                        end

                        return Element
                    end
                end
            })

            Toggle.ExtraPanel = Extra
            return Extra
        end

        Toggle.Value = Toggle.Default

        if Toggle.Flag then
            Library.Flags[Toggle.Flag] = Toggle.Value

            Library.SetFlags[Toggle.Flag] = function(Value)
                Toggle:Set(Value)
            end
        end

        Toggle.SetVisual(Toggle.Value, true)
        Library:SafeCall(Toggle.Callback, Toggle.Value)

        return setmetatable(Toggle, Library)
    end

    local SlideInfo = TweenInfo.new(0.28, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
    local KnobColor = Color3.fromRGB(197, 197, 197)

    local function MakeKnob(Parent)
        local Knob = MakeFrame({
            Parent = Parent,
            Anchor = Vector2.new(0.5, 0.5),
            Pos = UDim2.new(0, 0, 0.5, 0),
            Size = UDim2.fromOffset(13, 13),
            Raw = KnobColor,
            Round = 20,
            Z = 7
        })

        MakeShadow(Knob.Instance, KnobColor, UDim2.fromOffset(0, 0), UDim.new(0, 5), 0.5)
        return Knob
    end

    local function BuildSliderRow(Section, Name, SearchName)
        local Row = Section:AddRow(44, SearchName or Name)
        local Width = Section.Width
        local TrackW = Width - 30
        local Items = { Row = Row }

        Items.Label = MakeText({
            Parent = Row.Instance,
            Text = Name,
            TextSize = 15,
            Pos = UDim2.fromOffset(15, 3),
            Size = UDim2.fromOffset(Width - 120, 20),
            Color = "Text",
            Truncate = true,
            Z = 5
        })

        Items.Value = MakeText({
            Parent = Row.Instance,
            Text = "",
            TextSize = 15,
            Anchor = Vector2.new(1, 0),
            Pos = UDim2.new(1, -15, 0, 3),
            Size = UDim2.fromOffset(100, 20),
            Color = "DimText",
            Align = Enum.TextXAlignment.Right,
            Truncate = true,
            Z = 5
        })

        Items.Track = MakeFrame({
            Parent = Row.Instance,
            Anchor = Vector2.new(0, 0.5),
            Pos = UDim2.new(0, 15, 0, 32),
            Size = UDim2.fromOffset(TrackW, 10),
            Color = "Light",
            Round = 20,
            Z = 5
        })

        Items.Fill = MakeFrame({
            Parent = Items.Track.Instance,
            Size = UDim2.fromOffset(0, 10),
            Raw = Color3.new(1, 1, 1),
            Round = 20,
            Z = 6
        })

        Library:RegisterGradient(Library:Create("UIGradient", {
            Parent = Items.Fill.Instance
        }).Instance)

        Items.Hit = MakeButton({
            Parent = Row.Instance,
            Pos = UDim2.fromOffset(9, 22),
            Size = UDim2.fromOffset(TrackW + 12, 22),
            Z = 8
        })

        Items.TrackWidth = TrackW
        return Items
    end

    Library.Slider = function(Self, Params)
        Params = Params or { }

        local Section = Self

        local Slider = {
            Name = Params.Name or "Slider",
            Min = Params.Min or 0,
            Max = Params.Max or 100,
            Default = Params.Default or 0,
            Decimals = Params.Decimals or 1,
            Suffix = Params.Suffix or "",
            Flag = Params.Flag,
            Callback = Params.Callback or function() end,
            Value = 0,
            Sliding = false
        }

        local Items = BuildSliderRow(Section, Slider.Name)
        local TrackW = Items.TrackWidth

        Slider.Items = Items
        Items.Knob = MakeKnob(Items.Track.Instance)

        function Slider:Set(Value, Instant)
            local Clamped = math.clamp(Value, Slider.Min, Slider.Max)
            Slider.Value = Library:Round(Clamped, Slider.Decimals)

            if Slider.Flag then
                Library.Flags[Slider.Flag] = Slider.Value
            end

            local Span = Slider.Max - Slider.Min
            local Fraction = Span == 0 and 0 or (Slider.Value - Slider.Min) / Span
            local Info = Instant and TweenInfo.new(0) or SlideInfo

            Library:Tween({ Size = UDim2.fromOffset(Fraction * TrackW, 10) }, Info, Items.Fill.Instance)
            Library:Tween({ Position = UDim2.new(Fraction, 0, 0.5, 0) }, Info, Items.Knob.Instance)

            Items.Value.Instance.Text = tostring(Slider.Value) .. Slider.Suffix
            Library:SafeCall(Slider.Callback, Slider.Value)
        end

        function Slider:Get()
            return Slider.Value
        end

        local function Calculate(Input)
            local Fraction = AxisFraction(Input, Items.Track.Instance, "X")
            return Slider.Min + (Slider.Max - Slider.Min) * Fraction
        end

        local function Apply(Input)
            Slider:Set(Calculate(Input))
        end

        AttachDrag(Items.Hit, {
            OnGrab = function(Input)
                Slider.Sliding = true
                Apply(Input)
            end,
            OnMove = Apply,
            OnRelease = function()
                Slider.Sliding = false
            end
        })

        Slider:Set(Slider.Default, true)

        if Slider.Flag then
            Library.SetFlags[Slider.Flag] = function(Value)
                Slider:Set(Value)
            end
        end

        return setmetatable(Slider, Library)
    end

    Library.RangeSlider = function(Self, Params)
        Params = Params or { }

        local Section = Self

        local Slider = {
            Name = Params.Name or "Range",
            Min = Params.Min or 0,
            Max = Params.Max or 100,
            Default = Params.Default,
            Decimals = Params.Decimals or 1,
            Suffix = Params.Suffix or "",
            Flag = Params.Flag,
            Callback = Params.Callback or function() end,
            Value = { 0, 0 },
            Grabbing = nil
        }

        Slider.MinGap = Params.MinGap or Slider.Decimals
        Slider.Default = Slider.Default or { Slider.Min, Slider.Max }

        local Items = BuildSliderRow(Section, Slider.Name)
        local TrackW = Items.TrackWidth

        Slider.Items = Items
        Items.MinKnob = MakeKnob(Items.Track.Instance)
        Items.MaxKnob = MakeKnob(Items.Track.Instance)

        local function Normalize(Value)
            local Span = Slider.Max - Slider.Min
            return Span == 0 and 0 or (Value - Slider.Min) / Span
        end

        function Slider:Set(MinValue, MaxValue, Instant)
            if type(MinValue) == "table" then
                MinValue, MaxValue = MinValue[1], MinValue[2]
            end

            MinValue = math.clamp(MinValue or Slider.Min, Slider.Min, Slider.Max)
            MaxValue = math.clamp(MaxValue or Slider.Max, Slider.Min, Slider.Max)

            MinValue = Library:Round(MinValue, Slider.Decimals)
            MaxValue = Library:Round(MaxValue, Slider.Decimals)

            if MinValue > MaxValue then
                MinValue, MaxValue = MaxValue, MinValue
            end

            Slider.Value = { MinValue, MaxValue }

            if Slider.Flag then
                Library.Flags[Slider.Flag] = Slider.Value
            end

            local MinF = Normalize(MinValue)
            local MaxF = Normalize(MaxValue)
            local Info = Instant and TweenInfo.new(0) or SlideInfo

            Library:Tween({
                Position = UDim2.fromOffset(MinF * TrackW, 0),
                Size = UDim2.fromOffset((MaxF - MinF) * TrackW, 10)
            }, Info, Items.Fill.Instance)

            Library:Tween({ Position = UDim2.new(MinF, 0, 0.5, 0) }, Info, Items.MinKnob.Instance)
            Library:Tween({ Position = UDim2.new(MaxF, 0, 0.5, 0) }, Info, Items.MaxKnob.Instance)

            local Text = tostring(MinValue) .. Slider.Suffix
            Text = Text .. " - " .. tostring(MaxValue) .. Slider.Suffix

            Items.Value.Instance.Text = Text
            Library:SafeCall(Slider.Callback, Slider.Value)
        end

        function Slider:Get()
            return Slider.Value
        end

        local function Apply(Input)
            local Point = AxisFraction(Input, Items.Track.Instance, "X")
            local Value = Slider.Min + (Slider.Max - Slider.Min) * Point

            if Slider.Grabbing == "Min" then
                Slider:Set(math.min(Value, Slider.Value[2] - Slider.MinGap), Slider.Value[2])
            else
                Slider:Set(Slider.Value[1], math.max(Value, Slider.Value[1] + Slider.MinGap))
            end
        end

        AttachDrag(Items.Hit, {
            OnGrab = function(Input)
                local Point = AxisFraction(Input, Items.Track.Instance, "X")
                local MinF = Normalize(Slider.Value[1])
                local MaxF = Normalize(Slider.Value[2])

                Slider.Grabbing = math.abs(Point - MinF) <= math.abs(Point - MaxF) and "Min" or "Max"
                Apply(Input)
            end,
            OnMove = Apply,
            OnRelease = function()
                Slider.Grabbing = nil
            end
        })

        Slider:Set(Slider.Default[1], Slider.Default[2], true)

        if Slider.Flag then
            Library.SetFlags[Slider.Flag] = function(Value)
                Slider:Set(Value)
            end
        end

        return setmetatable(Slider, Library)
    end

    local function MakeFieldRow(Section, Name, SearchName)
        local Row = Section:AddRow(54, SearchName or Name)
        local Items = { Row = Row }

        Items.Label = MakeText({
            Parent = Row.Instance,
            Text = Name,
            TextSize = 15,
            Pos = UDim2.fromOffset(15, 4),
            Size = UDim2.fromOffset(Section.Width - 30, 18),
            Color = "DimText",
            Truncate = true,
            Z = 5
        })

        Items.Box = MakeFrame({
            Parent = Row.Instance,
            Pos = UDim2.fromOffset(15, 24),
            Size = UDim2.fromOffset(Section.Width - 30, 30),
            Color = "Element",
            Round = 6,
            Clip = true,
            Z = 5
        })

        return Items
    end

    local function MakeSweep(Parent, Z)
        local Sweep = MakeFrame({
            Parent = Parent,
            Anchor = Vector2.new(0.5, 0.5),
            Pos = UDim2.new(0.5, 0, 0.5, 0),
            Size = UDim2.new(0, 0, 1, 0),
            Color = "Accent",
            Round = 6,
            Z = Z
        })

        Sweep.Instance.BackgroundTransparency = 1
        Library:StampResting(Sweep.Instance, "BackgroundTransparency", 1)

        return Sweep
    end

    local function PlaySweep(Sweep)
        local In = TweenInfo.new(0.16, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
        local Out = TweenInfo.new(0.32, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)

        Sweep.Size = UDim2.new(0, 0, 1, 0)
        Sweep.BackgroundTransparency = 1

        Library:Tween({
            Size = UDim2.new(1, 0, 1, 0),
            BackgroundTransparency = 0.15
        }, In, Sweep)

        task.delay(0.17, function()
            Library:Tween({
                Size = UDim2.new(0, 0, 1, 0),
                BackgroundTransparency = 1
            }, Out, Sweep)
        end)
    end

    local function HoverSwap(Frame)
        Frame:OnHover(function()
            Frame:Tween({ BackgroundColor3 = Library.Theme.Hover })
        end, function()
            Frame:Tween({ BackgroundColor3 = Library.Theme.Element })
        end)
    end

    Library.Dropdown = function(Self, Params)
        Params = Params or { }

        local Section = Self

        local Dropdown = {
            Name = Params.Name or "Dropdown",
            Options = Params.Items or Params.Options or { },
            Default = Params.Default,
            Multi = Params.Multi or false,
            Flag = Params.Flag,
            Callback = Params.Callback or function() end,
            Tags = Params.Tags or { },
            Colors = Params.Colors or { },
            Value = nil,
            Items = { }
        }

        if Dropdown.Multi then
            Dropdown.Value = { }
        end

        local Items = MakeFieldRow(Section, Dropdown.Name)

        Items.Selected = MakeText({
            Parent = Items.Box.Instance,
            Text = "None",
            TextSize = 15,
            Pos = UDim2.fromOffset(11, 0),
            Size = UDim2.new(1, -34, 1, 0),
            Color = "Text",
            Truncate = true,
            Z = 6
        })

        Items.Arrow = MakeImage({
            Parent = Items.Box.Instance,
            Icon = "chevron-down",
            Anchor = Vector2.new(1, 0.5),
            Pos = UDim2.new(1, -10, 0.5, 0),
            Size = UDim2.fromOffset(14, 14),
            Color = "DimText",
            Z = 6
        })

        Items.Hit = MakeButton({
            Parent = Items.Box.Instance,
            Z = 7
        })

        Dropdown.Items = Items

        local Popup = MakeOptionPopup(function()
            return Items.Box.Instance
        end)

        Popup.OnState = function(Open)
            Items.Arrow:Tween({ Rotation = Open and 180 or 0 })
        end

        Dropdown.Popup = Popup

        -- the tag of the chosen option is shown inside the box too, next to the arrow
        local BoxTag
        local BoxDot

        local function PaintBoxTag()
            if BoxTag then
                BoxTag.Instance:Destroy()
                BoxTag = nil
            end

            if BoxDot then
                BoxDot.Instance:Destroy()
                BoxDot = nil
            end

            local Tag, Dot = nil, nil

            if not Dropdown.Multi and Dropdown.Value ~= nil then
                Tag = ResolveTag(Dropdown.Tags[tostring(Dropdown.Value)])
                Dot = ToColor3(Dropdown.Colors[tostring(Dropdown.Value)])
            end

            local Left = 0
            local Right = 34

            if Dot then
                BoxDot = MakeDot(Items.Box.Instance, Dot, 14, UDim2.new(0, 12, 0.5, 0), Vector2.new(0, 0.5), 6)
                Left = 24
            end

            if Tag then
                local Pill, TagW = MakeTag(Items.Box.Instance, Tag, 6, UDim2.new(1, -30, 0.5, 0), Vector2.new(1, 0.5))

                BoxTag = Pill
                Right = TagW + 44
            end

            Items.Selected.Instance.Position = UDim2.fromOffset(11 + Left, 0)
            Items.Selected.Instance.Size = UDim2.new(1, -(Right + Left), 1, 0)
        end

        local function Report()
            if Dropdown.Flag then
                Library.Flags[Dropdown.Flag] = Dropdown.Value
            end

            if Dropdown.Multi then
                Items.Selected.Instance.Text = #Dropdown.Value > 0
                and table.concat(Dropdown.Value, ", ")
                or "None"
            else
                Items.Selected.Instance.Text = Dropdown.Value ~= nil
                and tostring(Dropdown.Value)
                or "None"
            end

            PaintBoxTag()

            Library:SafeCall(Dropdown.Callback, Dropdown.Value)
        end

        Popup.OnPick = function(Data)
            local Added = true

            if Dropdown.Multi then
                local Index = table.find(Dropdown.Value, Data.Name)

                if Index then
                    table.remove(Dropdown.Value, Index)
                    Data:Set(false)
                    Added = false
                else
                    table.insert(Dropdown.Value, Data.Name)
                    Data:Set(true)
                end
            else
                Dropdown.Value = Data.Name

                for _, Other in Popup.Order do
                    Other:Set(Other == Data)
                end
            end

            Report()

            -- a risky option tells the user so, inside the window
            local Tag = Data.Tag

            if Added and Tag and (Tag.Notice or Tag.Level == "warning" or Tag.Level == "danger") then
                ShowRisk(Section, Data.Name, Tag.Level, Tag.Notice, Tag.NoticeTitle)
            end
        end

        function Dropdown:Refresh(List, Tags, Colors)
            if Tags then Dropdown.Tags = Tags end
            if Colors then Dropdown.Colors = Colors end

            Popup:Clear()
            Dropdown.Options = List

            for _, Option in List do
                Popup:AddRow(tostring(Option), Dropdown.Tags[tostring(Option)], Dropdown.Colors[tostring(Option)])
            end
        end

        function Dropdown:Set(Value)
            if Dropdown.Multi then
                if type(Value) ~= "table" then return end

                Dropdown.Value = Value

                for _, Data in Popup.Order do
                    Data:Set(table.find(Value, Data.Name) ~= nil, true)
                end
            else
                local Found = false

                for _, Data in Popup.Order do
                    if Data.Name == Value then Found = true end
                end

                if not Found then return end

                Dropdown.Value = Value

                for _, Data in Popup.Order do
                    Data:Set(Data.Name == Value, true)
                end
            end

            Report()
        end

        function Dropdown:Get()
            return Dropdown.Value
        end

        Items.Hit:Connect("MouseButton1Down", function()
            Popup:SetOpen(not Popup.IsOpen)
        end)

        HoverSwap(Items.Box)

        for _, Option in Dropdown.Options do
            Popup:AddRow(tostring(Option), Dropdown.Tags[tostring(Option)], Dropdown.Colors[tostring(Option)])
        end

        if Dropdown.Default ~= nil then
            Dropdown:Set(Dropdown.Default)
        end

        if Dropdown.Flag then
            Library.SetFlags[Dropdown.Flag] = function(Value)
                Dropdown:Set(Value)
            end
        end

        return setmetatable(Dropdown, Library)
    end

    Library.Button = function(Self, Params)
        Params = Params or { }

        local Section = Self

        local Button = {
            Name = Params.Name or "Button",
            Callback = Params.Callback or function() end,
            Items = { }
        }

        local Row = Section:AddRow(36, Button.Name)
        local Items = { Row = Row }

        Items.Frame = MakeFrame({
            Parent = Row.Instance,
            Pos = UDim2.fromOffset(15, 3),
            Size = UDim2.fromOffset(Section.Width - 30, 30),
            Color = "Element",
            Round = 6,
            Clip = true,
            Z = 5
        })

        Items.Sweep = MakeSweep(Items.Frame.Instance, 6)

        Items.Label = MakeText({
            Parent = Items.Frame.Instance,
            Text = Button.Name,
            TextSize = 15,
            Size = UDim2.new(1, 0, 1, 0),
            Color = "Text",
            Align = Enum.TextXAlignment.Center,
            Truncate = true,
            Z = 7
        })

        Items.Hit = MakeButton({
            Parent = Items.Frame.Instance,
            Z = 8
        })

        Button.Items = Items
        HoverSwap(Items.Frame)

        function Button:Press()
            PlaySweep(Items.Sweep.Instance)

            -- small press feedback: the button dips and springs back
            if not Library.ReduceMotion then
                local Gui = Items.Frame.Instance
                local FullW = Section.Width - 30

                Library:Tween({
                    Size = UDim2.fromOffset(FullW - 6, 28),
                    Position = UDim2.fromOffset(18, 4)
                }, TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), Gui)

                task.delay(0.07, function()
                    if not Gui.Parent then return end

                    Library:Tween({
                        Size = UDim2.fromOffset(FullW, 30),
                        Position = UDim2.fromOffset(15, 3)
                    }, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), Gui)
                end)
            end

            Library:SafeCall(Button.Callback)
        end

        function Button:SetText(Text)
            Items.Label.Instance.Text = tostring(Text)
        end

        Items.Hit:Connect("MouseButton1Down", function()
            Button:Press()
        end)

        return setmetatable(Button, Library)
    end

    Library.Textbox = function(Self, Params)
        Params = Params or { }

        local Section = Self

        local Textbox = {
            Name = Params.Name or "Textbox",
            Default = Params.Default or "",
            Placeholder = Params.Placeholder or "...",
            Finished = Params.Finished or false,
            Flag = Params.Flag,
            Callback = Params.Callback or function() end,
            Value = "",
            Items = { }
        }

        local Items = MakeFieldRow(Section, Textbox.Name)

        Items.Input = MakeInput({
            Parent = Items.Box.Instance,
            Placeholder = Textbox.Placeholder,
            Pos = UDim2.fromOffset(11, 0),
            Size = UDim2.new(1, -22, 1, 0),
            TextSize = 15,
            Z = 6
        })

        Textbox.Items = Items

        function Textbox:Set(Value)
            Textbox.Value = tostring(Value)
            Items.Input.Instance.Text = Textbox.Value

            if Textbox.Flag then
                Library.Flags[Textbox.Flag] = Textbox.Value
            end

            Library:SafeCall(Textbox.Callback, Textbox.Value)
        end

        function Textbox:Get()
            return Textbox.Value
        end

        if Textbox.Finished then
            Items.Input:Connect("FocusLost", function(Enter)
                if Enter then
                    Textbox:Set(Items.Input.Instance.Text)
                end
            end)
        else
            Library:Connect(Items.Input.Instance:GetPropertyChangedSignal("Text"), function()
                Textbox:Set(Items.Input.Instance.Text)
            end)
        end

        if Textbox.Default ~= "" then
            Textbox:Set(Textbox.Default)
        end

        if Textbox.Flag then
            Library.SetFlags[Textbox.Flag] = function(Value)
                Textbox:Set(Value)
            end
        end

        return setmetatable(Textbox, Library)
    end

    Library.Keybind = function(Self, Params)
        Params = Params or { }

        local Section = Self

        local Keybind = {
            Name = Params.Name or "Keybind",
            Key = Params.Default,
            Flag = Params.Flag,
            Callback = Params.Callback or function() end,
            Picking = false,
            IsOpen = false,
            Debounce = false,
            Items = { }
        }

        Keybind.Mobile = Library:AddMobileBind({
            Name = Keybind.Name,
            Visible = Params.MobileButton == true,
            OnPress = function()
                Library:SafeCall(Keybind.Callback, Keybind.Key)
            end
        })

        local function MobileLabel()
            return Keybind.Mobile.Visible and "Button: ON" or "Button: OFF"
        end

        local function SaveKeyFlag()
            if not Keybind.Flag then return end

            if Floating then
                Library.Flags[Keybind.Flag] = {
                    Key = Keybind.Key and tostring(Keybind.Key) or "None",
                    Button = Keybind.Mobile.Visible
                }
            else
                Library.Flags[Keybind.Flag] = Keybind.Key and tostring(Keybind.Key) or "None"
            end
        end

        local Row = Section:AddRow(32, Keybind.Name)
        local Items = { Row = Row }

        Items.Label = MakeText({
            Parent = Row.Instance,
            Text = Keybind.Name,
            TextSize = 15,
            Anchor = Vector2.new(0, 0.5),
            Pos = UDim2.new(0, 14, 0.5, 0),
            Size = UDim2.fromOffset(Section.Width - 60, 20),
            Color = "Text",
            Truncate = true,
            Z = 5
        })

        Items.Icon = MakeImage({
            Parent = Row.Instance,
            Icon = "command",
            Anchor = Vector2.new(1, 0.5),
            Pos = UDim2.new(1, -16, 0.5, 0),
            Size = UDim2.fromOffset(16, 16),
            Color = "DimText",
            Z = 6
        })

        Items.Hit = MakeButton({
            Parent = Row.Instance,
            Anchor = Vector2.new(1, 0.5),
            Pos = UDim2.new(1, -8, 0.5, 0),
            Size = UDim2.fromOffset(30, 26),
            Z = 8
        })

        Items.Hit:OnHover(function()
            Items.Icon:Tween({ ImageColor3 = Library.Theme.Text })
        end, function()
            Items.Icon:Tween({ ImageColor3 = Library.Theme.DimText })
        end)

        Keybind.Items = Items

        local PanelW = 170

        local Panel = MakeFrame({
            Parent = Library.UnusedHolder.Instance,
            Size = UDim2.fromOffset(PanelW, 72),
            Color = "Section",
            Round = 8,
            Z = 40
        })

        Panel.Instance.Visible = false

        MakeText({
            Parent = Panel.Instance,
            Text = Keybind.Name,
            TextSize = 12,
            Pos = UDim2.fromOffset(11, 8),
            Size = UDim2.fromOffset(PanelW - 22, 14),
            Color = "DimText",
            Truncate = true,
            Z = 41
        })

        local KeyBox = MakeFrame({
            Parent = Panel.Instance,
            Pos = UDim2.fromOffset(9, 32),
            Size = UDim2.fromOffset(PanelW - 18, 30),
            Color = "Light",
            Round = 5,
            Clip = true,
            Z = 41
        })

        local PanelKey = MakeText({
            Parent = KeyBox.Instance,
            Text = "None",
            TextSize = 13,
            Size = UDim2.new(1, 0, 1, 0),
            Color = "Text",
            Align = Enum.TextXAlignment.Center,
            Truncate = true,
            Z = 42
        })

        local KeyHit = MakeButton({
            Parent = KeyBox.Instance,
            Z = 43
        })

        function Keybind:Set(Key)
            Keybind.Key = Key
            PanelKey.Instance.Text = Floating and MobileLabel() or KeyName(Key)
            Keybind.Picking = false

            SaveKeyFlag()
        end

        function Keybind:Get()
            return Keybind.Key
        end

        AttachPopup({
            Popup = Keybind,
            Frame = Panel,
            Level = 40,
            GetAnchor = function()
                return Items.Hit.Instance
            end,
            Place = function(Off)
                local Anchor = Items.Icon.Instance
                local PScale = Library:GetScreenScale()
                local Right = Anchor.AbsolutePosition.X + Anchor.AbsoluteSize.X
                local PX = Right / PScale + 8 + (Off or 0)
                local PY = (Anchor.AbsolutePosition.Y + GuiInset) / PScale - 4

                return UDim2.fromOffset(PX, PY)
            end,
            From = -6,
            To = 2,
            Retreat = RetreatLeft
        })

        Items.Hit:Connect("MouseButton1Down", function()
            Keybind:SetOpen(not Keybind.IsOpen)
        end)

        KeyHit:Connect("MouseButton1Click", function()
            if Floating then
                Keybind.Mobile:SetVisible(not Keybind.Mobile.Visible)
                PanelKey.Instance.Text = MobileLabel()
                SaveKeyFlag()
                return
            end

            CaptureKey(Keybind, PanelKey.Instance, function(Key)
                Keybind:Set(Key)
            end)
        end)

        Library:Connect(UserInputService.InputBegan, function(Input, Processed)
            if Processed or Keybind.Picking or not Keybind.Key then return end
            if not KeyMatches(Input, Keybind.Key) then return end

            Library:SafeCall(Keybind.Callback, Keybind.Key)
        end)

        Keybind:Set(Keybind.Key)

        if Keybind.Flag then
            Library.SetFlags[Keybind.Flag] = function(Value)
                if type(Value) == "table" then
                    if Value.Button ~= nil and Floating then
                        Keybind.Mobile:SetVisible(Value.Button)
                    end

                    Value = Value.Key
                end

                Keybind:Set(ParseKey(Value))
            end
        end

        return setmetatable(Keybind, Library)
    end

    Library.Colorpicker = function(Self, Params)
        Params = Params or { }

        local Section = Self

        local Colorpicker = {
            Name = Params.Name or "Color",
            Default = Params.Default or Library.Theme.Accent,
            Transparency = Params.Transparency or 0,
            Flag = Params.Flag,
            Callback = Params.Callback or function() end,
            Color = Params.Default or Library.Theme.Accent,
            Items = { }
        }

        local Row = Section:AddRow(32, Colorpicker.Name)
        local Items = { Row = Row }

        Items.Label = MakeText({
            Parent = Row.Instance,
            Text = Colorpicker.Name,
            TextSize = 15,
            Anchor = Vector2.new(0, 0.5),
            Pos = UDim2.new(0, 14, 0.5, 0),
            Size = UDim2.fromOffset(Section.Width - 60, 20),
            Color = "Text",
            Truncate = true,
            Z = 5
        })

        Items.Swatch = MakeSwatch(Row.Instance, -13, Colorpicker.Default, 5)
        Colorpicker.Items = Items

        local Picker = MakeColorPopup(function()
            return Items.Swatch.Halo.Instance
        end, Colorpicker.Name, Colorpicker.Default, Colorpicker.Transparency, function(Color, Alpha)
            Colorpicker.Color = Color
            Colorpicker.Transparency = Alpha
            Items.Swatch:SetColor(Color, Alpha)

            if Colorpicker.Flag then
                Library.Flags[Colorpicker.Flag] = {
                    __color = Color:ToHex(),
                    __alpha = Alpha
                }
            end

            Library:SafeCall(Colorpicker.Callback, Color, Alpha)
        end)

        Colorpicker.Picker = Picker

        function Colorpicker:Set(Color, Alpha)
            Picker:Set(Color, Alpha)
        end

        function Colorpicker:Get()
            return Colorpicker.Color, Colorpicker.Transparency
        end

        Items.Swatch.Hit:Connect("MouseButton1Down", function()
            Picker:SetOpen(not Picker.IsOpen)
        end)

        if Colorpicker.Flag then
            Library.SetFlags[Colorpicker.Flag] = function(Color, Alpha)
                Picker:Set(Color, Alpha)
            end
        end

        return setmetatable(Colorpicker, Library)
    end

    Library.Label = function(Self, Params)
        Params = Params or { }

        local Section = Self

        local Label = {
            Name = Params.Name or "Label",
            Items = { }
        }

        local Row = Section:AddRow(24, Label.Name)

        Label.Items.Text = MakeText({
            Parent = Row.Instance,
            Text = Label.Name,
            TextSize = 15,
            Anchor = Vector2.new(0, 0.5),
            Pos = UDim2.new(0, 14, 0.5, 0),
            Size = UDim2.fromOffset(Section.Width - 28, 20),
            Color = "DimText",
            Truncate = true,
            Z = 5
        })

        function Label:Set(Text)
            Label.Items.Text.Instance.Text = tostring(Text)
        end

        return setmetatable(Label, Library)
    end

    -- Stat: a read-only row with the name on the left and a value on the right (key status, expiry date, ping, ...)
    --   Section:Stat({ Name = "Status", Value = "Active", Color = "Accent" })   Color: a theme color name or a Color3
    --   Stat:Set(Value), Stat:SetColor(Color), Stat:Get()
    Library.Stat = function(Self, Params)
        Params = Params or { }

        local Section = Self

        local Stat = {
            Name = Params.Name or "Stat",
            Value = tostring(Params.Value == nil and "" or Params.Value),
            Items = { }
        }

        local Tone = Params.Color or "Text"
        local Row = Section:AddRow(26, Stat.Name)
        local Total = Section.Width - 28
        local NameW = math.floor(Total * 0.4)

        local function ToneColor()
            if typeof(Tone) == "Color3" then
                return Tone
            end

            return Library.Theme[Tone] or Library.Theme.Text
        end

        Stat.Items.Name = MakeText({
            Parent = Row.Instance,
            Text = Stat.Name,
            TextSize = 15,
            Anchor = Vector2.new(0, 0.5),
            Pos = UDim2.new(0, 14, 0.5, 0),
            Size = UDim2.fromOffset(NameW, 20),
            Color = "DimText",
            Truncate = true,
            Z = 5
        })

        Stat.Items.Value = MakeText({
            Parent = Row.Instance,
            Text = Stat.Value,
            TextSize = 15,
            Anchor = Vector2.new(1, 0.5),
            Pos = UDim2.new(1, -14, 0.5, 0),
            Size = UDim2.fromOffset(Total - NameW - 8, 20),
            Color = "Text",
            Align = Enum.TextXAlignment.Right,
            Truncate = true,
            Z = 5
        })

        Stat.Items.Value:ChangeItemTheme({ TextColor3 = ToneColor })
        Stat.Items.Value.Instance.TextColor3 = ToneColor()

        function Stat:Set(Value)
            Stat.Value = tostring(Value)
            Stat.Items.Value.Instance.Text = Stat.Value
        end

        function Stat:Get()
            return Stat.Value
        end

        function Stat:SetColor(Color)
            Color = Color or "Text"

            if Tone == Color then return end

            Tone = Color
            Stat.Items.Value:Tween({ TextColor3 = ToneColor() })
        end

        return setmetatable(Stat, Library)
    end

    Library.Paragraph = function(Self, Params)
        Params = Params or { }

        local Section = Self

        local Paragraph = {
            Title = Params.Title or Params.Name or "Paragraph",
            Content = Params.Content or "",
            Items = { }
        }

        local Width = Section.Width - 28
        local TitleBounds = MeasureText(Paragraph.Title, 15, Width, UiFont)
        local BodyBounds = MeasureText(Paragraph.Content, 14, Width, UiFont)
        local Total = TitleBounds.Y + BodyBounds.Y + 16

        local Row = Section:AddRow(Total, Paragraph.Title .. " " .. Paragraph.Content)

        local function Block(Text, TextSize, Y, Height, Color)
            local Item = MakeText({
                Parent = Row.Instance,
                Text = Text,
                TextSize = TextSize,
                Pos = UDim2.fromOffset(14, Y),
                Size = UDim2.fromOffset(Width, Height),
                Color = Color,
                Wrap = true,
                Z = 5
            })

            Item.Instance.TextYAlignment = Enum.TextYAlignment.Top
            return Item
        end

        Paragraph.Items.Title = Block(Paragraph.Title, 15, 6, TitleBounds.Y, "Text")
        Paragraph.Items.Body = Block(Paragraph.Content, 14, TitleBounds.Y + 8, BodyBounds.Y, "DimText")

        function Paragraph:SetTitle(Text)
            Paragraph.Items.Title.Instance.Text = tostring(Text)
        end

        function Paragraph:SetContent(Text)
            Paragraph.Items.Body.Instance.Text = tostring(Text)
        end

        return setmetatable(Paragraph, Library)
    end

    -- Dashboard pieces ----------------------------------------------------------------------------------------------------
    -- Section:Hero({ Image, Title, Subtitle, Pills = { { Name = "Place", Value = 123 } }, Round = 14, Placeholder = "gamepad-2" })
    --     a picture with a title, a line under it and small name / value pills (game card, profile card)
    --     Hero:SetImage(x) / SetTitle(t) / SetSubtitle(t) / SetPill(name, value)
    -- Section:Tiles({ Columns = 2, Tiles = { { Name = "Ping", Value = "-", Icon = "wifi" } } })   Tiles:Set(name, value)
    -- Section:Graph({ Name = "FPS", Unit = " fps", Samples = 36, Height = 64, Min = 1, Max = nil })   Graph:Push(number)
    --     with Better = "higher" | "lower", Good = n, Bad = n, Labels = { "Smooth", "OK", "Laggy" } the graph also analyses
    --     itself: colored bars, a verdict pill, average / lowest / highest / spread and a trend (improving, steady, worsening)

    local function ShowPicture(Object, Source)
        if type(Source) == "string" and (string.match(Source, "^rbxthumb://") or string.match(Source, "^rbxasset://")) then
            Object.Image = Source
            Object.ImageRectOffset = Vector2.new(0, 0)
            Object.ImageRectSize = Vector2.new(0, 0)
        else
            ApplyIcon(Object, Source)
        end
    end

    Library.Hero = function(Self, Params)
        Params = Params or { }

        local Section = Self

        local Hero = {
            Title = tostring(Params.Title or Params.Name or ""),
            Subtitle = tostring(Params.Subtitle or ""),
            Pills = { },
            Items = { }
        }

        local Pad = 14
        local Pic = 72
        local Round = Params.Round or 14
        local TextX = Pad + Pic + 12
        local TextW = math.max(Section.Width - TextX - Pad, 40)

        local Row = Section:AddRow(Pic + 24, Hero.Title)

        local Frame = MakeFrame({
            Parent = Row.Instance,
            Pos = UDim2.fromOffset(Pad, 12),
            Size = UDim2.fromOffset(Pic, Pic),
            Color = "Element",
            Round = Round,
            Clip = true,
            Z = 5
        })

        Library:Create("UIStroke", {
            Parent = Frame.Instance,
            Color = Library.Theme.Light,
            Thickness = 1
        }):AddToTheme({ Color = "Light" })

        local Placeholder = MakeImage({
            Parent = Frame.Instance,
            Icon = Params.Placeholder or "image",
            Anchor = Vector2.new(0.5, 0.5),
            Pos = UDim2.new(0.5, 0, 0.5, 0),
            Size = UDim2.fromOffset(26, 26),
            Z = 6
        })

        local Picture = Library:Create("ImageLabel", {
            Parent = Frame.Instance,
            Name = "\0",
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 1, 0),
            ScaleType = Enum.ScaleType.Crop,
            BorderSizePixel = 0,
            ZIndex = 7
        })

        Corner(Picture.Instance, Round)

        Hero.Items.Title = MakeText({
            Parent = Row.Instance,
            Text = Hero.Title,
            TextSize = 17,
            Bold = true,
            Pos = UDim2.fromOffset(TextX, 14),
            Size = UDim2.fromOffset(TextW, 22),
            Color = "Text",
            Truncate = true,
            Z = 5
        })

        Hero.Items.Subtitle = MakeText({
            Parent = Row.Instance,
            Text = Hero.Subtitle,
            TextSize = 13,
            Pos = UDim2.fromOffset(TextX, 38),
            Size = UDim2.fromOffset(TextW, 16),
            Color = "DimText",
            Truncate = true,
            Z = 5
        })

        local PillHolder = MakeFrame({
            Parent = Row.Instance,
            Pos = UDim2.fromOffset(TextX, 12 + Pic - 22),
            Size = UDim2.fromOffset(TextW, 22),
            Z = 5
        })

        PillHolder.Instance.ClipsDescendants = true

        local function LayoutPills()
            local X = 0

            for _, Pill in Hero.Pills do
                local NameW = math.ceil(MeasureText(Pill.Name, 12, 200, UiFont).X)
                local ValueW = math.ceil(MeasureText(Pill.Text, 12, 300, UiFont).X)
                local Width = 10 + NameW + 6 + ValueW + 10

                Pill.Frame.Instance.Position = UDim2.fromOffset(X, 0)
                Pill.Frame.Instance.Size = UDim2.fromOffset(Width, 22)

                Pill.NameLabel.Instance.Position = UDim2.fromOffset(10, 0)
                Pill.NameLabel.Instance.Size = UDim2.fromOffset(NameW + 2, 22)

                Pill.ValueLabel.Instance.Position = UDim2.fromOffset(10 + NameW + 6, 0)
                Pill.ValueLabel.Instance.Size = UDim2.fromOffset(ValueW + 2, 22)

                X += Width + 6
            end
        end

        local function AddPill(Name, Value)
            local Pill = {
                Name = tostring(Name),
                Text = tostring(Value)
            }

            Pill.Frame = MakeFrame({
                Parent = PillHolder.Instance,
                Size = UDim2.fromOffset(60, 22),
                Color = "Element",
                Round = 6,
                Z = 6
            })

            Pill.NameLabel = MakeText({
                Parent = Pill.Frame.Instance,
                Text = Pill.Name,
                TextSize = 12,
                Size = UDim2.fromOffset(30, 22),
                Color = "DimText",
                Z = 7
            })

            Pill.ValueLabel = MakeText({
                Parent = Pill.Frame.Instance,
                Text = Pill.Text,
                TextSize = 12,
                Size = UDim2.fromOffset(30, 22),
                Color = "Text",
                Z = 7
            })

            table.insert(Hero.Pills, Pill)
            LayoutPills()
        end

        for _, Spec in Params.Pills or { } do
            AddPill(Spec.Name or Spec[1] or "", Spec.Value or Spec[2] or "")
        end

        local ImageToken = 0

        function Hero:SetImage(Source)
            ImageToken += 1

            local Token = ImageToken

            if Source == nil or Source == "" or Source == 0 then
                Picture.Instance.Image = ""
                Placeholder.Instance.Visible = true
                return
            end

            ShowPicture(Picture.Instance, Source)

            -- the placeholder stays until the picture has really loaded (or forever, if it never does)
            task.spawn(function()
                for _ = 1, 50 do
                    if Token ~= ImageToken or not Picture.Instance.Parent then return end

                    if Picture.Instance.IsLoaded then
                        Placeholder.Instance.Visible = false
                        return
                    end

                    task.wait(0.15)
                end
            end)
        end

        function Hero:SetTitle(Text)
            Hero.Title = tostring(Text)
            Hero.Items.Title.Instance.Text = Hero.Title
        end

        function Hero:SetSubtitle(Text)
            Hero.Subtitle = tostring(Text)
            Hero.Items.Subtitle.Instance.Text = Hero.Subtitle
        end

        function Hero:SetPill(Name, Value)
            for _, Pill in Hero.Pills do
                if Pill.Name == tostring(Name) then
                    Pill.Text = tostring(Value)
                    Pill.ValueLabel.Instance.Text = Pill.Text
                    LayoutPills()
                    return
                end
            end

            AddPill(Name, Value)
        end

        if Params.Image ~= nil then
            Hero:SetImage(Params.Image)
        end

        return setmetatable(Hero, Library)
    end

    Library.Tiles = function(Self, Params)
        Params = Params or { }

        local Section = Self

        local List = Params.Tiles or { }
        local Cols = math.max(Params.Columns or 2, 1)
        local Pad, Gap, TileH = 14, 8, 58
        local TileW = math.floor((Section.Width - Pad * 2 - Gap * (Cols - 1)) / Cols)
        local Rows = math.max(math.ceil(#List / Cols), 1)

        local Row = Section:AddRow(Rows * TileH + (Rows - 1) * Gap + 16, "Stats")

        local Tiles = {
            Values = { },
            Items = { }
        }

        for Index, Spec in List do
            local Col = (Index - 1) % Cols
            local Line = math.floor((Index - 1) / Cols)

            local Tile = MakeFrame({
                Parent = Row.Instance,
                Pos = UDim2.fromOffset(Pad + Col * (TileW + Gap), 8 + Line * (TileH + Gap)),
                Size = UDim2.fromOffset(TileW, TileH),
                Color = "Element",
                Round = 10,
                Z = 5
            })

            local LabelX = 12

            if Spec.Icon then
                MakeImage({
                    Parent = Tile.Instance,
                    Icon = Spec.Icon,
                    Pos = UDim2.fromOffset(12, 10),
                    Size = UDim2.fromOffset(14, 14),
                    Color = "DimIcon",
                    Z = 6
                })

                LabelX = 32
            end

            MakeText({
                Parent = Tile.Instance,
                Text = tostring(Spec.Name or ""),
                TextSize = 12,
                Pos = UDim2.fromOffset(LabelX, 9),
                Size = UDim2.fromOffset(TileW - LabelX - 8, 16),
                Color = "DimText",
                Truncate = true,
                Z = 6
            })

            Tiles.Values[tostring(Spec.Name)] = MakeText({
                Parent = Tile.Instance,
                Text = tostring(Spec.Value or "-"),
                TextSize = 18,
                Bold = true,
                Pos = UDim2.fromOffset(12, 28),
                Size = UDim2.fromOffset(TileW - 24, 22),
                Color = "Text",
                Truncate = true,
                Z = 6
            })
        end

        function Tiles:Set(Name, Value)
            local Text = Tiles.Values[tostring(Name)]

            if Text then
                Text.Instance.Text = tostring(Value)
            end
        end

        return setmetatable(Tiles, Library)
    end

    Library.Graph = function(Self, Params)
        Params = Params or { }

        local Section = Self

        local Graph = {
            Name = tostring(Params.Name or "Graph"),
            Unit = tostring(Params.Unit or ""),
            Samples = math.clamp(math.floor(Params.Samples or 36), 8, 80),
            Floor = Params.Min or 1,
            Max = Params.Max,
            Values = { },
            Items = { }
        }

        -- Analysis: Better = "higher" (fps) or "lower" (ping), Good / Bad are the two limits, Labels are the three words
        -- for good / ok / bad. Without Good and Bad the graph is just bars.
        local Rated = Params.Good ~= nil and Params.Bad ~= nil
        local Higher = Params.Better ~= "lower"
        local Labels = Params.Labels or { "Good", "OK", "Poor" }

        local Shades = {
            Color3.fromRGB(72, 214, 168),
            Color3.fromRGB(255, 170, 60),
            Color3.fromRGB(235, 87, 87)
        }

        local function Rate(Value)
            if Higher then
                return Value >= Params.Good and 1 or (Value >= Params.Bad and 2 or 3)
            end

            return Value <= Params.Good and 1 or (Value <= Params.Bad and 2 or 3)
        end

        local Pad = 14
        local PlotH = Params.Height or 64
        local Count = Graph.Samples
        local Extra = Rated and 24 or 0

        local Row = Section:AddRow(PlotH + 44 + Extra, Graph.Name)

        local NameText = MakeText({
            Parent = Row.Instance,
            Text = Graph.Name,
            TextSize = 14,
            Pos = UDim2.fromOffset(Pad, 8),
            Size = UDim2.fromOffset(Section.Width - Pad * 2 - 100, 18),
            Color = "DimText",
            Truncate = true,
            Z = 5
        })

        Graph.Items.Value = MakeText({
            Parent = Row.Instance,
            Text = "-",
            TextSize = 15,
            Bold = true,
            Anchor = Vector2.new(1, 0),
            Pos = UDim2.fromOffset(Section.Width - Pad, 8),
            Size = UDim2.fromOffset(100, 18),
            Color = "Text",
            Align = Enum.TextXAlignment.Right,
            Z = 5
        })

        -- the verdict ("Smooth", "Laggy", ...) as a small pill next to the name
        local Pill, PillText

        if Rated then
            local NameW = math.ceil(MeasureText(Graph.Name, 14, 300, UiFont).X)

            Pill = MakeFrame({
                Parent = Row.Instance,
                Pos = UDim2.fromOffset(Pad + NameW + 8, 10),
                Size = UDim2.fromOffset(60, 16),
                Raw = Shades[1],
                Alpha = 0.84,
                Round = 8,
                Z = 5
            })

            PillText = MakeText({
                Parent = Pill.Instance,
                Text = "",
                TextSize = 11,
                Bold = true,
                Size = UDim2.new(1, 0, 1, 0),
                Align = Enum.TextXAlignment.Center,
                Z = 6
            })

            PillText:ChangeItemTheme({ })
            Pill.Instance.Visible = false
        end

        local PlotW = Section.Width - Pad * 2

        local Plot = MakeFrame({
            Parent = Row.Instance,
            Pos = UDim2.fromOffset(Pad, 32),
            Size = UDim2.fromOffset(PlotW, PlotH),
            Color = "Element",
            Round = 8,
            Clip = true,
            Z = 5
        })

        local Gap = 2
        local BarW = math.max(math.floor((PlotW - 12 - Gap * (Count - 1)) / Count), 2)
        local StartX = math.floor((PlotW - (Count * BarW + (Count - 1) * Gap)) / 2)
        local Bars = { }

        for Index = 1, Count do
            local Bar = MakeFrame({
                Parent = Plot.Instance,
                Anchor = Vector2.new(0, 1),
                Pos = UDim2.fromOffset(StartX + (Index - 1) * (BarW + Gap), PlotH - 6),
                Size = UDim2.fromOffset(BarW, 2),
                Color = "Accent",
                Round = 2,
                Z = 6
            })

            if Rated then
                Bar:ChangeItemTheme({ })
            end

            Bar.Instance.Visible = false
            Bars[Index] = { Frame = Bar, Shown = false }
        end

        -- the analysis line under the bars: average, lowest, highest, and where it is heading
        local StatsText, TrendText

        if Rated then
            StatsText = MakeText({
                Parent = Row.Instance,
                Text = "",
                TextSize = 12,
                Pos = UDim2.fromOffset(Pad, 32 + PlotH + 6),
                Size = UDim2.fromOffset(PlotW - 80, 16),
                Color = "DimText",
                Truncate = true,
                Z = 5
            })

            TrendText = MakeText({
                Parent = Row.Instance,
                Text = "",
                TextSize = 12,
                Bold = true,
                Anchor = Vector2.new(1, 0),
                Pos = UDim2.fromOffset(Section.Width - Pad, 32 + PlotH + 6),
                Size = UDim2.fromOffset(80, 16),
                Color = "DimText",
                Align = Enum.TextXAlignment.Right,
                Z = 5
            })

            TrendText:ChangeItemTheme({ })
        end

        local function Motion(Seconds)
            return TweenInfo.new(Library.ReduceMotion and 0 or Seconds, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
        end

        local function Analyse()
            local Total, Low, High = 0, math.huge, -math.huge

            for _, Value in Graph.Values do
                Total += Value
                Low = math.min(Low, Value)
                High = math.max(High, Value)
            end

            local Average = Total / #Graph.Values
            local Spread = 0

            for _, Value in Graph.Values do
                Spread += (Value - Average) ^ 2
            end

            Spread = math.sqrt(Spread / #Graph.Values)

            local Verdict = Rate(Average)

            PillText.Instance.Text = string.upper(tostring(Labels[Verdict] or ""))
            PillText.Instance.TextColor3 = Shades[Verdict]

            local PillW = math.ceil(MeasureText(PillText.Instance.Text, 11, 200, UiFontBold).X) + 14

            Pill.Instance.Size = UDim2.fromOffset(PillW, 16)
            Library:Tween({ BackgroundColor3 = Shades[Verdict] }, Motion(0.4), Pill.Instance)
            Pill.Instance.Visible = true

            StatsText.Instance.Text = string.format(
                "avg %d   min %d   max %d   +/-%d",
                math.floor(Average + 0.5), math.floor(Low + 0.5), math.floor(High + 0.5), math.floor(Spread + 0.5)
            )

            -- heading: the first third of the samples against the last third
            local Trend, TrendColor = "collecting", nil

            if #Graph.Values >= 9 then
                local Third = math.floor(#Graph.Values / 3)
                local Head, Tail = 0, 0

                for Index = 1, Third do
                    Head += Graph.Values[Index]
                    Tail += Graph.Values[#Graph.Values - Index + 1]
                end

                local Change = (Tail - Head) / Third
                local Limit = math.max(Average * 0.06, 1)

                if math.abs(Change) < Limit then
                    Trend, TrendColor = "steady", nil
                elseif (Change > 0) == Higher then
                    Trend, TrendColor = "improving", Shades[1]
                else
                    Trend, TrendColor = "worsening", Shades[3]
                end
            end

            TrendText.Instance.Text = Trend
            TrendText.Instance.TextColor3 = TrendColor or Library.Theme.DimText
        end

        local function Paint()
            local Top = Graph.Max or Graph.Floor

            if not Graph.Max then
                for _, Value in Graph.Values do
                    if Value > Top then Top = Value end
                end
            end

            Top = math.max(Top, 1)

            local Shift = Count - #Graph.Values

            for Index = 1, Count do
                local Value = Graph.Values[Index - Shift]
                local Entry = Bars[Index]
                local Bar = Entry.Frame.Instance

                if Value then
                    local Height = math.max(math.floor((PlotH - 12) * math.clamp(Value / Top, 0, 1)), 2)

                    if not Entry.Shown then
                        -- a new bar grows up from the floor
                        Entry.Shown = true
                        Bar.Size = UDim2.fromOffset(BarW, 2)
                        Bar.Visible = true
                    end

                    Library:Tween({ Size = UDim2.fromOffset(BarW, Height) }, Motion(0.35), Bar)

                    if Rated then
                        Library:Tween({ BackgroundColor3 = Shades[Rate(Value)] }, Motion(0.35), Bar)
                    end
                else
                    Entry.Shown = false
                    Bar.Visible = false
                end
            end
        end

        function Graph:Push(Value)
            Value = tonumber(Value) or 0

            table.insert(Graph.Values, Value)

            if #Graph.Values > Count then
                table.remove(Graph.Values, 1)
            end

            Graph.Items.Value.Instance.Text = tostring(math.floor(Value + 0.5)) .. Graph.Unit
            Paint()

            if Rated then
                Analyse()
            end
        end

        return setmetatable(Graph, Library)
    end

    Library.ThemeConfig = function(Self, Params)
        Params = Params or { }

        local SubTab = Self
        local Window = SubTab.Window
        local Page = SubTab.Items.Page
        local ContentH = Window.ContentH
        local ColW = Window.ColW
        local Col2X = Window.Col2X

        SubTab.Columns[1].Scroll.Instance.Visible = false
        SubTab.Columns[2].Scroll.Instance.Visible = false

        local Config = {
            Rows = { },
            Selected = nil,
            IntroToken = 0,
            Items = { }
        }

        local Items = Config.Items

        local function ConfigPath(Name)
            return Library.ConfigFolder .. "/" .. Name .. ".json"
        end

        Items.CreateBox = MakeFrame({
            Parent = Page.Instance,
            Pos = UDim2.fromOffset(0, 0),
            Size = UDim2.fromOffset(ColW, 40),
            Z = 3
        })

        Items.NameBox = MakeFrame({
            Parent = Items.CreateBox.Instance,
            Size = UDim2.fromOffset(ColW - 94, 40),
            Color = "Element",
            Round = 6,
            Clip = true,
            Z = 4
        })

        MakeImage({
            Parent = Items.NameBox.Instance,
            Icon = "pencil",
            Anchor = Vector2.new(0, 0.5),
            Pos = UDim2.new(0, 12, 0.5, 0),
            Size = UDim2.fromOffset(14, 14),
            Color = "DimText",
            Z = 5
        })

        Items.NameInput = MakeInput({
            Parent = Items.NameBox.Instance,
            Placeholder = "config name",
            Pos = UDim2.fromOffset(34, 0),
            Size = UDim2.new(1, -44, 1, 0),
            TextSize = 15,
            Z = 5
        })

        Items.Create = MakeFrame({
            Parent = Items.CreateBox.Instance,
            Anchor = Vector2.new(1, 0),
            Pos = UDim2.new(1, 0, 0, 0),
            Size = UDim2.fromOffset(84, 40),
            Color = "Element",
            Round = 6,
            Clip = true,
            Z = 4
        })

        HoverSwap(Items.Create)
        Items.CreateSweep = MakeSweep(Items.Create.Instance, 5)

        MakeText({
            Parent = Items.Create.Instance,
            Text = "Create",
            TextSize = 15,
            Size = UDim2.new(1, 0, 1, 0),
            Color = "Text",
            Align = Enum.TextXAlignment.Center,
            Z = 6
        })

        Items.CreateHit = MakeButton({
            Parent = Items.Create.Instance,
            Z = 7
        })

        -- import row: paste a shared config (the JSON copied with the share icon) and press Import
        Items.ImportBox = MakeFrame({
            Parent = Page.Instance,
            Pos = UDim2.fromOffset(0, 52),
            Size = UDim2.fromOffset(ColW, 40),
            Z = 3
        })

        Items.PasteBox = MakeFrame({
            Parent = Items.ImportBox.Instance,
            Size = UDim2.fromOffset(ColW - 94, 40),
            Color = "Element",
            Round = 6,
            Clip = true,
            Z = 4
        })

        MakeImage({
            Parent = Items.PasteBox.Instance,
            Icon = "clipboard-paste",
            Anchor = Vector2.new(0, 0.5),
            Pos = UDim2.new(0, 12, 0.5, 0),
            Size = UDim2.fromOffset(14, 14),
            Color = "DimText",
            Z = 5
        })

        Items.PasteInput = MakeInput({
            Parent = Items.PasteBox.Instance,
            Placeholder = "paste CODEXA code",
            Pos = UDim2.fromOffset(34, 0),
            Size = UDim2.new(1, -44, 1, 0),
            TextSize = 15,
            Z = 5
        })

        Items.Import = MakeFrame({
            Parent = Items.ImportBox.Instance,
            Anchor = Vector2.new(1, 0),
            Pos = UDim2.new(1, 0, 0, 0),
            Size = UDim2.fromOffset(84, 40),
            Color = "Element",
            Round = 6,
            Clip = true,
            Z = 4
        })

        HoverSwap(Items.Import)
        Items.ImportSweep = MakeSweep(Items.Import.Instance, 5)

        MakeText({
            Parent = Items.Import.Instance,
            Text = "Import",
            TextSize = 15,
            Size = UDim2.new(1, 0, 1, 0),
            Color = "Text",
            Align = Enum.TextXAlignment.Center,
            Z = 6
        })

        Items.ImportHit = MakeButton({
            Parent = Items.Import.Instance,
            Z = 7
        })

        Items.ListHolder = MakeFrame({
            Parent = Page.Instance,
            Pos = UDim2.fromOffset(0, 104),
            Size = UDim2.fromOffset(ColW, ContentH - 104),
            Z = 3
        })

        Items.List = Library:Create("ScrollingFrame", {
            Parent = Items.ListHolder.Instance,
            Name = "\0",
            BackgroundTransparency = 1,
            ScrollBarThickness = 0,
            ScrollBarImageTransparency = 1,
            Selectable = false,
            Active = true,
            Size = UDim2.new(1, 0, 1, 0),
            CanvasSize = UDim2.fromOffset(0, 0),
            ZIndex = 3,
            BorderSizePixel = 0
        })

        Library:Create("UIListLayout", {
            Parent = Items.List.Instance,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 8)
        })

        -- the info rows and the theme panel share the right column: the rows get tighter when the window is short
        local InfoPitch = math.clamp(math.floor((ContentH - 282) / 4) - 1, 24, 32)
        local InfoH = 76 + 4 * InfoPitch

        Items.InfoPanel = MakeFrame({
            Parent = Page.Instance,
            Pos = UDim2.fromOffset(Col2X, 0),
            Size = UDim2.fromOffset(ColW, InfoH),
            Color = "Section",
            Round = 10,
            Z = 3
        })

        MakeText({
            Parent = Items.InfoPanel.Instance,
            Text = "Config info",
            TextSize = 15,
            Pos = UDim2.fromOffset(14, 12),
            Size = UDim2.fromOffset(ColW - 28, 20),
            Color = "Text",
            Z = 4
        })

        local InfoRows = { }

        local function InfoRow(Index, Icon, Label)
            local Y = 44 + (Index - 1) * InfoPitch

            MakeImage({
                Parent = Items.InfoPanel.Instance,
                Icon = Icon,
                Pos = UDim2.fromOffset(14, Y + 3),
                Size = UDim2.fromOffset(14, 14),
                Color = "DimIcon",
                Z = 4
            })

            MakeText({
                Parent = Items.InfoPanel.Instance,
                Text = Label,
                TextSize = 15,
                Pos = UDim2.fromOffset(36, Y),
                Size = UDim2.fromOffset(ColW - 170, 20),
                Color = "DimText",
                Z = 4
            })

            local Value = MakeText({
                Parent = Items.InfoPanel.Instance,
                Text = "-",
                TextSize = 15,
                Anchor = Vector2.new(1, 0),
                Pos = UDim2.new(1, -14, 0, Y),
                Size = UDim2.fromOffset(150, 20),
                Color = "Text",
                Align = Enum.TextXAlignment.Right,
                Truncate = true,
                Z = 4
            })

            if Index < 5 then
                MakeFrame({
                    Parent = Items.InfoPanel.Instance,
                    Pos = UDim2.fromOffset(14, Y + InfoPitch - 5),
                    Size = UDim2.fromOffset(ColW - 28, 1),
                    Color = "Element",
                    Z = 4
                })
            end

            return Value
        end

        InfoRows.Version = InfoRow(1, "layers", "Config version")
        InfoRows.Compatible = InfoRow(2, "link", "Compatibility")
        InfoRows.Created = InfoRow(3, "clock", "Created")
        InfoRows.Creator = InfoRow(4, "user", "Creator")
        InfoRows.Elements = InfoRow(5, "box", "Saved flags")

        local function ShowInfo(Name)
            if not Name then
                for _, Value in InfoRows do
                    Value.Instance.Text = "-"
                end

                return
            end

            local Data = { }

            pcall(function()
                Data = HttpService:JSONDecode(readfile(ConfigPath(Name)))
            end)

            local Count = 0

            for Key in Data do
                if string.sub(Key, 1, 2) ~= "__" then
                    Count += 1
                end
            end

            local Same = Data.__version == Library.Version

            InfoRows.Version.Instance.Text = Data.__version or "Unknown"
            InfoRows.Compatible.Instance.Text = Same and "Compatible" or "Outdated"
            InfoRows.Created.Instance.Text = Data.__created or "Unknown"
            InfoRows.Creator.Instance.Text = Data.__creator or "Unknown"
            InfoRows.Elements.Instance.Text = tostring(Count) .. " flags"
        end

        Items.ThemePanel = MakeFrame({
            Parent = Page.Instance,
            Pos = UDim2.fromOffset(Col2X, InfoH + 12),
            Size = UDim2.fromOffset(ColW, 194),
            Color = "Section",
            Round = 10,
            Z = 3
        })

        MakeText({
            Parent = Items.ThemePanel.Instance,
            Text = "Theme",
            TextSize = 15,
            Pos = UDim2.fromOffset(14, 8),
            Size = UDim2.fromOffset(ColW - 28, 20),
            Color = "Text",
            Z = 4
        })

        local RefreshThemeUI

        -- a small dropdown with a color dot and a name, used for the presets and the accent color
        local function MakeMiniSelect(Pos, Anchor, Width, OnPick)
            local Mini = { }

            local Box = MakeFrame({
                Parent = Items.ThemePanel.Instance,
                Anchor = Anchor,
                Pos = Pos,
                Size = UDim2.fromOffset(Width, 26),
                Color = "Element",
                Round = 6,
                Clip = true,
                Z = 4
            })

            Mini.Dot = MakeDot(Box.Instance, Color3.new(1, 1, 1), 14, UDim2.new(0, 10, 0.5, 0), Vector2.new(0, 0.5), 5)

            Mini.Name = MakeText({
                Parent = Box.Instance,
                Text = "",
                TextSize = 14,
                Pos = UDim2.fromOffset(32, 0),
                Size = UDim2.new(1, -54, 1, 0),
                Color = "Text",
                Truncate = true,
                Z = 5
            })

            local Arrow = MakeImage({
                Parent = Box.Instance,
                Icon = "chevron-down",
                Anchor = Vector2.new(1, 0.5),
                Pos = UDim2.new(1, -8, 0.5, 0),
                Size = UDim2.fromOffset(12, 12),
                Color = "DimText",
                Z = 5
            })

            local Hit = MakeButton({
                Parent = Box.Instance,
                Z = 6
            })

            local Popup = MakeOptionPopup(function()
                return Box.Instance
            end)

            Popup.OnState = function(Open)
                Arrow:Tween({ Rotation = Open and 180 or 0 })
            end

            Popup.OnPick = function(Data)
                Popup:SetOpen(false)
                OnPick(Data.Name)
            end

            Hit:Connect("MouseButton1Down", function()
                Popup:SetOpen(not Popup.IsOpen)
            end)

            HoverSwap(Box)

            function Mini:Add(Name, Color)
                Popup:AddRow(Name, nil, Color)
            end

            function Mini:Show(Name, Color)
                Mini.Name.Instance.Text = Name
                Mini.Dot.Instance.BackgroundColor3 = Color

                for _, Data in Popup.Order do
                    Data:Set(Data.Name == Name, true)
                end
            end

            return Mini
        end

        MakeText({
            Parent = Items.ThemePanel.Instance,
            Text = "Presets",
            TextSize = 15,
            Pos = UDim2.fromOffset(14, 35),
            Size = UDim2.fromOffset(100, 20),
            Color = "DimText",
            Z = 4
        })

        local PresetSelect

        -- which preset the current theme is (its accent and background match), or "Custom"
        local function RefreshPresetLabel()
            local Name = "Custom"

            for _, Preset in Library.ThemePresets do
                if ColorsMatch(Preset.Accent, Library.Theme.Accent) and ColorsMatch(Preset.Background, Library.Theme.Background) then
                    Name = Preset.Name
                    break
                end
            end

            PresetSelect:Show(Name, Library.Theme.Accent)
        end

        PresetSelect = MakeMiniSelect(UDim2.new(1, -14, 0, 32), Vector2.new(1, 0), 150, function(Name)
            Library:SetTheme(Name)

            if RefreshThemeUI then
                RefreshThemeUI()
            end
        end)

        for _, Preset in Library.ThemePresets do
            PresetSelect:Add(Preset.Name, Preset.Swatch or Preset.Accent)
        end

        local ThemeCells = {
            { "Background", "Background" },
            { "Section", "Sections" },
            { "Element", "Elements" },
            { "Light", "Boxes" },
            { "Text", "Text" },
            { "DimText", "Dim text" }
        }

        local ThemeCellList = { }
        local CellW = math.floor((ColW - 42) / 2)

        for Index, Entry in ThemeCells do
            local Key = Entry[1]
            local CellX = 14 + ((Index - 1) % 2) * (CellW + 14)
            local CellY = 66 + math.floor((Index - 1) / 2) * 30

            MakeText({
                Parent = Items.ThemePanel.Instance,
                Text = Entry[2],
                TextSize = 15,
                Pos = UDim2.fromOffset(CellX, CellY),
                Size = UDim2.fromOffset(CellW - 28, 20),
                Color = "DimText",
                Truncate = true,
                Z = 4
            })

            local Swatch = MakeSwatch(Items.ThemePanel.Instance, 0, Library.Theme[Key], 4)

            Swatch.Halo.Instance.AnchorPoint = Vector2.new(0, 0)
            Swatch.Halo.Instance.Position = UDim2.fromOffset(CellX + CellW - 22, CellY - 1)

            local CellPicker = MakeColorPopup(function()
                return Swatch.Halo.Instance
            end, Entry[2], Library.Theme[Key], 0, function(Color)
                Swatch:SetColor(Color)
                Library:SetThemeColor(Key, Color)
            end)

            Swatch.Hit:Connect("MouseButton1Down", function()
                CellPicker:SetOpen(not CellPicker.IsOpen)
            end)

            table.insert(ThemeCellList, {
                Key = Key,
                Swatch = Swatch,
                Picker = CellPicker
            })
        end

        MakeText({
            Parent = Items.ThemePanel.Instance,
            Text = "Accent",
            TextSize = 15,
            Pos = UDim2.fromOffset(14, 160),
            Size = UDim2.fromOffset(ColW - 60, 20),
            Color = "DimText",
            Truncate = true,
            Z = 4
        })

        Items.Swatch = MakeSwatch(Items.ThemePanel.Instance, -14, Library.Theme.Accent, 4)
        Items.Swatch.Halo.Instance.AnchorPoint = Vector2.new(1, 0.5)
        Items.Swatch.Halo.Instance.Position = UDim2.new(1, -14, 0, 170)

        local AccentSelect
        local Picker

        local function RefreshAccentLabel()
            local Name = "Custom"

            for _, Entry in Library.AccentColors do
                if ColorsMatch(Entry.Color, Library.Theme.Accent) then
                    Name = Entry.Name
                    break
                end
            end

            AccentSelect:Show(Name, Library.Theme.Accent)
        end

        Picker = MakeColorPopup(function()
            return Items.Swatch.Halo.Instance
        end, "Accent", Library.Theme.Accent, 0, function(Color)
            Items.Swatch:SetColor(Color)
            Library:SetAccent(Color)
            RefreshAccentLabel()
        end)

        AccentSelect = MakeMiniSelect(UDim2.new(1, -52, 0, 170), Vector2.new(1, 0.5), 124, function(Name)
            for _, Entry in Library.AccentColors do
                if Entry.Name == Name then
                    Items.Swatch:SetColor(Entry.Color)
                    Picker:Set(Entry.Color, 0, true)
                    Library:SetAccent(Entry.Color)
                    RefreshAccentLabel()
                    break
                end
            end
        end)

        for _, Entry in Library.AccentColors do
            AccentSelect:Add(Entry.Name, Entry.Color)
        end

        RefreshAccentLabel()
        RefreshPresetLabel()

        Items.Swatch.Hit:Connect("MouseButton1Down", function()
            Picker:SetOpen(not Picker.IsOpen)
        end)

        RefreshThemeUI = function()
            Items.Swatch:SetColor(Library.Theme.Accent)
            Picker:Set(Library.Theme.Accent, 0, true)
            RefreshAccentLabel()
            RefreshPresetLabel()

            for _, Cell in ThemeCellList do
                Cell.Swatch:SetColor(Library.Theme[Cell.Key])
                Cell.Picker:Set(Library.Theme[Cell.Key], 0, true)
            end
        end

        table.insert(Library.ResetHooks, function()
            RefreshThemeUI()
        end)

        local RefreshList

        local function AddRow(Index, Name)
            local Slot = MakeFrame({
                Parent = Items.List.Instance,
                Size = UDim2.fromOffset(ColW, 44),
                Clip = true,
                Z = 4
            })

            Slot.Instance.LayoutOrder = Index

            local Row = MakeFrame({
                Parent = Slot.Instance,
                Size = UDim2.fromOffset(ColW, 44),
                Color = "Section",
                Round = 8,
                Z = 4
            })

            local Bar = MakeFrame({
                Parent = Row.Instance,
                Anchor = Vector2.new(0, 0.5),
                Pos = UDim2.new(0, 0, 0.5, 0),
                Size = UDim2.fromOffset(3, 0),
                Color = "Accent",
                Round = 4,
                Z = 6
            })

            local BarShadow = MakeAccentShadow(
                Bar.Instance,
                UDim2.fromOffset(3, 15),
                UDim.new(0, 10),
                0
            )

            if BarShadow then
                SetRest(BarShadow, "Transparency", 1)
            end

            local Label = MakeText({
                Parent = Row.Instance,
                Text = Name,
                TextSize = 15,
                Anchor = Vector2.new(0, 0.5),
                Pos = UDim2.new(0, 15, 0.5, 0),
                Size = UDim2.fromOffset(ColW - 130, 20),
                Color = "DimText",
                Truncate = true,
                Z = 5
            })

            local Data = {
                Name = Name,
                Slot = Slot,
                Row = Row
            }

            local function IconButton(Offset, Icon, Callback)
                local Image = MakeImage({
                    Parent = Row.Instance,
                    Icon = Icon,
                    Anchor = Vector2.new(1, 0.5),
                    Pos = UDim2.new(1, Offset, 0.5, 0),
                    Size = UDim2.fromOffset(15, 15),
                    Color = "DimText",
                    Z = 5
                })

                local Hit = MakeButton({
                    Parent = Row.Instance,
                    Anchor = Vector2.new(1, 0.5),
                    Pos = UDim2.new(1, Offset + 7, 0.5, 0),
                    Size = UDim2.fromOffset(28, 28),
                    Z = 6
                })

                Hit:OnHover(function()
                    Image:Tween({ ImageColor3 = Library.Theme.Text })
                end, function()
                    Image:Tween({ ImageColor3 = Library.Theme.DimText })
                end)

                Hit:Connect("MouseButton1Down", Callback)
            end

            IconButton(-66, "download", function()
                local Created

                pcall(function()
                    Created = HttpService:JSONDecode(readfile(ConfigPath(Name))).__created
                end)

                writefile(ConfigPath(Name), Library:GetConfig(Created))
                ShowInfo(Name)

                Library:Notification({
                    Name = "Config saved",
                    Description = "Current values were written into \"" .. Name .. "\".",
                    Icon = "download"
                })
            end)

            IconButton(-40, "share-2", function()
                if setclipboard then
                    pcall(function()
                        local Raw = readfile(ConfigPath(Name))
                        local Coded, Code = pcall(function()
                            return Library:EncodeShare(Raw)
                        end)

                        -- the share code (CODEXA-...) is what gets copied; plain JSON only if encoding failed
                        setclipboard(Coded and Code or Raw)
                    end)
                end

                Library:Notification({
                    Name = "Config copied",
                    Description = "\"" .. Name .. "\" was copied as a CODEXA code.",
                    Icon = "share-2"
                })
            end)

            local function RemoveConfig()
                if Data.Removing then return end
                Data.Removing = true

                if delfile and isfile and isfile(ConfigPath(Name)) then
                    delfile(ConfigPath(Name))
                end

                if Config.Selected == Name then
                    Config.Selected = nil
                    ShowInfo(nil)
                end

                local Index = table.find(Config.Rows, Data)
                if Index then table.remove(Config.Rows, Index) end

                local Sink = TweenInfo.new(0.28, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)

                Library:Tween({ Size = UDim2.fromOffset(ColW, 0) }, Sink, Slot.Instance)
                Row:FadeDescendants(false)

                Library:Notification({
                    Name = "Config deleted",
                    Description = "\"" .. Name .. "\" was removed.",
                    Icon = "trash-2"
                })

                task.delay(0.3, function()
                    Slot.Instance:Destroy()

                    local NewHeight = #Config.Rows * 52
                    Items.List.Instance.CanvasSize = UDim2.fromOffset(0, math.max(NewHeight - 8, 0))
                end)
            end

            IconButton(-14, "trash-2", function()
                if Data.Removing then return end

                Library:Dialog({
                    Title = "Delete config?",
                    Content = "\"" .. Name .. "\" will be removed for good. This cannot be undone.",
                    Icon = "trash-2",
                    ConfirmText = "Delete",
                    Danger = true,
                    OnConfirm = RemoveConfig
                })
            end)

            function Data:SetSelected(Active)
                local Key = Active and "Text" or "DimText"

                Label:ChangeItemTheme({ TextColor3 = Key })
                Label:Tween({ TextColor3 = Library.Theme[Key] })
                Library:Tween({ Size = UDim2.fromOffset(3, Active and 16 or 0) }, nil, Bar.Instance)

                if BarShadow then
                    Library:StampResting(BarShadow, "Transparency", Active and 0 or 1)
                    BarShadow.Transparency = Active and 0 or 1
                end
            end

            local Hit = MakeButton({
                Parent = Row.Instance,
                Size = UDim2.new(1, -96, 1, 0),
                Z = 5
            })

            Hit:Connect("MouseButton1Down", function()
                Config.Selected = Name

                for _, Other in Config.Rows do
                    Other:SetSelected(Other == Data)
                end

                ShowInfo(Name)
                Library:LoadConfigFile(Name)

                if RefreshThemeUI then
                    RefreshThemeUI()
                end

                Library:Notification({
                    Name = "Config loaded",
                    Description = "All values were restored from \"" .. Name .. "\".",
                    Icon = "check"
                })
            end)

            table.insert(Config.Rows, Data)
            return Data
        end

        RefreshList = function()
            for _, Data in Config.Rows do
                Data.Slot.Instance:Destroy()
            end

            Config.Rows = { }

            for Index, Name in Library:ListConfigs() do
                local Data = AddRow(Index, Name)
                Data:SetSelected(Name == Config.Selected)
            end

            local Height = #Config.Rows * 52
            Items.List.Instance.CanvasSize = UDim2.fromOffset(0, math.max(Height - 8, 0))
        end

        Items.CreateHit:Connect("MouseButton1Down", function()
            PlaySweep(Items.CreateSweep.Instance)

            local Name = string.gsub(Items.NameInput.Instance.Text, "[^%w _%-]", "")

            if Name == "" then
                Library:Notification({
                    Name = "Config name required",
                    Description = "Type a name into the box before creating.",
                    Icon = "triangle-alert"
                })

                return
            end

            if isfile and isfile(ConfigPath(Name)) then
                Library:Notification({
                    Name = "Name already used",
                    Description = "A config called \"" .. Name .. "\" already exists.",
                    Icon = "triangle-alert"
                })

                return
            end

            writefile(ConfigPath(Name), Library:GetConfig())
            Items.NameInput.Instance.Text = ""
            Config.Selected = Name
            RefreshList()
            ShowInfo(Name)

            Library:Notification({
                Name = "Config created",
                Description = "\"" .. Name .. "\" now holds your current values.",
                Icon = "plus"
            })
        end)

        Items.ImportHit:Connect("MouseButton1Down", function()
            PlaySweep(Items.ImportSweep.Instance)

            -- a share code is turned back into JSON first; plain JSON (older shares) still works as is
            local Pasted = Items.PasteInput.Instance.Text
            local Text = Library:DecodeShare(Pasted) or Pasted

            local Ok, Decoded = pcall(function()
                return HttpService:JSONDecode(Text)
            end)

            if not Ok or type(Decoded) ~= "table" or Decoded[1] ~= nil or next(Decoded) == nil then
                Library:Notification({
                    Name = "Invalid code",
                    Description = "Paste the whole CODEXA code copied with the share icon.",
                    Icon = "triangle-alert"
                })

                return
            end

            if not Library:LoadConfig(Text) then
                Library:Notification({
                    Name = "Import failed",
                    Description = "The pasted text could not be read as a config.",
                    Icon = "triangle-alert"
                })

                return
            end

            if RefreshThemeUI then
                RefreshThemeUI()
            end

            Items.PasteInput.Instance.Text = ""

            -- the import is also saved into the list, stored as the pasted JSON so creator and date stay the
            -- original ones. Name: the box above when filled, otherwise "Imported <creator>"; numbered if taken.
            local Name
            local Saved = false

            if writefile then
                local Base = string.gsub(Items.NameInput.Instance.Text, "[^%w _%-]", "")
                Base = string.match(Base, "^%s*(.-)%s*$")

                if Base == "" then
                    local Creator = ""

                    if type(Decoded.__creator) == "string" then
                        Creator = string.match(string.gsub(Decoded.__creator, "[^%w _%-]", ""), "^%s*(.-)%s*$")
                    end

                    Base = Creator ~= "" and ("Imported " .. Creator) or "Imported"
                end

                Base = string.sub(Base, 1, 30)
                Name = Base

                local Count = 1

                while isfile and Count < 1000 and isfile(ConfigPath(Name)) do
                    Count = Count + 1
                    Name = Base .. " " .. Count
                end

                if pcall(writefile, ConfigPath(Name), Text) then
                    Saved = true
                    Items.NameInput.Instance.Text = ""
                    Config.Selected = Name
                    RefreshList()
                    ShowInfo(Name)
                end
            end

            local Description = "All values from the pasted config were applied."

            if Saved then
                Description = "Applied and saved to the list as \"" .. Name .. "\"."
            end

            Library:Notification({
                Name = "Config imported",
                Description = Description,
                Icon = "check"
            })
        end)

        local Blocks = {
            { Frame = Items.CreateBox, Home = UDim2.fromOffset(0, 0) },
            { Frame = Items.ImportBox, Home = UDim2.fromOffset(0, 52) },
            { Frame = Items.ListHolder, Home = UDim2.fromOffset(0, 104) },
            { Frame = Items.InfoPanel, Home = UDim2.fromOffset(Col2X, 0) },
            { Frame = Items.ThemePanel, Home = UDim2.fromOffset(Col2X, InfoH + 12) }
        }

        local BlockSlide = 30
        local BlockStep = 0.06

        SubTab.PageIntro = function()
            Config.IntroToken += 1

            local Token = Config.IntroToken
            local Slide = TweenInfo.new(0.36, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

            for _, Block in Blocks do
                Block.Frame:CancelFade()
                Block.Frame.Instance.Visible = false
                Block.Frame.Instance.Position = Block.Home + UDim2.fromOffset(BlockSlide, 0)
            end

            for Index, Block in Blocks do
                task.delay((Index - 1) * BlockStep, function()
                    Block.Frame.Instance.Visible = true

                    if Config.IntroToken ~= Token then
                        Block.Frame.Instance.Position = Block.Home
                        return
                    end

                    Block.Frame:FadeDescendants(true)
                    Library:Tween({ Position = Block.Home }, Slide, Block.Frame.Instance)
                end)
            end
        end

        SubTab.PageOutro = function()
            Config.IntroToken += 1

            local Token = Config.IntroToken
            local Slide = TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.In)

            for Index, Block in Blocks do
                local Away = Block.Home + UDim2.fromOffset(-BlockSlide, 0)

                task.delay((Index - 1) * BlockStep, function()
                    if Config.IntroToken ~= Token then return end

                    Block.Frame:FadeDescendants(false)
                    Library:Tween({ Position = Away }, Slide, Block.Frame.Instance)
                end)
            end
        end

        function Config:Refresh()
            RefreshList()
        end

        RefreshList()
        ShowInfo(nil)

        return Config
    end

    Library.Watermark = function(Self, Params)
        Params = Params or { }

        if Library.WatermarkBar then
            return Library.WatermarkBar
        end

        local Icon = Params.Icon or (Self and Self.Icon) or Library.DefaultIcon
        local Items = { }
        local Order = 0

        local function TopY()
            return 14 + Library:GetSafeInsets().Top / Library:GetScreenScale()
        end

        Items.Bar = MakeFrame({
            Parent = Library.Holder.Instance,
            Anchor = Vector2.new(0.5, 0),
            Pos = UDim2.new(0.5, 0, 0, TopY()),
            Size = UDim2.fromOffset(0, 32),
            Color = "Section",
            Round = 8,
            Z = 60
        })

        Items.Bar.Instance.AutomaticSize = Enum.AutomaticSize.X

        Library:Create("UIPadding", {
            Parent = Items.Bar.Instance,
            PaddingLeft = UDim.new(0, 12),
            PaddingRight = UDim.new(0, 12)
        })

        Library:Create("UIListLayout", {
            Parent = Items.Bar.Instance,
            FillDirection = Enum.FillDirection.Horizontal,
            VerticalAlignment = Enum.VerticalAlignment.Center,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 10)
        })

        local function NextOrder()
            Order += 1
            return Order
        end

        Items.Icon = MakeImage({
            Parent = Items.Bar.Instance,
            Icon = Icon,
            Size = UDim2.fromOffset(20, 20),
            Raw = Color3.new(1, 1, 1),
            Fit = true,
            Z = 61
        })

        Items.Icon.Instance.LayoutOrder = NextOrder()

        local function Separator()
            local Sep = MakeFrame({
                Parent = Items.Bar.Instance,
                Size = UDim2.fromOffset(1, 14),
                Color = "Light",
                Z = 61
            })

            Sep.Instance.LayoutOrder = NextOrder()
        end

        local function Stat(Text)
            local Label = MakeText({
                Parent = Items.Bar.Instance,
                Text = Text,
                TextSize = 14,
                Size = UDim2.fromOffset(0, 16),
                Color = "DimText",
                Z = 61
            })

            Label.Instance.AutomaticSize = Enum.AutomaticSize.X
            Label.Instance.LayoutOrder = NextOrder()

            return Label
        end

        Separator()
        local GameStat = Stat("...")
        Separator()
        local FpsStat = Stat("0 fps")
        Separator()
        local PingStat = Stat("0 ms")
        Separator()
        local TimeStat = Stat(os.date("%I:%M %p"))

        Library:Thread(function()
            local Ok, Info = pcall(function()
                return MarketplaceService:GetProductInfo(game.PlaceId)
            end)

            GameStat.Instance.Text = (Ok and Info and Info.Name) or "Unknown"
        end)

        local Frames = 0

        Library:Connect(RunService.RenderStepped, function()
            Frames += 1
        end)

        Library:Thread(function()
            while task.wait(0.5) do
                if not Items.Bar.Instance.Parent then break end

                FpsStat.Instance.Text = tostring(Frames * 2) .. " fps"
                Frames = 0

                local Ping = 0

                pcall(function()
                    local Stat = StatsService.Network.ServerStatsItem["Data Ping"]
                    Ping = math.floor(Stat:GetValue())
                end)

                PingStat.Instance.Text = tostring(Ping) .. " ms"
                TimeStat.Instance.Text = os.date("%I:%M %p")
            end
        end)

        -- permanent at the top centre (never draggable, never hidden itself)
        local function Reposition()
            Items.Bar.Instance.AnchorPoint = Vector2.new(0.5, 0)
            Items.Bar.Instance.Position = UDim2.new(0.5, 0, 0, TopY())
        end

        local Camera = workspace.CurrentCamera

        if Camera then
            Library:Connect(Camera:GetPropertyChangedSignal("ViewportSize"), Reposition)
        end

        -- a tap hides EVERYTHING that can get in the way (window, tab pill, menu button) and a second
        -- tap brings it back exactly as it was (open window / collapsed pill / closed stays closed)
        Items.Bar.Instance.Active = true
        Library.PillHidden = false

        local Saved = { }

        local function TogglePill()
            Library.PillHidden = not Library.PillHidden

            for _, Window in Library.Windows do
                if Library.PillHidden then
                    if Window.IsOpen then
                        if Window.BodyHidden then
                            Saved[Window] = "pill"
                            Window:SetPill(false)
                        else
                            Saved[Window] = "open"
                            Window:SetOpen(false)
                        end
                    end

                    if Window.MobileToggle then
                        Window.MobileToggle:SetVisible(false)
                    end
                else
                    if Window.MobileToggle then
                        Window.MobileToggle:SetVisible(true)
                    end

                    local Was = Saved[Window]
                    Saved[Window] = nil

                    if Was == "open" then
                        Window:SetOpen(true)
                    elseif Was == "pill" then
                        Window:SetPill(true)
                    end
                end
            end

            Items.Icon.Instance.ImageColor3 = Library.PillHidden and Library.Theme.DimIcon or Color3.new(1, 1, 1)
        end

        local LastToggle = 0

        Library:Connect(Items.Bar.Instance.InputBegan, function(Input)
            local IsClick = Input.UserInputType == Enum.UserInputType.MouseButton1
            local IsTouch = Input.UserInputType == Enum.UserInputType.Touch

            if not IsClick and not IsTouch then return end

            local Start = Vector2.new(Input.Position.X, Input.Position.Y)

            local Watch
            Watch = Input.Changed:Connect(function()
                if Input.UserInputState ~= Enum.UserInputState.End then return end

                Watch:Disconnect()

                local Now = os.clock()
                local End = Vector2.new(Input.Position.X, Input.Position.Y)

                if (End - Start).Magnitude > 12 then return end
                if Now - LastToggle < 0.25 then return end

                LastToggle = Now
                TogglePill()
            end)
        end)

        Library.WatermarkBar = Items.Bar

        local Watermark = { Instance = Items.Bar.Instance }

        function Watermark:SetIcon(NewIcon)
            ApplyIcon(Items.Icon.Instance, NewIcon)
        end

        function Watermark:SetName()
        end

        function Watermark:SetVisible(Bool)
            Items.Bar:FadeDescendants(Bool)
        end

        return Watermark
    end

    -- share codes: a config is shared as "CODEXA-" followed by its JSON, compressed (LZW with growing code
    -- width) and written as base64url. LoadConfig accepts a code as well as plain JSON.
    do
        local Prefix = "CODEXA-"
        local Alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
        local MaxEntries = 4096

        local CharToValue = { }
        local ValueToChar = { }

        for Index = 1, #Alphabet do
            local Char = string.sub(Alphabet, Index, Index)
            CharToValue[Char] = Index - 1
            ValueToChar[Index - 1] = Char
        end

        -- bits used by the code at Index (0 based): enough for the largest code that can exist at that point
        local function WidthAt(Index)
            local Largest = math.min(255 + Index, MaxEntries - 1)
            local Width = 8

            while Largest >= 2 ^ Width do
                Width = Width + 1
            end

            return Width
        end

        local function Compress(Input)
            local Dict = { }

            for Byte = 0, 255 do
                Dict[string.char(Byte)] = Byte
            end

            local Next = 256
            local Codes = { }
            local Current = ""

            for Index = 1, #Input do
                local Char = string.sub(Input, Index, Index)
                local Combined = Current .. Char

                if Dict[Combined] then
                    Current = Combined
                else
                    table.insert(Codes, Dict[Current])

                    if Next < MaxEntries then
                        Dict[Combined] = Next
                        Next = Next + 1
                    end

                    Current = Char
                end
            end

            if Current ~= "" then
                table.insert(Codes, Dict[Current])
            end

            return Codes
        end

        local function Decompress(Codes)
            if #Codes == 0 then return "" end

            local Dict = { }

            for Byte = 0, 255 do
                Dict[Byte] = string.char(Byte)
            end

            local Next = 256
            local Previous = Dict[Codes[1]]

            if not Previous then return nil end

            local Out = { Previous }

            for Index = 2, #Codes do
                local Code = Codes[Index]
                local Entry = Dict[Code]

                if not Entry then
                    if Code ~= Next then return nil end
                    Entry = Previous .. string.sub(Previous, 1, 1)
                end

                table.insert(Out, Entry)

                if Next < MaxEntries then
                    Dict[Next] = Previous .. string.sub(Entry, 1, 1)
                    Next = Next + 1
                end

                Previous = Entry
            end

            return table.concat(Out)
        end

        local function Pack(Codes)
            local Out = { }
            local Acc = 0
            local Bits = 0

            for Position = 1, #Codes do
                local Width = WidthAt(Position - 1)

                Acc = Acc * 2 ^ Width + Codes[Position]
                Bits = Bits + Width

                while Bits >= 6 do
                    local Shift = 2 ^ (Bits - 6)
                    local Value = math.floor(Acc / Shift)

                    Acc = Acc - Value * Shift
                    Bits = Bits - 6
                    table.insert(Out, ValueToChar[Value])
                end
            end

            if Bits > 0 then
                table.insert(Out, ValueToChar[Acc * 2 ^ (6 - Bits)])
            end

            return table.concat(Out)
        end

        local function Unpack(Text)
            local Codes = { }
            local Acc = 0
            local Bits = 0
            local Width = WidthAt(0)

            for Index = 1, #Text do
                local Value = CharToValue[string.sub(Text, Index, Index)]

                if not Value then return nil end

                Acc = Acc * 64 + Value
                Bits = Bits + 6

                while Bits >= Width do
                    local Shift = 2 ^ (Bits - Width)
                    local Code = math.floor(Acc / Shift)

                    Acc = Acc - Code * Shift
                    Bits = Bits - Width
                    table.insert(Codes, Code)
                    Width = WidthAt(#Codes)
                end
            end

            return Codes
        end

        Library.EncodeShare = function(Self, Json)
            return Prefix .. Pack(Compress(Json))
        end

        -- returns the JSON text inside a code, or nil when the text is not a (valid) code
        Library.DecodeShare = function(Self, Code)
            if type(Code) ~= "string" then return nil end

            local Clean = string.gsub(Code, "%s", "")

            if string.upper(string.sub(Clean, 1, #Prefix)) ~= Prefix then return nil end

            local Ok, Result = pcall(function()
                local Codes = Unpack(string.sub(Clean, #Prefix + 1))
                return Codes and Decompress(Codes)
            end)

            if Ok and type(Result) == "string" then
                return Result
            end

            return nil
        end
    end

    Library.GetConfig = function(Self, Created)
        local Config = { }

        for Index, Value in Library.Flags do
            if typeof(Value) == "Color3" then
                Config[Index] = { __color = Value:ToHex() }
            else
                Config[Index] = Value
            end
        end

        local ThemeColors = { }

        for _, Key in Library.ThemeKeys do
            ThemeColors[Key] = Library.Theme[Key]:ToHex()
        end

        Config.__accent = Library.Theme.Accent:ToHex()
        Config.__theme = ThemeColors
        Config.__created = Created or os.date("%d.%m.%Y %H:%M")
        Config.__version = Library.Version
        Config.__creator = LocalPlayer.DisplayName

        return HttpService:JSONEncode(Config)
    end

    Library.LoadConfig = function(Self, Config)
        -- accepts a share code (CODEXA-...) as well as plain JSON
        Config = Library:DecodeShare(Config) or Config

        local Ok, Decoded = pcall(function()
            return HttpService:JSONDecode(Config)
        end)

        if not Ok or type(Decoded) ~= "table" then return false end

        Library.Silent = true

        for Index, Value in Decoded do
            local SetFunction = Library.SetFlags[Index]
            if not SetFunction then continue end

            if type(Value) == "table" and Value.__color then
                SetFunction(Color3.fromHex(Value.__color), Value.__alpha)
            else
                SetFunction(Value)
            end
        end

        if type(Decoded.__theme) == "table" then
            for Key, Hex in Decoded.__theme do
                local OkColor, Color = pcall(Color3.fromHex, Hex)
                if OkColor then Library.Theme[Key] = Color end
            end

            DeriveTheme()
            Library.ThemeDirty = true
        end

        if type(Decoded.__accent) == "string" then
            local OkColor, Color = pcall(Color3.fromHex, Decoded.__accent)
            if OkColor then Library:SetAccent(Color) end
        end

        Library.Silent = false
        return true
    end

    Library.SaveConfigFile = function(Self, Name)
        if not writefile then return false end

        writefile(Library.ConfigFolder .. "/" .. Name .. ".json", Library:GetConfig())
        return true
    end

    Library.LoadConfigFile = function(Self, Name)
        if not isfile then return false end

        local Path = Library.ConfigFolder .. "/" .. Name .. ".json"
        if not isfile(Path) then return false end

        return Library:LoadConfig(readfile(Path))
    end

    Library.ListConfigs = function(Self)
        local Result = { }

        if not listfiles then return Result end

        for _, File in listfiles(Library.ConfigFolder) do
            if string.sub(File, -5) ~= ".json" then continue end

            local Name = string.match(File, "([^/\\]+)%.json$")
            if Name then table.insert(Result, Name) end
        end

        return Result
    end

    Library:Connect(RunService.Heartbeat, function(Delta)
        if Library.ThemeDirty then
            Library.ThemeDirty = false
            Library:ApplyThemeInstant()
        end

        if not Library.PreloadDirty then return end

        Library.PreloadClock += Delta or 0

        if Library.PreloadClock >= 0.35 then
            Library.PreloadDirty = false
            Library.PreloadClock = 0
            Library:PreloadAll()
        end
    end)

    -- AutoSave ----------------------------------------------------------------------------------
    -- Everything that is stored in Library.Flags (toggles, sliders, dropdowns, keybinds, colors, text),
    -- plus the theme, accent, UI scale and menu key, is written to codexa/AutoSave.json a moment after
    -- it changes and restored the next time the library loads. No notifications, no buttons.
    --
    --   getgenv().CodexaAutoSave = false          -- before loading: turn the whole feature off
    --   getgenv().CodexaAutoSaveName = "MyScript" -- before loading: separate file per script (AutoSave_MyScript.json)
    --   Library.AutoLoading                       -- true while the saved values are being applied, so a callback can
    --                                                tell "restored" apart from "just created"
    do
        local AutoName = getgenv and getgenv().CodexaAutoSaveName
        local AutoPath = Library.Directory .. "/AutoSave"
            .. ((type(AutoName) == "string" and AutoName ~= "") and ("_" .. string.gsub(AutoName, "[^%w_%-]", "")) or "")
            .. ".json"

        local CanFiles = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"

        Library.AutoSaveEnabled = CanFiles and not (getgenv and getgenv().CodexaAutoSave == false)
        Library.AutoSavePath = AutoPath
        Library.AutoLoading = false
        Library.AutoAccentLoaded = false
        Library.Unloaded = false

        local AutoData = { }
        local Registered = { }
        local Pending = { }
        local ApplyToken = 0
        local LastJson = nil

        -- what every control held when it was created: Library:ResetSettings() puts these back
        local Defaults = { }
        local DefaultMenuKey = Library.MenuKeybind

        local function DeepCopy(Value)
            if type(Value) ~= "table" then return Value end

            local Copy = { }

            for Key, Inner in Value do
                Copy[Key] = DeepCopy(Inner)
            end

            return Copy
        end

        local function CaptureDefault(Flag)
            if type(Flag) ~= "string" or string.sub(Flag, 1, 2) == "__" then return end
            if Defaults[Flag] ~= nil then return end

            local Current = Library.Flags[Flag]

            if Current ~= nil then
                Defaults[Flag] = DeepCopy(Current)
                return
            end

            -- a keybind on a toggle only fills its flag a moment after registering; the next step is still
            -- earlier than the 0.15 s restore, so what is read then is the real default
            task.defer(function()
                if Defaults[Flag] ~= nil or Pending[Flag] then return end

                if Library.Flags[Flag] ~= nil then
                    Defaults[Flag] = DeepCopy(Library.Flags[Flag])
                end
            end)
        end

        -- read what the previous session left behind ----------------------------------------------
        if Library.AutoSaveEnabled then
            local Ok, Decoded = pcall(function()
                if not isfile(AutoPath) then return nil end

                return HttpService:JSONDecode(readfile(AutoPath))
            end)

            if Ok and type(Decoded) == "table" then
                AutoData = Decoded
            end
        end

        -- theme, accent, scale and menu key are applied right now, before any window exists, so the
        -- menu opens already looking the way it was left (no flash of the default colors) ----------
        if Library.AutoSaveEnabled then
            local Themed = false

            if type(AutoData.__theme) == "table" then
                for Key, Hex in AutoData.__theme do
                    if table.find(Library.ThemeKeys, Key) then
                        local OkColor, Color = pcall(Color3.fromHex, Hex)

                        if OkColor then
                            Library.Theme[Key] = Color
                            Themed = true
                        end
                    end
                end
            end

            if type(AutoData.__accent) == "string" then
                local OkColor, Color = pcall(Color3.fromHex, AutoData.__accent)

                if OkColor then
                    Library.Theme.Accent = Color
                    Library.AutoAccentLoaded = true
                    Themed = true
                end
            end

            if Themed then
                DeriveTheme()
                Library.ThemeDirty = true
            end

            if AutoData.__reducemotion == true then
                Library:SetReduceMotion(true)
            end

            if tonumber(AutoData.__scale) then
                pcall(function()
                    Library:SetUIScale(math.clamp(tonumber(AutoData.__scale), 0.5, 1.5))
                end)
            end

            if type(AutoData.__menukey) == "string" then
                local OkKey, Key = pcall(function()
                    return Enum.KeyCode[AutoData.__menukey]
                end)

                if OkKey and Key then
                    Library.MenuKeybind = Key
                end
            end

            -- window positions are applied when each window is created
            if type(AutoData.__winpos) == "table" then
                Library.AutoWindowPos = AutoData.__winpos
            end
        end

        -- saving --------------------------------------------------------------------------------
        -- where each window sits, as a share of the free screen space (0 = left / top edge, 1 = right / bottom edge)
        local function CapturePositions()
            if IsMobile then return nil end

            local Out = nil
            local Viewport = workspace.CurrentCamera.ViewportSize
            local PScale = Library:GetScreenScale()

            for Index, Window in Library.Windows do
                local Root = Window.Items and Window.Items.Root

                if not Root or not Root.Instance.Parent then continue end
                -- while the body is folded into the pill, or while the intro slide plays, the root frame is not at its resting spot
                if Window.BodyHidden or os.clock() < (Window.IntroUntil or 0) then continue end

                local Pos = Root.Instance.Position
                local Size = Root.Instance.Size
                local FreeX = Viewport.X / PScale - Size.X.Offset
                local FreeY = Viewport.Y / PScale - Size.Y.Offset

                if FreeX <= 0 or FreeY <= 0 then continue end

                Out = Out or { }
                Out[tostring(Index)] = {
                    x = math.clamp(Library:Round(Pos.X.Offset / FreeX, 0.0001), 0, 1),
                    y = math.clamp(Library:Round(Pos.Y.Offset / FreeY, 0.0001), 0, 1)
                }
            end

            return Out
        end

        local function Snapshot()
            local Data = { }

            -- start from what is already stored, so values of controls this script did not create
            -- this time (another feature, another game) are kept instead of being wiped
            for Key, Value in AutoData do
                Data[Key] = Value
            end

            for Flag, Value in Library.Flags do
                -- a control that has just been created still holds its default; the stored value is
                -- kept until it has been restored into it
                if Pending[Flag] then continue end

                if typeof(Value) == "Color3" then
                    Data[Flag] = { __color = Value:ToHex() }
                else
                    Data[Flag] = Value
                end
            end

            local ThemeColors = { }

            for _, Key in Library.ThemeKeys do
                ThemeColors[Key] = Library.Theme[Key]:ToHex()
            end

            Data.__accent = Library.Theme.Accent:ToHex()
            Data.__theme = ThemeColors
            Data.__scale = Library.UserScale
            Data.__reducemotion = Library.ReduceMotion
            Data.__menukey = Library.MenuKeybind and Library.MenuKeybind.Name or nil
            Data.__version = Library.Version

            local Positions = CapturePositions()

            if Positions then
                local Merged = { }

                if type(Data.__winpos) == "table" then
                    for Key, Value in Data.__winpos do
                        Merged[Key] = Value
                    end
                end

                for Key, Value in Positions do
                    Merged[Key] = Value
                end

                Data.__winpos = Merged
            end

            return Data
        end

        Library.AutoSaveNow = function(Self)
            if not Library.AutoSaveEnabled then return false end

            local Data = Snapshot()

            local Ok, Json = pcall(function()
                return HttpService:JSONEncode(Data)
            end)

            if not Ok or Json == LastJson then return false end

            if pcall(writefile, AutoPath, Json) then
                LastJson = Json
                AutoData = Data
                return true
            end

            return false
        end

        -- restoring -----------------------------------------------------------------------------
        local function SameValue(A, B)
            if A == B then return true end

            if type(A) == "table" and type(B) == "table" then
                local Ok, Result = pcall(function()
                    return HttpService:JSONEncode(A) == HttpService:JSONEncode(B)
                end)

                return Ok and Result
            end

            return false
        end

        local function ApplyPending()
            if Library.Unloaded then return end

            local List = { }

            for Flag in Pending do
                table.insert(List, Flag)
            end

            Library.Silent = true
            Library.AutoLoading = true

            for _, Flag in List do
                local SetFunction = Registered[Flag]
                local Value = AutoData[Flag]

                if SetFunction and Value ~= nil and not SameValue(Library.Flags[Flag], Value) then
                    pcall(function()
                        if type(Value) == "table" and Value.__color then
                            SetFunction(Color3.fromHex(Value.__color), Value.__alpha)
                        else
                            SetFunction(Value)
                        end
                    end)
                end

                Pending[Flag] = nil
            end

            Library.AutoLoading = false
            Library.Silent = false
        end

        -- Library:ResetSettings() puts every control with a Flag back to the value it was created with, plus the theme,
        -- accent, UI scale, menu key and window position. The reset is written to the AutoSave file right away.
        Library.ResetSettings = function(Self)
            if Library.Unloaded then return false end

            Library:CloseAllPopups()

            Library.Silent = true
            Library.AutoLoading = true

            local List = { }

            for Flag in Defaults do
                table.insert(List, Flag)
            end

            for _, Flag in List do
                local SetFunction = Registered[Flag]
                local Value = Defaults[Flag]

                Pending[Flag] = nil

                if type(SetFunction) == "function" and Value ~= nil and not SameValue(Library.Flags[Flag], Value) then
                    pcall(function()
                        local Fresh = DeepCopy(Value)

                        if type(Fresh) == "table" and Fresh.__color then
                            SetFunction(Color3.fromHex(Fresh.__color), Fresh.__alpha)
                        else
                            SetFunction(Fresh)
                        end
                    end)
                end
            end

            pcall(function()
                Library:SetTheme("Default")

                if Library.ScriptAccent then
                    Library:SetAccent(Library.ScriptAccent)
                end

                Library.MenuKeybind = DefaultMenuKey
                Library:SetReduceMotion(false)
                Library:SetUIScale(1)
            end)

            for _, Window in Library.Windows do
                if Window.Center then
                    pcall(Window.Center, Window)
                end
            end

            for _, Hook in Library.ResetHooks do
                pcall(Hook)
            end

            Library.AutoLoading = false
            Library.Silent = false

            pcall(Library.AutoSaveNow, Library)

            Library:Notification({
                Name = "Settings reset",
                Description = "Everything is back to its default.",
                Icon = "check",
                Duration = 3
            })

            return true
        end

        -- every control registers a setter under its Flag when it is built; that is the moment to
        -- restore its saved value. The restore waits a beat so the whole script has finished
        -- building (callbacks that look at other controls then find them in place) ---------------
        for Flag, Function in Library.SetFlags do
            Registered[Flag] = Function
            CaptureDefault(Flag)
        end

        Library.SetFlags = setmetatable({ }, {
            __index = Registered,
            __newindex = function(_, Flag, Function)
                Registered[Flag] = Function

                if type(Function) == "function" then
                    CaptureDefault(Flag)
                end

                if not Library.AutoSaveEnabled then return end
                if type(Function) ~= "function" then return end
                if type(Flag) ~= "string" or string.sub(Flag, 1, 2) == "__" then return end
                if AutoData[Flag] == nil then return end

                Pending[Flag] = true
                ApplyToken += 1

                local Token = ApplyToken

                task.delay(0.15, function()
                    if Token ~= ApplyToken then return end

                    ApplyPending()
                end)
            end
        })

        if Library.AutoSaveEnabled then
            Library:Thread(function()
                while task.wait(1) do
                    if Library.Unloaded then break end

                    pcall(Library.AutoSaveNow, Library)
                end
            end)
        end
    end

    -- Plans and locks ---------------------------------------------------------------------------------------------------------
    -- The key's plan comes from Info.Plan / Info.Tier / Info.Note (Keys = { Key = "...", Note = "Pro" }, or what a key service sends).
    -- Codexa:KeySystem({ Plans = { "Free", "Pro", "Lifetime" } }) sets the order, lowest first: a higher plan includes the lower ones.
    -- Any control can ask for a plan:  Section:Toggle({ Name = "Fly", Plan = "Pro" })
    -- Below that plan the control is dimmed with a lock and a badge, tapping it explains why, and its callback never runs.
    -- This is a clear message for the player, not protection: whatever is inside the script can be read. Load the premium code
    -- only after Codexa:HasPlan("Pro") (or from your server) when it must really stay private.
    Library.Plans = { "Free", "Pro", "Premium" }
    Library.Plan = nil

    Library.HasPlan = function(Self, Required)
        if Required == nil or Required == false then return true end

        local Order = { }

        for Index, Name in Library.Plans do
            Order[string.lower(tostring(Name))] = Index
        end

        local Want = Order[string.lower(tostring(Required))]
        local Have = Library.Plan ~= nil and (Order[string.lower(tostring(Library.Plan))] or 0) or 1

        if not Want then
            return string.lower(tostring(Library.Plan or "")) == string.lower(tostring(Required))
        end

        return Have >= Want
    end

    local PlanColor = Color3.fromRGB(255, 196, 64)

    local function LockRows(Section, FirstRow, Need)
        local Window = Section.SubTab and Section.SubTab.Window

        for Index = FirstRow, #Section.Rows do
            local Data = Section.Rows[Index]
            local Parent = Data and Data.Frame and Data.Frame.Instance

            if Parent then
                MakeFrame({
                    Parent = Parent,
                    Size = UDim2.new(1, 0, 1, 0),
                    Raw = Color3.fromRGB(8, 9, 12),
                    Alpha = 0.5,
                    Z = 29
                })

                MakeImage({
                    Parent = Parent,
                    Icon = "lock",
                    Anchor = Vector2.new(1, 0.5),
                    Pos = UDim2.new(1, -14, 0.5, 0),
                    Size = UDim2.fromOffset(15, 15),
                    Raw = PlanColor,
                    Z = 31
                })

                local Tag = ResolveTag({ Text = tostring(Need), Color = PlanColor })
                local _, TagW = MakeTag(Parent, Tag, 31, UDim2.new(1, -36, 0.5, 0), Vector2.new(1, 0.5))

                local Cover = MakeButton({
                    Parent = Parent,
                    Z = 32
                })

                Cover:Connect("MouseButton1Down", function()
                    local Text = "This needs the " .. tostring(Need) .. " plan."
                        .. (Library.Plan and (" Your plan: " .. tostring(Library.Plan) .. ".") or "")

                    if Window and Window.Notice and Window.IsOpen then
                        Window:Notice({
                            Level = "warning",
                            Title = tostring(Need) .. " feature",
                            Text = Text,
                            Icon = "lock",
                            Key = "lock:" .. tostring(Need),
                            Duration = 5
                        })
                    else
                        Library:Notification({ Name = tostring(Need) .. " feature", Description = Text, Icon = "lock", Duration = 4 })
                    end
                end)
            end
        end
    end

    for _, Name in { "Toggle", "Button", "Slider", "RangeSlider", "Dropdown", "Textbox", "Keybind", "Colorpicker", "Label" } do
        local Original = Library[Name]

        if type(Original) == "function" then
            Library[Name] = function(Self, Params)
                local Need = type(Params) == "table" and (Params.Plan or Params.Lock) or nil

                if Need == nil or Need == false then
                    return Original(Self, Params)
                end

                local Own = { }

                for Key, Value in pairs(Params) do
                    Own[Key] = Value
                end

                local Allowed = Library:HasPlan(Need)

                if Name == "Toggle" and Own.Tag == nil then
                    Own.Tag = { Text = tostring(Need), Color = PlanColor }
                end

                if not Allowed then
                    -- locked: nothing is remembered, nothing runs (the shown default stays, a toggle starts off)
                    Own.Flag = nil
                    Own.Callback = function() end

                    if Name == "Toggle" then
                        Own.Default = false
                    end
                end

                local FirstRow = type(Self.Rows) == "table" and #Self.Rows + 1 or nil
                local Element = Original(Self, Own)

                if not Allowed and FirstRow then
                    LockRows(Self, FirstRow, Need)
                end

                return Element
            end
        end
    end

    -- Update check ------------------------------------------------------------------------------------------------------------
    -- Codexa:CheckUpdate({ Version = "1.4", Url = "https://raw.githubusercontent.com/you/repo/main/version.txt" })
    --   Url answers plain text ("1.5") or JSON { "version": "1.5", "notes": "...", "message": "..." }.
    --   A newer version shows a banner in the window (or a notification when the menu is closed). Callback(Latest, Notes) runs too.
    local function VersionParts(Text)
        local Parts = { }

        for Number in string.gmatch(tostring(Text), "%d+") do
            table.insert(Parts, tonumber(Number))
        end

        return Parts
    end

    local function VersionNewer(Latest, Current)
        local A, B = VersionParts(Latest), VersionParts(Current)

        for Index = 1, math.max(#A, #B) do
            local Left, Right = A[Index] or 0, B[Index] or 0

            if Left ~= Right then
                return Left > Right
            end
        end

        return false
    end

    Library.VersionNewer = function(Self, Latest, Current)
        return VersionNewer(Latest, Current)
    end

    Library.CheckUpdate = function(Self, Params)
        Params = Params or { }

        task.spawn(function()
            local Body

            if type(Params.Fetch) == "function" then
                local Ok, Result = pcall(Params.Fetch)
                Body = Ok and Result or nil
            elseif type(Params.Url) == "string" then
                local Ok, Result = pcall(function()
                    return game:HttpGet(Params.Url)
                end)

                Body = Ok and Result or nil
            end

            if type(Body) ~= "string" or Body == "" or string.sub(Body, 1, 1) == "<" then return end

            local Latest, Notes, Message

            local DecodeOk, Data = pcall(function()
                return HttpService:JSONDecode(Body)
            end)

            if DecodeOk and type(Data) == "table" then
                Latest = Data.version or Data.Version
                Notes = Data.notes or Data.changelog
                Message = Data.message
            else
                Latest = string.match(Body, "%d+[%.%d]*")
            end

            if not Latest or not VersionNewer(Latest, Params.Version or Library.Version) then return end

            Library.UpdateAvailable = { Version = tostring(Latest), Notes = Notes }

            if type(Params.Callback) == "function" then
                Library:SafeCall(Params.Callback, tostring(Latest), Notes)
            end

            if Params.Notice == false then return end

            local Text = Message
                or ("Version " .. tostring(Latest) .. " is out, you have " .. tostring(Params.Version or Library.Version)
                    .. ". Run the script again to update.")

            -- wait for the window to exist (this can be called before Codexa:Window)
            for _ = 1, 60 do
                if Library.Windows[1] or Library.Unloaded then break end
                task.wait(0.5)
            end

            local Window = Library.Windows[1]
            local Payload = {
                Level = "info",
                Title = Params.Title or "Update available",
                Text = Text,
                Icon = "download",
                Key = "update",
                Duration = 12
            }

            if Window and Window.Notice and Window.IsOpen and not Window.BodyHidden then
                Window:Notice(Payload)
            else
                Library:Notification({ Name = Payload.Title, Description = Text, Icon = "download", Duration = 8 })
            end
        end)
    end

    getgenv().codexa = Library
end

return Library
