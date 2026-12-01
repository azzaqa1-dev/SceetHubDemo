local FALLBACK_URL = "https://pastebin.com/raw/cL9hjU2E"
local success, errorMessage = pcall(function()
    local expectedKey = "SECURE_" .. "SCEET_" .. "KEY_" .. "2026"
    if _G.SCEEThub_Auth ~= expectedKey then
        game.Players.LocalPlayer:Kick("\n[SCEEThub] Ошибка авторизации!\nЗапускайте скрипт только через официальный Loader.")
        return
    end
    _G.SCEEThub_Auth = nil 
    
    -- ===== Services =====
    local Players           = game:GetService("Players")
    local UserInputService  = game:GetService("UserInputService")
    local TweenService      = game:GetService("TweenService")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local Lighting          = game:GetService("Lighting")
    local RunService        = game:GetService("RunService")
    local Workspace         = game:GetService("Workspace")
    local VirtualInputManager = game:GetService("VirtualInputManager")
    local HttpService       = game:GetService("HttpService")
    local SoundService      = game:GetService("SoundService")
    local Debris            = game:GetService("Debris")

    local player    = Players.LocalPlayer
    local parentGui = (gethui and gethui()) or player:WaitForChild("PlayerGui")

    -- 0. STATE GUARDS & MARKER
    local _closed      = false
    local _connections = {}
    local ApplyTheme   

    local MARKER_ATTR = "SCEEThub"
    local MARKER_VAL  = "v14.3"
    local OLD_GUI_NAMES = { SCEEThub = true, SkeetLoading = true }
    local OLD_FX_NAMES  = { MenuBlur = true, CSGO_ColorCorrection = true, CSGO_Bloom = true, CustomBloom = true }

    local function tag(inst)
        if inst then pcall(function() inst:SetAttribute(MARKER_ATTR, MARKER_VAL) end) end
        return inst
    end

    local function isOurs(inst)
        local ok, val = pcall(function() return inst:GetAttribute(MARKER_ATTR) end)
        return ok and val == MARKER_VAL
    end

    local function randName()
        return string.format("%04x%04x", math.random(0, 0xFFFF), math.random(0, 0xFFFF))
    end

    local function CleanOldGuis()
        local targets, seen = {}, {}
        local function addTarget(t)
            if t and not seen[t] then seen[t] = true; table.insert(targets, t) end
        end
        addTarget(parentGui)
        pcall(function() addTarget(player:FindFirstChild("PlayerGui")) end)
        if gethui then pcall(function() addTarget(gethui()) end) end
        pcall(function() addTarget(game:GetService("CoreGui")) end)

        for _, gui in ipairs(targets) do
            for _, obj in ipairs(gui:GetChildren()) do
                if isOurs(obj) or OLD_GUI_NAMES[obj.Name] then
                    pcall(function() obj:Destroy() end)
                end
            end
        end

        for _, fx in ipairs(Lighting:GetChildren()) do
            if isOurs(fx) or OLD_FX_NAMES[fx.Name] then
                pcall(function() fx:Destroy() end)
            end
        end
    end
    CleanOldGuis()

    -- ===== Theme =====
    local Theme = {
        Background = Color3.fromRGB(12, 12, 14),
        Sidebar    = Color3.fromRGB(35, 35, 40),
        Panel      = Color3.fromRGB(25, 25, 28),
        PanelHover = Color3.fromRGB(45, 45, 50),
        Border     = Color3.fromRGB(60, 60, 65),
        Text       = Color3.fromRGB(240, 240, 240),
        TextDim    = Color3.fromRGB(180, 180, 185),
        Accent     = Color3.fromRGB(255, 75, 75),
    }
    local GradientColors = ColorSequence.new({
        ColorSequenceKeypoint.new(0.00, Theme.Accent),
        ColorSequenceKeypoint.new(0.50, Color3.fromRGB(255, 150, 50)),
        ColorSequenceKeypoint.new(1.00, Theme.Accent)
    })

    -- ===== State =====
    local state = {
        handChams = false, handMat = Enum.Material.Neon, handTrans = 0, handColor = Theme.Accent,
        selfChams = false, selfTrans = 0.5, selfColor = Theme.Accent, selfGlow = false,
        viewmodelFov = 70, espEnabled = false, espBox = true, espName = true, espHealth = true, espTracer = true, espDistance = true, espSkeleton = true, espGlow = false,
        espWeapon = false, espArmor = false, espHeadDot = false, espMaxDist = 1500, espTextSize = 14,
        espColor = Color3.fromRGB(255, 75, 75), playerChams = false, zombieChams = false, chamsColor = Color3.fromRGB(255, 75, 75), chamsTrans = 0.5,
        fovEnabled = false, fov = 70, thirdperson = false, tpDist = 10, purpleVision = false, brightness = 2, globalShadows = true,
        envBloom = false, bloomIntensity = 1, envCC = false, ccBrightness = 0,
        rageEnabled = false, rageFov = 150, rageSmooth = 0, ragePart = "Head", rageAutoFire = false, ragePrediction = 0.1, hitChance = 100,
        silentAim = false, legitEnabled = false, legitFov = 50, legitSmooth = 5, teamCheck = true, wallCheck = false, ignoreDead = true, rageAutoWall = false,
        noclip = false, speedEnabled = false, speedValue = 50, bhop = false, infJump = false,
        clickEnabled = false, rebirthEnabled = false, autoE = false, antiAfk = false, antiFling = false,
        uiAccent = Theme.Accent, uiBg = "", activePlugins = {}, hudScale = 1, hudOpacity = 1, blurIntensity = 20,
        showFps = false, showPing = false, showWatermark = false, rainbowMode = false,
        menuKey = Enum.KeyCode.Home, toggleKey = Enum.KeyCode.RightShift,
        noFog = false, removeSmoke = false, removeSky = false, disablePostFx = false, visualRecoil = 0, propTransparency = 0,
        hitSoundEnabled = true, hitSoundId = "rbxassetid://5152650764",
        ambientR = 0, ambientG = 0, ambientB = 0,
        keybinds = {},
        pluginData = {},
        
        -- NEW RAGE MODE SETTINGS
        rageMode = false, -- Злая функция (резкая наводка за спину / крутилка)
        rageSpinSpeed = 360, -- скорость крутилки
        rageAntiAim = false, -- включить крутилку
    }

    -- =========================================
    -- 1. LOADING SCREEN
    -- =========================================
    local LoadingGui = Instance.new("ScreenGui")
    LoadingGui.Name = randName()
    LoadingGui.ResetOnSpawn = false
    LoadingGui.IgnoreGuiInset = true
    LoadingGui.DisplayOrder = 999999
    LoadingGui.Parent = parentGui
    tag(LoadingGui)

    local Blur = Instance.new("BlurEffect")
    Blur.Name = randName()
    Blur.Size = 20
    Blur.Parent = Lighting
    tag(Blur)

    local LoadBg = Instance.new("Frame")
    LoadBg.Size = UDim2.new(1, 0, 1, 0)
    LoadBg.BackgroundColor3 = Color3.fromRGB(10, 10, 12)
    LoadBg.BorderSizePixel = 0
    LoadBg.Parent = LoadingGui

    local LoadTitle = Instance.new("TextLabel")
    LoadTitle.Size = UDim2.new(1, 0, 0, 40)
    LoadTitle.Position = UDim2.new(0, 0, 0.25, 0)
    LoadTitle.BackgroundTransparency = 1
    LoadTitle.Text = "S K E E T . C C"
    LoadTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
    LoadTitle.Font = Enum.Font.GothamBlack
    LoadTitle.TextSize = 24
    LoadTitle.Parent = LoadBg
    Instance.new("UIGradient", LoadTitle).Color = GradientColors

    local BarBg = Instance.new("Frame")
    BarBg.Size = UDim2.new(0, 500, 0, 4)
    BarBg.Position = UDim2.new(0.5, -250, 0.7, 0)
    BarBg.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
    BarBg.BorderSizePixel = 0
    BarBg.Parent = LoadBg

    local BarFill = Instance.new("Frame")
    BarFill.Size = UDim2.new(0, 0, 1, 0)
    BarFill.BackgroundColor3 = Theme.Accent
    BarFill.BorderSizePixel = 0
    BarFill.Parent = BarBg
    Instance.new("UIGradient", BarFill).Color = GradientColors

    local loadingDone = false
    task.spawn(function()
        for i = 1, 10 do
            TweenService:Create(BarFill, TweenInfo.new(0.02), {Size = UDim2.new(i / 10, 0, 1, 0)}):Play()
            task.wait(0.02)
        end
        task.wait(0.1)
        local fadeInfo = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
        TweenService:Create(LoadBg, fadeInfo, {BackgroundTransparency = 1}):Play()
        TweenService:Create(Blur, fadeInfo, {Size = 0}):Play()
        TweenService:Create(LoadTitle, fadeInfo, {TextTransparency = 1}):Play()
        TweenService:Create(BarBg, fadeInfo, {BackgroundTransparency = 1}):Play()
        TweenService:Create(BarFill, fadeInfo, {BackgroundTransparency = 1}):Play()
        task.wait(0.2)
        if LoadingGui then LoadingGui:Destroy(); LoadingGui = nil end
        loadingDone = true
    end)
    repeat task.wait(0.05) until loadingDone

    -- =========================================
    -- 2. MAIN UI
    -- =========================================
    local ScreenGui = Instance.new("ScreenGui")
    ScreenGui.Name = randName()
    ScreenGui.ResetOnSpawn = false
    ScreenGui.IgnoreGuiInset = true
    ScreenGui.DisplayOrder = 999999
    ScreenGui.Parent = parentGui
    tag(ScreenGui)

    local WatermarkFrame = Instance.new("Frame")
    WatermarkFrame.Size = UDim2.new(0, 200, 0, 25)
    WatermarkFrame.Position = UDim2.new(0, 10, 0, 10)
    WatermarkFrame.BackgroundColor3 = Theme.Panel
    WatermarkFrame.BorderSizePixel = 0
    WatermarkFrame.Visible = false
    WatermarkFrame.Parent = ScreenGui

    local WatermarkText = Instance.new("TextLabel")
    WatermarkText.Size = UDim2.new(1, -10, 1, 0)
    WatermarkText.Position = UDim2.new(0, 5, 0, 0)
    WatermarkText.BackgroundTransparency = 1
    WatermarkText.TextColor3 = Theme.Accent
    WatermarkText.Font = Enum.Font.GothamBold
    WatermarkText.TextSize = 12
    WatermarkText.TextXAlignment = Enum.TextXAlignment.Left
    WatermarkText.Parent = WatermarkFrame

    local Main = Instance.new("Frame")
    Main.Name = "Main"
    Main.Size = UDim2.new(0, 720, 0, 500)
    Main.Position = UDim2.new(0.5, -360, 0.5, -250)
    Main.BackgroundColor3 = Theme.Background
    Main.BorderSizePixel = 0
    Main.ClipsDescendants = true
    Main.ZIndex = 1
    Main.Parent = ScreenGui

    local BgImage = Instance.new("ImageLabel")
    BgImage.Name = "BgImage"
    BgImage.Size = UDim2.new(1, 0, 1, 0)
    BgImage.BackgroundTransparency = 1
    BgImage.ImageTransparency = 0.6
    BgImage.ZIndex = 1
    BgImage.Parent = Main

    local MainScale = Instance.new("UIScale", Main)
    MainScale.Scale = 0.8

    local MainStroke = Instance.new("UIStroke", Main)
    MainStroke.Thickness = 1
    MainStroke.Color = Theme.Border
    MainStroke.ZIndex = 2

    local TopBar = Instance.new("Frame")
    TopBar.Size = UDim2.new(1, 0, 0, 26)
    TopBar.BackgroundColor3 = Theme.Background
    TopBar.BorderSizePixel = 0
    TopBar.ZIndex = 10
    TopBar.Parent = Main

    local TopLine = Instance.new("Frame")
    TopLine.Size = UDim2.new(1, 0, 0, 1)
    TopLine.Position = UDim2.new(0, 0, 1, 0)
    TopLine.BackgroundColor3 = Theme.Border
    TopLine.BorderSizePixel = 0
    TopLine.ZIndex = 11
    TopLine.Parent = TopBar

    local Title = Instance.new("TextLabel")
    Title.Size = UDim2.new(1, -60, 1, 0)
    Title.Position = UDim2.new(0, 10, 0, 0)
    Title.BackgroundTransparency = 1
    Title.Text = "SKEET.CC // LUA // V14.3 // UNIVERSAL"
    Title.TextColor3 = Theme.Text
    Title.Font = Enum.Font.GothamBold
    Title.TextSize = 11
    Title.TextXAlignment = Enum.TextXAlignment.Left
    Title.ZIndex = 11
    Title.Parent = TopBar

    local CloseBtn = Instance.new("TextButton")
    CloseBtn.Size = UDim2.new(0, 26, 1, 0)
    CloseBtn.Position = UDim2.new(1, -26, 0, 0)
    CloseBtn.BackgroundTransparency = 1
    CloseBtn.Text = "✕"
    CloseBtn.TextColor3 = Theme.TextDim
    CloseBtn.Font = Enum.Font.GothamBold
    CloseBtn.TextSize = 12
    CloseBtn.ZIndex = 11
    CloseBtn.Parent = TopBar

    -- Draggable
    local function MakeDraggable(frame, dragArea)
        local dragging, dragInput, dragStart, startPos
        dragArea.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                dragStart = input.Position
                startPos = frame.Position
                input.Changed:Connect(function()
                    if input.UserInputState == Enum.UserInputState.End then dragging = false end
                end)
            end
        end)
        dragArea.InputChanged:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
                dragInput = input
            end
        end)
        UserInputService.InputChanged:Connect(function(input)
            if input == dragInput and dragging then
                local delta = input.Position - dragStart
                frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
            end
        end)
    end
    MakeDraggable(Main, TopBar)

    local Sidebar = Instance.new("ScrollingFrame")
    Sidebar.Name = "Sidebar"
    Sidebar.Size = UDim2.new(0, 130, 1, -26)
    Sidebar.Position = UDim2.new(0, 0, 0, 26)
    Sidebar.BackgroundColor3 = Theme.Sidebar
    Sidebar.BorderSizePixel = 0
    Sidebar.ZIndex = 10
    Sidebar.Parent = Main
    Sidebar.ScrollBarThickness = 2
    Sidebar.ScrollBarImageColor3 = Theme.Accent
    Sidebar.AutomaticCanvasSize = Enum.AutomaticSize.Y
    Sidebar.CanvasSize = UDim2.new(0, 0, 0, 0)
    Sidebar.ScrollingDirection = Enum.ScrollingDirection.Y
    Sidebar.ElasticBehavior = Enum.ElasticBehavior.Never
    Sidebar.Active = true

    local function AddScrollSupport(scrollFrame)
        UserInputService.InputChanged:Connect(function(input)
            if _closed then return end
            if input.UserInputType == Enum.UserInputType.MouseWheel then
                local mousePos = UserInputService:GetMouseLocation()
                local sfPos = scrollFrame.AbsolutePosition
                local sfSize = scrollFrame.AbsoluteSize
                
                if mousePos.X >= sfPos.X and mousePos.X <= sfPos.X + sfSize.X and
                   mousePos.Y >= sfPos.Y and mousePos.Y <= sfPos.Y + sfSize.Y then
                   
                    local newPos = scrollFrame.CanvasPosition.Y - (input.Position.Z * 30)
                    local maxY = math.max(0, scrollFrame.AbsoluteCanvasSize.Y - scrollFrame.AbsoluteSize.Y)
                    scrollFrame.CanvasPosition = Vector2.new(0, math.clamp(newPos, 0, maxY))
                end
            end
        end)
    end
    AddScrollSupport(Sidebar)

    local SidebarLine = Instance.new("Frame")
    SidebarLine.Size = UDim2.new(0, 1, 1, -26)
    SidebarLine.Position = UDim2.new(0, 130, 0, 26)
    SidebarLine.BackgroundColor3 = Theme.Border
    SidebarLine.BorderSizePixel = 0
    SidebarLine.ZIndex = 11
    SidebarLine.Parent = Main

    local Content = Instance.new("Frame")
    Content.Size = UDim2.new(1, -130, 1, -26)
    Content.Position = UDim2.new(0, 130, 0, 26)
    Content.BackgroundTransparency = 1
    Content.ZIndex = 5
    Content.Parent = Main

    -- =========================================
    -- 3. UI BUILDERS
    -- =========================================
    local tabFrames, tabButtons = {}, {}
    local tabOrder = {}
    local tabNames = {"Visuals", "World", "Aimbot", "Misc", "Lua", "Config"}
    local tabCounter = 0

    local function UpdateTabPositions()
        local y = 5
        local padding = 10
        table.sort(tabOrder, function(a, b)
            local btnA, btnB = tabButtons[a], tabButtons[b]
            if btnA and btnB then return btnA.LayoutOrder < btnB.LayoutOrder end
            return false
        end)
         for _, name in ipairs(tabOrder) do
            local btn = tabButtons[name]
            if btn then
                btn.Position = UDim2.new(0, 0, 0, y)
                y = y + 32
            end
        end
        Sidebar.CanvasSize = UDim2.new(0, 0, 0, y + padding)
    end

    local function SwitchTab(tabName)
        for name, page in pairs(tabFrames) do page.Visible = (name == tabName) end
        for name, btn in pairs(tabButtons) do
            local isActive = (name == tabName)
            local targetBg = isActive and Theme.Panel or Theme.Sidebar
            local targetColor = isActive and Color3.fromRGB(255, 255, 255) or Theme.TextDim
            TweenService:Create(btn, TweenInfo.new(0.15), {BackgroundColor3 = targetBg}):Play()
            TweenService:Create(btn, TweenInfo.new(0.15), {TextColor3 = targetColor}):Play()
            local ind = btn:FindFirstChild("Indicator")
            if ind then ind.Visible = isActive end
        end
    end

    local function AddTab(name)
        if tabFrames[name] then return tabFrames[name] end
        tabCounter = tabCounter + 1

        local Btn = Instance.new("TextButton")
        Btn.Size = UDim2.new(1, 0, 0, 32)
        Btn.LayoutOrder = tabCounter
        Btn.BackgroundColor3 = Theme.Sidebar
        Btn.Text = name
        Btn.TextColor3 = Theme.TextDim
        Btn.AutoButtonColor = false
        Btn.Font = Enum.Font.GothamBold
        Btn.TextSize = 12
        Btn.TextXAlignment = Enum.TextXAlignment.Left
        Btn.BorderSizePixel = 0
        Btn.ZIndex = 12
        Btn.Parent = Sidebar
        Instance.new("UIPadding", Btn).PaddingLeft = UDim.new(0, 15)

        local Ind = Instance.new("Frame")
        Ind.Name = "Indicator"
        Ind.Size = UDim2.new(0, 2, 1, 0)
        Ind.BackgroundColor3 = Theme.Accent
        Ind.Visible = false
        Ind.ZIndex = 13
        Ind.Parent = Btn

        tabButtons[name] = Btn
        table.insert(tabOrder, name)

        local Page = Instance.new("ScrollingFrame")
        Page.Size = UDim2.new(1, -20, 1, -20)
        Page.Position = UDim2.new(0, 10, 0, 10)
        Page.BackgroundTransparency = 1
        Page.BorderSizePixel = 0
        Page.ScrollBarThickness = 2
        Page.ScrollBarImageColor3 = Theme.Accent
        Page.Visible = false
        Page.AutomaticCanvasSize = Enum.AutomaticSize.Y
        Page.CanvasSize = UDim2.new(0, 0, 0, 0)
        Page.ZIndex = 6
        Page.Parent = Content
        Page.Active = true
        tabFrames[name] = Page
        Instance.new("UIListLayout", Page).Padding = UDim.new(0, 10)
        
        AddScrollSupport(Page)

        Btn.MouseButton1Click:Connect(function() SwitchTab(name) end)
        UpdateTabPositions()
        return Page
    end

    for _, name in ipairs(tabNames) do AddTab(name) end

    local function CreatePanel(parent, title, width, height)
        local Container = Instance.new("Frame")
        Container.Size = UDim2.new(0, width, 0, height)
        Container.BackgroundColor3 = Theme.Panel
        Container.BackgroundTransparency = 0.2
        Container.BorderSizePixel = 0
        Container.ZIndex = 7
        Container.Parent = parent

        local Stroke = Instance.new("UIStroke", Container)
        Stroke.Color = Theme.Border
        Stroke.Thickness = 1
        Stroke.ZIndex = 8

        local Label = Instance.new("TextLabel")
        Label.Size = UDim2.new(1, -10, 0, 20)
        Label.Position = UDim2.new(0, 5, 0, -18)
        Label.BackgroundTransparency = 1
        Label.Text = string.upper(title)
        Label.TextColor3 = Theme.TextDim
        Label.Font = Enum.Font.GothamBlack
        Label.TextSize = 11
        Label.TextXAlignment = Enum.TextXAlignment.Left
        Label.ZIndex = 8
        Label.Parent = Container

        local List = Instance.new("UIListLayout", Container)
        List.Padding = UDim.new(0, 4)

        local Pad = Instance.new("UIPadding", Container)
        Pad.PaddingTop = UDim.new(0, 6)
        Pad.PaddingLeft = UDim.new(0, 6)
        Pad.PaddingRight = UDim.new(0, 6)

        return Container
    end

    local UI_References = {Checkboxes = {}, Sliders = {}}

    local function CreateCheckbox(parent, text, default, callback, stateKey)
        local Btn = Instance.new("TextButton")
        Btn.Size = UDim2.new(1, 0, 0, 20)
        Btn.BackgroundTransparency = 1
        Btn.Text = ""
        Btn.ZIndex = 9
        Btn.Parent = parent

        local Box = Instance.new("Frame")
        Box.Size = UDim2.new(0, 12, 0, 12)
        Box.Position = UDim2.new(0, 2, 0.5, -6)
        Box.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
        Box.BorderSizePixel = 0
        Box.ZIndex = 10
        Box.Parent = Btn

        local BoxStroke = Instance.new("UIStroke", Box)
        BoxStroke.Color = Theme.Border
        BoxStroke.Thickness = 1
        BoxStroke.ZIndex = 11

        local Check = Instance.new("Frame")
        Check.Size = UDim2.new(0, 6, 0, 6)
        Check.Position = UDim2.new(0.5, -3, 0.5, -3)
        Check.BackgroundColor3 = Theme.Accent
        Check.Visible = default
        Check.ZIndex = 11
        Check.Parent = Box

        local Lbl = Instance.new("TextLabel")
        Lbl.Size = UDim2.new(1, -25, 1, 0)
        Lbl.Position = UDim2.new(0, 20, 0, 0)
        Lbl.BackgroundTransparency = 1
        Lbl.Text = text
        Lbl.TextColor3 = Theme.Text
        Lbl.Font = Enum.Font.GothamMedium
        Lbl.TextSize = 12
        Lbl.TextXAlignment = Enum.TextXAlignment.Left
        Lbl.ZIndex = 10
        Lbl.Parent = Btn

        local isOn = default
        Btn.MouseButton1Click:Connect(function()
            isOn = not isOn
            Check.Visible = isOn
            if callback then pcall(callback, isOn) end
        end)

        if stateKey then
            table.insert(UI_References.Checkboxes, {key = stateKey, update = function(v)
                if Check and Check.Parent then
                    isOn = v; Check.Visible = v
                end
            end})
        end
        return {Set = function(v) isOn = v; Check.Visible = v end}
    end

    local function CreateSlider(parent, text, min, max, default, callback, stateKey)
        local Frame = Instance.new("Frame")
        Frame.Size = UDim2.new(1, 0, 0, 36)
        Frame.BackgroundTransparency = 1
        Frame.ZIndex = 9
        Frame.Parent = parent

        local Lbl = Instance.new("TextLabel")
        Lbl.Size = UDim2.new(1, -50, 0, 16)
        Lbl.Position = UDim2.new(0, 2, 0, 0)
        Lbl.BackgroundTransparency = 1
        Lbl.Text = text
        Lbl.TextColor3 = Theme.Text
        Lbl.Font = Enum.Font.GothamMedium
        Lbl.TextSize = 12
        Lbl.TextXAlignment = Enum.TextXAlignment.Left
        Lbl.ZIndex = 10
        Lbl.Parent = Frame

        local ValLbl = Instance.new("TextLabel")
        ValLbl.Size = UDim2.new(0, 40, 0, 16)
        ValLbl.Position = UDim2.new(1, -42, 0, 0)
        ValLbl.BackgroundTransparency = 1
        ValLbl.Text = tostring(default)
        ValLbl.TextColor3 = Theme.Accent
        ValLbl.Font = Enum.Font.GothamBold
        ValLbl.TextSize = 12
        ValLbl.TextXAlignment = Enum.TextXAlignment.Right
        ValLbl.ZIndex = 10
        ValLbl.Parent = Frame

        local Bar = Instance.new("Frame")
        Bar.Size = UDim2.new(1, -4, 0, 4)
        Bar.Position = UDim2.new(0, 2, 0, 26)
        Bar.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
        Bar.BorderSizePixel = 0
        Bar.ZIndex = 10
        Bar.Parent = Frame

        local Fill = Instance.new("Frame")
        Fill.Size = UDim2.new((default - min) / (max - min), 0, 1, 0)
        Fill.BackgroundColor3 = Theme.Accent
        Fill.BorderSizePixel = 0
        Fill.ZIndex = 11
        Fill.Parent = Bar

        local Knob = Instance.new("Frame")
        Knob.Size = UDim2.new(0, 12, 0, 12)
        Knob.Position = UDim2.new(1, -6, 0.5, -6)
        Knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        Knob.BorderSizePixel = 0
        Knob.ZIndex = 12
        Knob.Parent = Fill

        local Dragging = false
        local function Update(input)
            local pos = math.clamp((input.Position.X - Bar.AbsolutePosition.X) / Bar.AbsoluteSize.X, 0, 1)
            local val = math.floor(min + (max - min) * pos)
            Fill.Size = UDim2.new(pos, 0, 1, 0)
            ValLbl.Text = tostring(val)
            if callback then pcall(callback, val) end
        end

        Bar.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                Dragging = true; Update(input)
            end
        end)
        UserInputService.InputChanged:Connect(function(input)
            if Dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then Update(input) end
        end)
        UserInputService.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then Dragging = false end
        end)

        if stateKey then
            table.insert(UI_References.Sliders, {
                key = stateKey, min = min, max = max,
                update = function(v)
                    if Fill and Fill.Parent and ValLbl and ValLbl.Parent then
                        local pos = math.clamp((v - min) / (max - min), 0, 1)
                        Fill.Size = UDim2.new(pos, 0, 1, 0)
                        ValLbl.Text = tostring(v)
                    end
                end
            })
        end
    end

    local function CreateButton(parent, text, callback)
        local Btn = Instance.new("TextButton")
        Btn.Size = UDim2.new(1, 0, 0, 24)
        Btn.BackgroundColor3 = Color3.fromRGB(35, 35, 38)
        Btn.Text = text
        Btn.TextColor3 = Theme.Text
        Btn.Font = Enum.Font.GothamBold
        Btn.TextSize = 11
        Btn.BorderSizePixel = 0
        Btn.ZIndex = 9
        Btn.Parent = parent
        Btn.MouseEnter:Connect(function() TweenService:Create(Btn, TweenInfo.new(0.1), {BackgroundColor3 = Theme.PanelHover}):Play() end)
        Btn.MouseLeave:Connect(function() TweenService:Create(Btn, TweenInfo.new(0.1), {BackgroundColor3 = Color3.fromRGB(35, 35, 38)}):Play() end)
        Btn.MouseButton1Click:Connect(function()
            if callback then pcall(callback) end
        end)
        return Btn
    end

    local function CreateColorPreset(parent, label, colors, callback)
        local F = Instance.new("Frame"); F.Size = UDim2.new(1,0,0,26); F.BackgroundTransparency = 1; F.Parent = parent
        local L = Instance.new("TextLabel"); L.Size = UDim2.new(1,0,0,14); L.Position = UDim2.new(0,2,0,0)
        L.BackgroundTransparency = 1; L.Text = label; L.TextColor3 = Theme.Text; L.Font = Enum.Font.GothamMedium; L.TextSize = 12; L.ZIndex = 10; L.Parent = F
        local Row = Instance.new("Frame"); Row.Size = UDim2.new(1,0,0,12); Row.Position = UDim2.new(0,0,0,14); Row.BackgroundTransparency = 1; Row.ZIndex = 10; Row.Parent = F
        local H = Instance.new("UIListLayout", Row); H.FillDirection = Enum.FillDirection.Horizontal; H.Padding = UDim.new(0,4)
        for _, c in ipairs(colors) do
            local B = Instance.new("TextButton"); B.Size = UDim2.new(0,12,1,0); B.BackgroundColor3 = c; B.Text = ""; B.ZIndex = 11; B.Parent = Row
            B.MouseButton1Click:Connect(function() if callback then pcall(callback, c) end end)
        end
    end

 function ApplyTheme()
       
        Theme.Accent = state.uiAccent
        GradientColors = ColorSequence.new({
            ColorSequenceKeypoint.new(0.00, Theme.Accent),
            ColorSequenceKeypoint.new(0.50, Color3.fromRGB(255, 150, 50)),
            ColorSequenceKeypoint.new(1.00, Theme.Accent)
        })
        MainStroke.Color = Theme.Border
        
        for _, btn in pairs(tabButtons) do
            local ind = btn:FindFirstChild("Indicator")
            if ind then ind.BackgroundColor3 = Theme.Accent end
        end

        for _, gui in ipairs(parentGui:GetChildren()) do
            if gui:IsA("ScreenGui") and isOurs(gui) then
                for _, obj in ipairs(gui:GetDescendants()) do
                    if obj:IsA("Frame") then
                        if obj.Name == "Check" or (obj.Parent and obj.Parent.Name == "Fill") then
                            pcall(function() obj.BackgroundColor3 = Theme.Accent end)
                        end
                    end
                    if obj:IsA("TextLabel") and obj.Parent and obj.Parent.Name == "Slider" then
                        pcall(function() obj.TextColor3 = Theme.Accent end)
                    end
                end
            end
        end
    end
    
    _G.ApplyTheme = ApplyTheme

    -- =========================================
    -- 4. FILLING TABS
    -- =========================================
    -- VISUALS
    do
        local T = tabFrames["Visuals"]
        local Row1 = Instance.new("Frame"); Row1.Size = UDim2.new(1, 0, 0, 900); Row1.BackgroundTransparency = 1; Row1.Parent = T

        local SelfPanel = CreatePanel(Row1, "SELF & VIEWMODEL", 270, 300)
        SelfPanel.Position = UDim2.new(0, 0, 0, 30)
        local HandPanel = CreatePanel(Row1, "HAND CHAMS", 270, 120)
        HandPanel.Position = UDim2.new(0, 0, 0, 340)
        local CameraPanel = CreatePanel(Row1, "CAMERA & CROSSHAIR", 270, 160)
        CameraPanel.Position = UDim2.new(0, 0, 0, 470)
        local EspPanel = CreatePanel(Row1, "ZOMBIE / PLAYER ESP", 270, 450)
        EspPanel.Position = UDim2.new(0, 285, 0, 30)
        local ChamsPanel = CreatePanel(Row1, "CHAMS PRESETS", 270, 200)
        ChamsPanel.Position = UDim2.new(0, 285, 0, 490)

        CreateCheckbox(SelfPanel, "Self Chams (Highlight)", false, function(v) state.selfChams = v end, "selfChams")
        CreateSlider(SelfPanel, "Self Transparency %", 0, 100, 50, function(v) state.selfTrans = v / 100 end, "selfTrans")
        CreateColorPreset(SelfPanel, "Self Color", {Theme.Accent, Color3.fromRGB(80,255,80), Color3.fromRGB(80,220,255), Color3.fromRGB(255,255,255)}, function(c) state.selfColor = c end)
        CreateCheckbox(SelfPanel, "Self Glow", false, function(v) state.selfGlow = v end, "selfGlow")
        CreateSlider(SelfPanel, "Viewmodel FOV", 50, 120, 70, function(v) state.viewmodelFov = v end, "viewmodelFov")

        CreateCheckbox(HandPanel, "Enable Hand Chams", false, function(v) state.handChams = v end, "handChams")
        CreateCheckbox(HandPanel, "Wireframe Hands", false, function(v) state.handMat = v and Enum.Material.ForceField or Enum.Material.Neon end)
        CreateSlider(HandPanel, "Transparency %", 0, 100, 0, function(v) state.handTrans = v / 100 end, "handTrans")
        CreateColorPreset(HandPanel, "Hand Color", {Theme.Accent, Color3.fromRGB(80,255,80), Color3.fromRGB(80,220,255)}, function(c) state.handColor = c end)

        CreateCheckbox(CameraPanel, "Enable FOV Changer", false, function(v) state.fovEnabled = v end, "fovEnabled")
        CreateSlider(CameraPanel, "Field of View (FOV)", 70, 120, 70, function(v) state.fov = v; if state.fovEnabled then Workspace.CurrentCamera.FieldOfView = v end end, "fov")
        CreateCheckbox(CameraPanel, "Thirdperson", false, function(v) state.thirdperson = v end, "thirdperson")
        CreateSlider(CameraPanel, "Thirdperson Distance", 5, 20, 10, function(v) state.tpDist = v end, "tpDist")

        CreateCheckbox(EspPanel, "Enable Zombie ESP", false, function(v) state.espEnabled = v; if not v and _G.ClearESP then _G.ClearESP() end end, "espEnabled")
        CreateCheckbox(EspPanel, "Show Box", true, function(v) state.espBox = v end, "espBox")
        CreateCheckbox(EspPanel, "Show Name", true, function(v) state.espName = v end, "espName")
        CreateCheckbox(EspPanel, "Show Health", true, function(v) state.espHealth = v end, "espHealth")
        CreateCheckbox(EspPanel, "Show Distance", true, function(v) state.espDistance = v end, "espDistance")
        CreateCheckbox(EspPanel, "Show Tracers", true, function(v) state.espTracer = v end, "espTracer")
        CreateCheckbox(EspPanel, "Show Skeleton", true, function(v) state.espSkeleton = v end, "espSkeleton")
        CreateCheckbox(EspPanel, "Show Weapon", false, function(v) state.espWeapon = v end, "espWeapon")
        CreateCheckbox(EspPanel, "Show Armor", false, function(v) state.espArmor = v end, "espArmor")
        CreateCheckbox(EspPanel, "Show Head Dot", false, function(v) state.espHeadDot = v end, "espHeadDot")
        CreateCheckbox(EspPanel, "Glow (Highlight)", false, function(v) state.espGlow = v end, "espGlow")
        CreateSlider(EspPanel, "Max Distance", 100, 5000, 1500, function(v) state.espMaxDist = v end, "espMaxDist")
        CreateSlider(EspPanel, "Text Size", 8, 24, 14, function(v) state.espTextSize = v end, "espTextSize")
        CreateColorPreset(EspPanel, "ESP Color", {Theme.Accent, Color3.fromRGB(80,255,80), Color3.fromRGB(80,220,255), Color3.fromRGB(255,220,0)}, function(c) state.espColor = c end)

        CreateCheckbox(ChamsPanel, "Player Chams", false, function(v) state.playerChams = v end, "playerChams")
        CreateCheckbox(ChamsPanel, "Zombie Chams", false, function(v) state.zombieChams = v end, "zombieChams")
        CreateColorPreset(ChamsPanel, "Chams Color", {Theme.Accent, Color3.fromRGB(80,255,80), Color3.fromRGB(80,220,255)}, function(c) state.chamsColor = c end)
        CreateSlider(ChamsPanel, "Chams Transparency %", 0, 100, 50, function(v) state.chamsTrans = v / 100 end, "chamsTrans")
    end

    -- WORLD
    do
        local T = tabFrames["World"]
        local Row2 = Instance.new("Frame"); Row2.Size = UDim2.new(1, 0, 0, 1200); Row2.BackgroundTransparency = 1; Row2.Parent = T

        local WorldPanel = CreatePanel(Row2, "WALLHACK & ENVIRONMENT", 270, 260)
        WorldPanel.Position = UDim2.new(0, 0, 0, 30)
        local EffectsPanel = CreatePanel(Row2, "CS:GO VISUAL EFFECTS", 270, 380)
        EffectsPanel.Position = UDim2.new(0, 0, 0, 300)
        local FogPanel = CreatePanel(Row2, "FOG & ATMOSPHERE RGB", 270, 260)
        FogPanel.Position = UDim2.new(0, 285, 0, 30)
        local SkyPanel = CreatePanel(Row2, "LIGHTING & SKYBOX PRESETS", 270, 350)
        SkyPanel.Position = UDim2.new(0, 285, 0, 300)
        local skyList = SkyPanel:FindFirstChildOfClass("UIListLayout")
        if skyList then skyList:Destroy() end

        CreateCheckbox(WorldPanel, "Transparent Walls (X-Ray)", false, function(v) if _G.ToggleXRay then _G.ToggleXRay(v) end end)
        CreateCheckbox(WorldPanel, "Fullbright", false, function(v)
            if v then Lighting.Ambient = Color3.new(1,1,1); Lighting.OutdoorAmbient = Color3.new(1,1,1)
            else Lighting.Ambient = Color3.fromRGB(0,0,0); Lighting.OutdoorAmbient = Color3.fromRGB(128,128,128) end
        end)
        CreateCheckbox(WorldPanel, "Global Shadows", true, function(v) Lighting.GlobalShadows = v end, "globalShadows")
        CreateSlider(WorldPanel, "Brightness", 0, 5, 2, function(v) Lighting.Brightness = v end, "brightness")
        CreateSlider(WorldPanel, "Transparent Props (%)", 0, 100, 0, function(v)
            state.propTransparency = v / 100
            if _G.ToggleXRay then _G.ToggleXRay(v > 0) end
        end, "propTransparency")

        CreateCheckbox(EffectsPanel, "Remove Flashbang / Smoke", false, function(v) state.removeSmoke = v end, "removeSmoke")
        CreateCheckbox(EffectsPanel, "Remove Fog (NoFog)", false, function(v) state.noFog = v end, "noFog")
        CreateCheckbox(EffectsPanel, "Remove Skybox", false, function(v) state.removeSky = v end, "removeSky")
        CreateCheckbox(EffectsPanel, "Disable Post Processing", false, function(v) state.disablePostFx = v end, "disablePostFx")
        CreateCheckbox(EffectsPanel, "CS:GO Purple Vision", false, function(v)
            state.purpleVision = v
            if v then
                local cc = Lighting:FindFirstChild("CSGO_ColorCorrection")
                if not cc then
                    cc = Instance.new("ColorCorrectionEffect", Lighting)
                    cc.Name = "CSGO_ColorCorrection"
                    tag(cc)
                end
                cc.TintColor = Color3.fromRGB(150, 50, 255)
                cc.Saturation = 0.8
                local bl = Lighting:FindFirstChild("CSGO_Bloom")
                if not bl then
                    bl = Instance.new("BloomEffect", Lighting)
                    bl.Name = "CSGO_Bloom"
                    tag(bl)
                end
                bl.Intensity = 0.5; bl.Size = 24; bl.Threshold = 0.9
            else
                local cc = Lighting:FindFirstChild("CSGO_ColorCorrection"); if cc then cc:Destroy() end
                local bl = Lighting:FindFirstChild("CSGO_Bloom"); if bl then bl:Destroy() end
            end
        end, "purpleVision")
        CreateSlider(EffectsPanel, "Visual Recoil Adjust", 0, 100, 0, function(v) state.visualRecoil = v / 100 end, "visualRecoil")

        CreateSlider(FogPanel, "Ambient R", 0, 255, 0, function(v) state.ambientR = v; Lighting.Ambient = Color3.fromRGB(v, state.ambientG or 0, state.ambientB or 0) end)
        CreateSlider(FogPanel, "Ambient G", 0, 255, 0, function(v) state.ambientG = v; Lighting.Ambient = Color3.fromRGB(state.ambientR or 0, v, state.ambientB or 0) end)
        CreateSlider(FogPanel, "Ambient B", 0, 255, 0, function(v) state.ambientB = v; Lighting.Ambient = Color3.fromRGB(state.ambientR or 0, state.ambientG or 0, v) end)
        CreateSlider(FogPanel, "Fog Start", 0, 10000, 0, function(v) Lighting.FogStart = v end)
        CreateSlider(FogPanel, "Fog End", 100, 100000, 100000, function(v) Lighting.FogEnd = v end)
        CreateCheckbox(FogPanel, "Enable Bloom", false, function(v) state.envBloom = v end, "envBloom")
        CreateSlider(FogPanel, "Bloom Intensity", 0, 5, 1, function(v) state.bloomIntensity = v end, "bloomIntensity")

        local presets = {
            {"Default", Color3.fromRGB(0,0,0), Color3.fromRGB(128,128,128), 14, 100000},
            {"Midnight", Color3.fromRGB(10,10,25), Color3.fromRGB(20,20,60), 0, 200},
            {"Dawn", Color3.fromRGB(255,180,120), Color3.fromRGB(255,220,180), 6, 3000},
            {"Noon", Color3.fromRGB(180,180,180), Color3.fromRGB(255,255,255), 12, 10000},
            {"Sunset", Color3.fromRGB(255,100,60), Color3.fromRGB(255,150,90), 18, 2000},
            {"Night", Color3.fromRGB(5,5,20), Color3.fromRGB(10,10,30), 0, 300},
            {"Crimson", Color3.fromRGB(200,20,20), Color3.fromRGB(255,60,60), 10, 1000},
            {"Purple", Color3.fromRGB(120,50,180), Color3.fromRGB(180,120,255), 22, 800},
            {"Cyberpunk", Color3.fromRGB(255,20,150), Color3.fromRGB(0,200,255), 2, 500},
            {"Deep Sea", Color3.fromRGB(10,60,100), Color3.fromRGB(20,100,180), 4, 400},
            {"Matrix", Color3.fromRGB(0,50,0), Color3.fromRGB(0,150,0), 1, 300},
        }
        local SkyLayout = Instance.new("UIGridLayout", SkyPanel)
        SkyLayout.CellSize = UDim2.new(0, 120, 0, 22)
        SkyLayout.CellPadding = UDim2.new(0, 5, 0, 5)
        for _, p in ipairs(presets) do
            CreateButton(SkyPanel, p[1], function()
                Lighting.Ambient = p[2]; Lighting.OutdoorAmbient = p[3]; Lighting.ClockTime = p[4]; Lighting.FogEnd = p[5]
            end)
        end
    end

    -- AIMBOT
    do
        local T = tabFrames["Aimbot"]
        local Row3 = Instance.new("Frame"); Row3.Size = UDim2.new(1, 0, 0, 800); Row3.BackgroundTransparency = 1; Row3.Parent = T
        local RP = CreatePanel(Row3, "RAGEBOT", 270, 350)
        RP.Position = UDim2.new(0, 0, 0, 30)
        local AP = CreatePanel(Row3, "AIM TARGETING & PREDICTION", 270, 350)
        AP.Position = UDim2.new(0, 285, 0, 30)
        local SP = CreatePanel(Row3, "SILENT AIM & LEGIT", 555, 200)
        SP.Position = UDim2.new(0, 0, 0, 400)

        CreateCheckbox(RP, "Enable Ragebot", false, function(v) state.rageEnabled = v end, "rageEnabled")
        CreateCheckbox(RP, "Auto Fire", false, function(v) state.rageAutoFire = v end, "rageAutoFire")
        CreateCheckbox(RP, "Auto Wall", false, function(v) state.rageAutoWall = v end, "rageAutoWall")
        CreateSlider(RP, "FOV", 10, 720, 150, function(v) state.rageFov = v end, "rageFov")
        CreateSlider(RP, "Smoothness", 0, 100, 0, function(v) state.rageSmooth = v / 100 end, "rageSmooth")
        CreateSlider(RP, "Prediction", 0, 100, 10, function(v) state.ragePrediction = v / 100 end, "ragePrediction")

        -- НОВЫЕ ФУНКЦИИ РЕЙДЖА
        CreateCheckbox(RP, "Enable Anti-Aim (Spin)", false, function(v) state.rageAntiAim = v end, "rageAntiAim")
        CreateSlider(RP, "Spin Speed", 90, 1440, 360, function(v) state.rageSpinSpeed = v end, "rageSpinSpeed")
        CreateCheckbox(RP, "Third Person Rage", false, function(v) state.rageThirdPerson = v end, "rageThirdPerson")
        CreateSlider(RP, "TP Distance", 5, 25, 12, function(v) state.rageTP_Dist = v end, "rageTP_Dist")
        CreateCheckbox(RP, "RAGE MODE (Snap Behind)", false, function(v) state.rageMode = v end, "rageMode")

        CreateCheckbox(AP, "Target Head", true, function(v) state.ragePart = v and "Head" or "Torso" end)
        CreateCheckbox(AP, "Target Torso", false, function(v) state.ragePart = v and "Torso" or "Head" end)
        CreateCheckbox(AP, "Ignore Dead", true, function(v) state.ignoreDead = v end, "ignoreDead")
        CreateCheckbox(AP, "Team Check", true, function(v) state.teamCheck = v end, "teamCheck")
        CreateCheckbox(AP, "Wall Check", false, function(v) state.wallCheck = v end, "wallCheck")
        CreateSlider(AP, "Hit Chance %", 0, 100, 100, function(v) state.hitChance = v end, "hitChance")

        CreateCheckbox(SP, "Enable Silent Aim", false, function(v) state.silentAim = v end, "silentAim")
        CreateCheckbox(SP, "Enable Legit Aim", false, function(v) state.legitEnabled = v end, "legitEnabled")
        CreateSlider(SP, "Legit FOV", 10, 180, 50, function(v) state.legitFov = v end, "legitFov")
        CreateSlider(SP, "Legit Smoothness", 1, 50, 5, function(v) state.legitSmooth = v end, "legitSmooth")
    end

    -- MISC
    do
        local T = tabFrames["Misc"]
        local Row4 = Instance.new("Frame"); Row4.Size = UDim2.new(1, 0, 0, 600); Row4.BackgroundTransparency = 1; Row4.Parent = T
        local MP = CreatePanel(Row4, "MOVEMENT", 270, 220)
        MP.Position = UDim2.new(0, 0, 0, 30)
        local FP = CreatePanel(Row4, "AUTOMATION", 270, 220)
        FP.Position = UDim2.new(0, 285, 0, 30)
        local EP = CreatePanel(Row4, "EXPLOITS & ANTICHEAT", 555, 150)
        EP.Position = UDim2.new(0, 0, 0, 270)

        CreateCheckbox(MP, "Bunnyhop", false, function(v) state.bhop = v end, "bhop")
        CreateCheckbox(MP, "Noclip", false, function(v) state.noclip = v end, "noclip")
        CreateCheckbox(MP, "Infinite Jump", false, function(v) state.infJump = v end, "infJump")
        CreateSlider(MP, "WalkSpeed", 16, 200, 50, function(v) state.speedEnabled = true; state.speedValue = v end, "speedValue")

        CreateCheckbox(FP, "Auto Click (Farm)", false, function(v) state.clickEnabled = v end, "clickEnabled")
        CreateCheckbox(FP, "Auto Rebirth", false, function(v) state.rebirthEnabled = v end, "rebirthEnabled")
        CreateCheckbox(FP, "Auto Ability (Spam E)", false, function(v) state.autoE = v end, "autoE")

        CreateCheckbox(EP, "Anti-AFK", true, function(v) state.antiAfk = v end, "antiAfk")
        CreateCheckbox(EP, "Anti-Fling", false, function(v) state.antiFling = v end, "antiFling")
        CreateButton(EP, "Rejoin Server", function() game:GetService("TeleportService"):Teleport(game.PlaceId, player) end)
    end

    -- PLUGIN SYSTEM
    local activePluginInstances = {}
    local pluginCleanups = {}
    local pluginTabs = {}
    local isolatedAPIs = {}

    local PluginAPI = {
        CreateTab = AddTab, CreatePanel = CreatePanel, CreateCheckbox = CreateCheckbox,
        CreateSlider = CreateSlider, CreateButton = CreateButton, CreateColorPreset = CreateColorPreset,
        State = state, Theme = Theme, Players = Players, Workspace = Workspace, Lighting = Lighting,
        RunService = RunService, Drawing = Drawing, Player = player,
        tabButtons = tabButtons,
        UserInputService = UserInputService,
        SoundService = SoundService,
        
        SaveData = function(pluginName, data)
            if not state.pluginData then state.pluginData = {} end
            state.pluginData[pluginName] = data
        end,
        LoadData = function(pluginName)
            if state.pluginData and state.pluginData[pluginName] then
                return state.pluginData[pluginName]
            end
            return nil
        end,
        
        CreateHighlight = function(adornee, fill, outline)
            local h = Instance.new("Highlight"); h.FillColor = fill; h.OutlineColor = outline or Color3.new(1,1,1)
            h.FillTransparency = 0.5; h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop; h.Adornee = adornee; h.Parent = parentGui
            return h
        end,
        SetSky = function(a,o,c,f) Lighting.Ambient = a; Lighting.OutdoorAmbient = o; Lighting.ClockTime = c; Lighting.FogEnd = f end,
        RegisterCleanup = function(fn) end, 
        Log = function(msg) print("[Plugin] "..tostring(msg)) end
    }

    local function UnloadPlugin(name)
        if activePluginInstances[name] then
            if pluginTabs[name] then
                for _, tabName in ipairs(pluginTabs[name]) do
                    if tabFrames[tabName] then tabFrames[tabName]:Destroy(); tabFrames[tabName] = nil end
                    if tabButtons[tabName] then tabButtons[tabName]:Destroy(); tabButtons[tabName] = nil end
                    for i, n in ipairs(tabOrder) do
                        if n == tabName then
                            table.remove(tabOrder, i)
                            break
                        end
                    end
                end
                UpdateTabPositions()
                pluginTabs[name] = nil
            end
            if pluginCleanups[name] then
                for _, fn in ipairs(pluginCleanups[name]) do pcall(fn) end
                pluginCleanups[name] = nil
            end
            activePluginInstances[name] = nil
            isolatedAPIs[name] = nil
            print("[SCEEThub] Plugin unloaded: "..name)
        end
    end

    local function LoadPlugin(name, src)
        UnloadPlugin(name)
        pluginCleanups[name] = {}
        pluginTabs[name] = {}

        local isolatedAPI = table.clone(PluginAPI)
        isolatedAPI.CreateTab = function(tabName)
            local page = AddTab(tabName)
            table.insert(pluginTabs[name], tabName)
            return page
        end
        isolatedAPI.RegisterCleanup = function(fn)
            table.insert(pluginCleanups[name], fn)
        end

        isolatedAPIs[name] = isolatedAPI

        task.spawn(function()
            local fn = loadstring(src)
            if fn then
                local execSuccess, pluginFunc = pcall(fn)
                if execSuccess and type(pluginFunc) == "function" then
                    local runSuccess, err = pcall(pluginFunc, isolatedAPI)
                    if runSuccess then
                        activePluginInstances[name] = true
                        if state.pluginData and state.pluginData[name] and isolatedAPI.onLoad then
                            pcall(isolatedAPI.onLoad, state.pluginData[name])
                        end
                        print("[SCEEThub] Plugin loaded: "..name)
                    else
                        warn("[Plugin Error] "..name..": "..tostring(err))
                    end
                end
            end
        end)
    end

    local pluginListFrame
    local function RefreshPluginList()
        if pluginListFrame then
            for _, child in ipairs(pluginListFrame:GetChildren()) do
                if child:IsA("TextButton") or child:IsA("TextLabel") then child:Destroy() end
            end
        end

        local folder = "SCEEThub_Plugins"
        if type(makefolder) == "function" then pcall(makefolder, folder) end
        local success2, files = pcall(listfiles, folder)
        if not success2 then
            folder = "workspace/SCEEThub_Plugins"
            if type(makefolder) == "function" then pcall(makefolder, folder) end
            success2, files = pcall(listfiles, folder)
        end

        local found = 0
        if success2 and files then
            table.sort(files)
            for _, file in ipairs(files) do
                if file:match("%.lua$") or file:match("%.txt$") then
                    found = found + 1
                    local pluginName = file:match("([^/\\]+)%.lua$") or file:match("([^/\\]+)%.txt$")
                    local rOk, src = pcall(readfile, file)
                    if rOk and type(src) == "string" then
                        local isActive = state.activePlugins[pluginName] == true
                        CreateCheckbox(pluginListFrame, pluginName, isActive, function(v)
                            state.activePlugins[pluginName] = v
                            if v then LoadPlugin(pluginName, src) else UnloadPlugin(pluginName) end
                        end)
                        if isActive and not activePluginInstances[pluginName] then
                            LoadPlugin(pluginName, src)
                        end
                    end
                end
            end
        end

        if found == 0 then
            local lbl = Instance.new("TextLabel")
            lbl.Size = UDim2.new(1,0,0,20); lbl.BackgroundTransparency = 1
            lbl.Text = "Плагины не найдены."; lbl.TextColor3 = Theme.TextDim; lbl.Font = Enum.Font.Gotham; lbl.TextSize = 11; lbl.Parent = pluginListFrame
        end
    end

    -- LUA TAB
    do
        local T = tabFrames["Lua"]
        local Row5 = Instance.new("Frame"); Row5.Size = UDim2.new(1, 0, 0, 500); Row5.BackgroundTransparency = 1; Row5.Parent = T
        local TopPanel = CreatePanel(Row5, "PLUGIN MANAGER", 300, 80)
        TopPanel.Position = UDim2.new(0, 0, 0, 30)
        local ListPanel = CreatePanel(Row5, "AVAILABLE PLUGINS", 300, 250)
        ListPanel.Position = UDim2.new(0, 0, 0, 130)
        local CustomPanel = CreatePanel(Row5, "CUSTOM LUA", 300, 100)
        CustomPanel.Position = UDim2.new(0, 0, 0, 400)

        CreateButton(TopPanel, "Create Example Plugin", function()
            if writefile and makefolder then
                pcall(makefolder, "SCEEThub_Plugins")
                local code = [[return function(api)
    local tab = api.CreateTab("ExamplePlugin")
    api.CreateButton(api.CreatePanel(tab, "TEST", 250, 60), "Click!", function() print("OK") end)
end]]
                pcall(writefile, "SCEEThub_Plugins/ExamplePlugin.lua", code)
                RefreshPluginList()
            end
        end)
        CreateButton(TopPanel, "Refresh List", function() RefreshPluginList() end)

        pluginListFrame = Instance.new("ScrollingFrame")
        pluginListFrame.Size = UDim2.new(1, 0, 1, 0)
        pluginListFrame.BackgroundTransparency = 1
        pluginListFrame.BorderSizePixel = 0
        pluginListFrame.ScrollBarThickness = 2
        pluginListFrame.ScrollBarImageColor3 = Theme.Accent
        pluginListFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
        pluginListFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
        pluginListFrame.Parent = ListPanel
        local L = Instance.new("UIListLayout", pluginListFrame); L.Padding = UDim.new(0, 4)
        
        AddScrollSupport(pluginListFrame)

        local Input = Instance.new("TextBox")
        Input.Size = UDim2.new(1,-10,0,40); Input.BackgroundColor3 = Color3.fromRGB(20,20,20); Input.TextColor3 = Theme.Text
        Input.PlaceholderText = "print('Hello')"; Input.Font = Enum.Font.Code; Input.TextSize = 11; Input.TextXAlignment = Enum.TextXAlignment.Left; Input.TextYAlignment = Enum.TextYAlignment.Top; Input.Parent = CustomPanel
        Instance.new("UIStroke", Input).Color = Theme.Border

        CreateButton(CustomPanel, "Execute Lua", function()
            local suc, err = pcall(function() loadstring(Input.Text)() end)
            if not suc then warn("[Lua Error] " .. tostring(err)) end
        end)
    end

    -- =========================================
    -- 6. CONFIG TAB
    -- =========================================
    local listeningFor = nil
    local btnMenuKey, btnToggleKey

    local function SetKeybind(keyName, button)
        listeningFor = {keyName = keyName, button = button}
        button.Text = "Press any key..."
    end

    local function encodeColor(c) return {r = c.R, g = c.G, b = c.B} end
    local function decodeColor(t) return Color3.new(t.r, t.g, t.b) end

    do
        local T = tabFrames["Config"]
        local Row6 = Instance.new("Frame"); Row6.Size = UDim2.new(1, 0, 0, 800); Row6.BackgroundTransparency = 1; Row6.Parent = T

        local ThemePanel = CreatePanel(Row6, "UI CUSTOMIZATION", 270, 130)
        ThemePanel.Position = UDim2.new(0, 0, 0, 30)
        CreateColorPreset(ThemePanel, "Menu Accent", {Color3.fromRGB(255,75,75), Color3.fromRGB(80,255,80), Color3.fromRGB(80,220,255), Color3.fromRGB(255,150,50)}, function(c)
            state.uiAccent = c; Theme.Accent = c; ApplyTheme()
        end)
        local BgInput = Instance.new("TextBox")
        BgInput.Size = UDim2.new(1,-10,0,20); BgInput.BackgroundColor3 = Color3.fromRGB(20,20,20); BgInput.TextColor3 = Theme.Text
        BgInput.PlaceholderText = "rbxassetid://..."; BgInput.Font = Enum.Font.Gotham; BgInput.TextSize = 11; BgInput.Text = state.uiBg
        BgInput.Parent = ThemePanel
        Instance.new("UIStroke", BgInput).Color = Theme.Border
        CreateButton(ThemePanel, "Set Background", function() state.uiBg = BgInput.Text; BgImage.Image = state.uiBg end)

        local HudPanel = CreatePanel(Row6, "HUD SETTINGS", 270, 350)
        HudPanel.Position = UDim2.new(0, 0, 0, 180)
        CreateSlider(HudPanel, "HUD Scale", 0.5, 1.5, 1, function(v) state.hudScale = v; MainScale.Scale = v end, "hudScale")
        CreateSlider(HudPanel, "HUD Opacity", 0, 1, 1, function(v) state.hudOpacity = v; Main.BackgroundTransparency = 1 - v end, "hudOpacity")
        CreateSlider(HudPanel, "Blur Intensity", 0, 50, 20, function(v) state.blurIntensity = v; Blur.Size = v end, "blurIntensity")
        CreateCheckbox(HudPanel, "Show FPS", false, function(v) state.showFps = v end, "showFps")
        CreateCheckbox(HudPanel, "Show Ping", false, function(v) state.showPing = v end, "showPing")
        CreateCheckbox(HudPanel, "Show Watermark", false, function(v) state.showWatermark = v end, "showWatermark")
        CreateCheckbox(HudPanel, "Rainbow Mode", false, function(v) state.rainbowMode = v end, "rainbowMode")

        local ConfPanel = CreatePanel(Row6, "SAVE / LOAD", 270, 120)
        ConfPanel.Position = UDim2.new(0, 285, 0, 30)
        CreateButton(ConfPanel, "Save Config", function()
            if writefile then
                local saveData = {}
                for k, v in pairs(state) do
                    if type(v) == "Color3" then saveData[k] = encodeColor(v)
                    elseif typeof(v) == "EnumItem" then saveData[k] = v.Name
                    else saveData[k] = v end
                end
                pcall(writefile, "SCEEThub_Config.json", HttpService:JSONEncode(saveData))
                print("[SCEEThub] Config saved!")
            end
        end)
        CreateButton(ConfPanel, "Load Config", function()
            if readfile and isfile and isfile("SCEEThub_Config.json") then
                local suc, data = pcall(readfile, "SCEEThub_Config.json")
                if suc and data then
                    local suc2, cfg = pcall(function() return HttpService:JSONDecode(data) end)
                    if suc2 and cfg then
                        for k, v in pairs(cfg) do
                            if state[k] ~= nil then
                                if type(v) == "table" and v.r and v.g and v.b then
                                    state[k] = decodeColor(v)
                                elseif k == "menuKey" or k == "toggleKey" then
                                    state[k] = Enum.KeyCode[v] or state[k]
                                else
                                    state[k] = v
                                end
                            end
                        end

                        for _, ref in ipairs(UI_References.Checkboxes) do
                            if state[ref.key] ~= nil then ref.update(state[ref.key]) end
                        end
                        for _, ref in ipairs(UI_References.Sliders) do
                            if state[ref.key] ~= nil then ref.update(state[ref.key]) end
                        end

                        if btnMenuKey then btnMenuKey.Text = "Menu Key: " .. tostring(state.menuKey) end
                        if btnToggleKey then btnToggleKey.Text = "Toggle Key: " .. tostring(state.toggleKey) end

                        for pName, isActive in pairs(state.activePlugins) do
                            if isActive then
                                local folder = "SCEEThub_Plugins"
                                local src = nil
                                if isfile and isfile(folder .. "/" .. pName .. ".lua") then src = readfile(folder .. "/" .. pName .. ".lua") end
                                if src then task.spawn(function() LoadPlugin(pName, src) end) end
                            end
                        end
                        RefreshPluginList()
                        print("[SCEEThub] Config loaded!")
                    end
                end
            end
        end)

        local KeybindPanel = CreatePanel(Row6, "KEYBINDS & MISC", 270, 160)
        CreateButton(KeybindPanel, "Open Bind Menu (Right Side)", function()
            if _G.SCEEThub_OpenBinds then _G.SCEEThub_OpenBinds() end
        end)
        KeybindPanel.Position = UDim2.new(0, 285, 0, 170)

        btnMenuKey = CreateButton(KeybindPanel, "Menu Key: " .. tostring(state.menuKey), function() SetKeybind("menuKey", btnMenuKey) end)
        btnToggleKey = CreateButton(KeybindPanel, "Toggle Key: " .. tostring(state.toggleKey), function() SetKeybind("toggleKey", btnToggleKey) end)

        local OtherPanel = CreatePanel(Row6, "OTHER", 270, 100)
        OtherPanel.Position = UDim2.new(0, 285, 0, 350)
        CreateButton(OtherPanel, "Save to Autoexec", function()
            if writefile then
                local url = _G.SCEEThub_LoaderURL or FALLBACK_URL
                local autoexecCode = string.format("loadstring(game:HttpGet('%s'))()", url)
                local successWrite = pcall(function()
                    if isfolder and not isfolder("autoexec") then makefolder("autoexec") end
                    writefile("autoexec/SCEEThub_AutoLoad.lua", autoexecCode)
                end)
                if successWrite then print("[SCEEThub] Saved to autoexec!") end
            end
        end)
        CreateButton(OtherPanel, "Unload Script", function() if _G.SkeetClose then _G.SkeetClose() end end)
    end

    -- =========================================
    -- 7. X-RAY
    -- =========================================
    local originalTransparencies = {}
    _G.ToggleXRay = function(enabled)
        if enabled then
            for _, obj in pairs(Workspace:GetDescendants()) do
                if obj:IsA("BasePart") and not obj:IsDescendantOf(player.Character) then
                    if obj.Name ~= "Baseplate" and obj.Transparency < 1 and not originalTransparencies[obj] then
                        originalTransparencies[obj] = obj.Transparency
                        obj.Transparency = 0.5
                    end
                end
            end
        else
            for obj, transp in pairs(originalTransparencies) do
                if obj and obj.Parent then obj.Transparency = transp end
            end
            table.clear(originalTransparencies)
        end
    end

    -- =========================================
    -- 8. ESP / AIMBOT
    -- =========================================
    local espObjects   = {}
    local glowObjects  = {}
    local selfHighlight = nil

    local aimCircle = Drawing.new("Circle")
    aimCircle.Thickness = 1
    aimCircle.Color     = Theme.Accent
    aimCircle.Filled    = false
    aimCircle.Visible   = false

    _G.ClearESP = function()
        for _, obj in pairs(espObjects) do
            for k, d in pairs(obj) do
                if k == "Skeleton" then
                    for _, line in ipairs(d) do pcall(function() line:Remove() end) end
                else
                    pcall(function() d:Remove() end)
                end
            end
        end
        table.clear(espObjects)
        for _, h in pairs(glowObjects) do if h then h:Destroy() end end
        table.clear(glowObjects)
    end

    local function PlayHitSound()
        if not state.hitSoundEnabled or not state.hitSoundId then return end
        local s = Instance.new("Sound")
        s.SoundId = state.hitSoundId
        s.Volume = 0.5
        s.Parent = SoundService
        s:Play()
        Debris:AddItem(s, 10)
    end

    local function GetRoot(char)
        return char:FindFirstChild("HumanoidRootPart")
            or char:FindFirstChild("UpperTorso")
            or char:FindFirstChild("Torso")
            or char:FindFirstChild("Head")
    end

    local function IsValidTarget(char, ignoreDead)
        if not char or not char.Parent then return false end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if not hum then return false end
        if ignoreDead and hum.Health <= 0 then return false end
        return true, hum
    end

    local skeletonJoints = {
        {"Head","UpperTorso"},{"Head","Torso"},
        {"UpperTorso","LowerTorso"},
        {"UpperTorso","LeftUpperArm"},{"UpperTorso","RightUpperArm"},
        {"UpperTorso","LeftHand"},{"UpperTorso","RightHand"},
        {"LowerTorso","LeftUpperLeg"},{"LowerTorso","RightUpperLeg"},
        {"LowerTorso","LeftFoot"},{"LowerTorso","RightFoot"},
        {"Torso","Left Arm"},{"Torso","Right Arm"},
        {"Torso","Left Leg"},{"Torso","Right Leg"},
    }

    local function ScanTargets()
        local targets = {}
        local myTeam  = player.Team

        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= player and p.Character then
                local char = p.Character
                local hum = char:FindFirstChildOfClass("Humanoid")
                if hum and (not state.ignoreDead or hum.Health > 0) then
                    if not (state.teamCheck and myTeam and p.Team and p.Team == myTeam) then
                        local root = GetRoot(char)
                        if root then
                            targets[char] = {
                                hum       = hum,
                                root      = root,
                                isPlayer  = true,
                                plr       = p,
                                name      = p.DisplayName or p.Name,
                            }
                        end
                    end
                end
            end
        end

        local scanned = {}
        local function scanContainer(cont)
            if not cont then return end
            for _, obj in ipairs(cont:GetChildren()) do
                if obj:IsA("Model") and not scanned[obj] then
                    scanned[obj] = true
                    if obj ~= player.Character and not Players:GetPlayerFromCharacter(obj) then
                        local hum = obj:FindFirstChildOfClass("Humanoid")
                        if hum and (not state.ignoreDead or hum.Health > 0) then
                            local root = GetRoot(obj)
                            if root then
                                targets[obj] = {
                                    hum      = hum,
                                    root     = root,
                                    isPlayer = false,
                                    name     = obj.Name,
                                }
                            end
                        end
                    end
                end
            end
        end

        scanContainer(Workspace)
        for _, f in ipairs(Workspace:GetChildren()) do
            if f:IsA("Folder") then
                scanContainer(f)
            end
        end

        return targets
    end

    local function HasLOS(cam, fromPos, toPart)
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = {player.Character, toPart.Parent}
        local result = Workspace:Raycast(fromPos, toPart.Position - fromPos, params)
        return result == nil
    end

    local frames, lastTime, fps, ping, hue = 0, tick(), 0, 0, 0



      -- Переменные для ручной прокрутки камеры (fixcam)
    local camYaw, camPitch = 0, 0
    
    table.insert(_connections, UserInputService.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement then
            if state.rageThirdPerson or state.thirdperson then
                -- Крутим камеру мышкой, пока включен 3-ий вид
                camYaw = camYaw - input.Delta.X * 0.15
                camPitch = math.clamp(camPitch - input.Delta.Y * 0.15, -80, 80)
            end
        end
    end))

    table.insert(_connections, RunService.RenderStepped:Connect(function(dt)
        if _closed then return end
        local cam = Workspace.CurrentCamera
        if not cam then return end
        local vs = cam.ViewportSize

        frames = frames + 1
        if tick() - lastTime >= 1 then
            fps = frames; frames = 0; lastTime = tick()
        end
        pcall(function()
            ping = math.floor(game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue())
        end)

        -- ==========================================
        -- ФИКСАЦИЯ КАМЕРЫ ОТ ТРЕТЬЕГО ЛИЦА (INFYIELD FIXCAM)
        -- ==========================================
        if state.rageThirdPerson or state.thirdperson then
            local dist = state.rageThirdPerson and state.rageTP_Dist or state.tpDist
            if player.Character and player.Character:FindFirstChild("HumanoidRootPart") then
                local hrp = player.Character.HumanoidRootPart
                cam.CameraType = Enum.CameraType.Scriptable
                
                -- НЕ БЛОКИРУЕМ МЫШЬ, иначе будет залипание
                UserInputService.MouseBehavior = Enum.MouseBehavior.Default
                
                -- Математика сферической камеры вокруг персонажа
                local startPos = hrp.Position + Vector3.new(0, 2, 0)
                local radYaw = math.rad(camYaw)
                local radPitch = math.rad(camPitch)
                
                local offset = Vector3.new(
                    math.sin(radYaw) * math.cos(radPitch),
                    math.sin(radPitch),
                    math.cos(radYaw) * math.cos(radPitch)
                ) * dist
                
                local camPos = startPos + offset
                cam.CFrame = CFrame.lookAt(camPos, startPos)
            end
        else
            -- Возвращаем всё как было
            if cam.CameraType == Enum.CameraType.Scriptable then
                cam.CameraType = Enum.CameraType.Custom
                UserInputService.MouseBehavior = Enum.MouseBehavior.Default
            end
        end
        -- ==========================================
        -- ==========================================

        if state.rainbowMode and ApplyTheme then
            hue = (hue + dt * 0.2) % 1
            Theme.Accent = Color3.fromHSV(hue, 1, 1)
            ApplyTheme()
        end

        if state.showWatermark and WatermarkText and WatermarkFrame then
            local text = "SCEEThub"
            if state.showFps  then text = text .. string.format(" | FPS: %d", fps) end
            if state.showPing then text = text .. string.format(" | Ping: %dms", ping) end
            WatermarkText.Text = text
            WatermarkText.TextColor3 = Theme.Accent
            WatermarkFrame.BackgroundColor3 = Theme.Panel
            WatermarkFrame.Visible = true
        elseif WatermarkFrame then
            WatermarkFrame.Visible = false
        end

        if aimCircle then
            aimCircle.Visible  = state.rageEnabled
            aimCircle.Position = Vector2.new(vs.X / 2, vs.Y / 2)
            aimCircle.Radius   = state.rageFov
            aimCircle.Color    = Theme.Accent
        end

        if state.fovEnabled then cam.FieldOfView = state.fov end

        if player.Character and state.selfChams then
            if not selfHighlight then
                selfHighlight = Instance.new("Highlight")
                selfHighlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                selfHighlight.Parent = parentGui
            end
            selfHighlight.FillColor        = state.selfColor
            selfHighlight.OutlineColor     = state.selfColor
            selfHighlight.FillTransparency = state.selfTrans
            selfHighlight.Adornee          = player.Character
        elseif selfHighlight then
            selfHighlight:Destroy(); selfHighlight = nil
        end

        local targets = {}
        if state.espEnabled or state.rageEnabled or state.playerChams or state.zombieChams or state.espGlow then
            targets = ScanTargets()
        end

        local currentTargets  = {}
        local closestTarget   = nil
        local closestScore    = math.huge
        local camPos          = cam.CFrame.Position

        for char, info in pairs(targets) do
            local head = char:FindFirstChild("Head")
            if head then
                local dist = (camPos - head.Position).Magnitude
                if dist <= state.espMaxDist then
                    local rootScreen, rootOn  = cam:WorldToViewportPoint(info.root.Position)
                    local headScreen, headOn  = cam:WorldToViewportPoint(head.Position)
                    local camRel              = cam.CFrame:PointToObjectSpace(head.Position)
                    local visible             = rootOn and camRel.Z < 0

                    currentTargets[char] = true

                    if state.rageEnabled and visible then
                        local hitPart = char:FindFirstChild(state.ragePart) or info.root
                        if hitPart then
                            local pScreen = cam:WorldToViewportPoint(hitPart.Position)
                            local sDist   = (Vector2.new(pScreen.X, pScreen.Y) - Vector2.new(vs.X/2, vs.Y/2)).Magnitude
                            if sDist < state.rageFov and sDist < closestScore then
                                local canHit = true
                                if state.rageAutoWall or state.wallCheck then
                                    canHit = HasLOS(cam, camPos, hitPart)
                                end
                                if canHit then
                                    closestScore  = sDist
                                    closestTarget = {char = char, part = hitPart, info = info}
                                end
                            end
                        end
                    end

                    local wantGlow = state.espGlow
                        or (info.isPlayer and state.playerChams)
                        or (not info.isPlayer and state.zombieChams)
                    if wantGlow then
                        if not glowObjects[char] then
                            local hl = Instance.new("Highlight")
                            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                            hl.Adornee   = char
                            hl.Parent    = parentGui
                            glowObjects[char] = hl
                        end
                        local hl = glowObjects[char]
                        hl.FillColor        = state.chamsColor
                        hl.OutlineColor     = state.chamsColor
                        hl.FillTransparency = state.chamsTrans
                        hl.Adornee          = char
                    elseif glowObjects[char] then
                        glowObjects[char]:Destroy(); glowObjects[char] = nil
                    end

                    if state.espEnabled then
                        if not espObjects[char] then
                            espObjects[char] = {
                                Box        = Drawing.new("Square"),
                                Name       = Drawing.new("Text"),
                                Dist       = Drawing.new("Text"),
                                Tracer     = Drawing.new("Line"),
                                HealthText = Drawing.new("Text"),
                                Info       = Drawing.new("Text"),
                                HeadDot    = Drawing.new("Circle"),
                                Skeleton   = {},
                            }
                            local o = espObjects[char]
                            o.Box.Thickness = 1; o.Box.Filled = false
                            o.Name.Size = state.espTextSize; o.Name.Center = true; o.Name.Outline = true
                            o.Dist.Size = state.espTextSize - 2; o.Dist.Center = true; o.Dist.Outline = true
                            o.Tracer.Thickness = 1
                            o.HealthText.Size = state.espTextSize - 2; o.HealthText.Center = true; o.HealthText.Outline = true
                            o.Info.Size = state.espTextSize - 2; o.Info.Center = true; o.Info.Outline = true
                            o.HeadDot.Radius = 4; o.HeadDot.Filled = true
                            for _ = 1, #skeletonJoints do
                                local line = Drawing.new("Line")
                                line.Thickness = 1
                                table.insert(o.Skeleton, line)
                            end
                        end

                        local o  = espObjects[char]
                        local h  = math.max(2000 / math.max(dist, 1), 10)
                        local w  = h / 2
                        local tl = Vector2.new(rootScreen.X - w/2, rootScreen.Y - h/2)

                        o.Box.Position = tl
                        o.Box.Size     = Vector2.new(w, h)
                        o.Box.Visible  = state.espBox and visible
                        o.Box.Color    = state.espColor

                        o.Name.Text     = info.name
                        o.Name.Position = Vector2.new(rootScreen.X, tl.Y - 18)
                        o.Name.Visible  = state.espName and visible
                        o.Name.Color    = Color3.new(1, 1, 1)

                        o.Dist.Text     = string.format("[%d m]", math.floor(dist))
                        o.Dist.Position = Vector2.new(rootScreen.X, tl.Y + h + 2)
                        o.Dist.Visible  = state.espDistance and visible
                        o.Dist.Color    = Color3.fromRGB(200, 200, 200)

                        o.Tracer.From    = Vector2.new(vs.X/2, vs.Y)
                        o.Tracer.To      = Vector2.new(rootScreen.X, rootScreen.Y)
                        o.Tracer.Color   = state.espColor
                        o.Tracer.Visible = state.espTracer and visible

                        if info.hum then
                            o.HealthText.Text     = string.format("%d HP", math.floor(info.hum.Health))
                            o.HealthText.Position = Vector2.new(rootScreen.X, tl.Y + h + 16)
                            o.HealthText.Visible  = state.espHealth and visible
                            o.HealthText.Color    = Color3.fromRGB(255, 100, 100)
                        end

                        local parts = {}
                        if state.espWeapon then
                            local tool = char:FindFirstChildOfClass("Tool")
                            if tool then table.insert(parts, tool.Name) end
                        end
                        if state.espArmor then
                            local armor = 0
                            for _, c in ipairs(char:GetChildren()) do
                                if c:IsA("Accessory") then armor = armor + 1 end
                            end
                            if armor > 0 then table.insert(parts, "ARM " .. armor) end
                        end
                        o.Info.Text     = table.concat(parts, " | ")
                        o.Info.Position = Vector2.new(rootScreen.X, tl.Y + h + 30)
                        o.Info.Visible  = #parts > 0 and visible
                        o.Info.Color    = Color3.fromRGB(255, 200, 100)

                        o.HeadDot.Position = Vector2.new(headScreen.X, headScreen.Y)
                        o.HeadDot.Visible  = state.espHeadDot and headOn and visible
                        o.HeadDot.Color    = state.espColor

                        if state.espSkeleton then
                            for i, conn in ipairs(skeletonJoints) do
                                local a = char:FindFirstChild(conn[1])
                                local b = char:FindFirstChild(conn[2])
                                local line = o.Skeleton[i]
                                if a and b then
                                    local pa, onA = cam:WorldToViewportPoint(a.Position)
                                    local pb, onB = cam:WorldToViewportPoint(b.Position)
                                    if onA and onB and visible then
                                        line.From    = Vector2.new(pa.X, pa.Y)
                                        line.To      = Vector2.new(pb.X, pb.Y)
                                        line.Color   = state.espColor
                                        line.Visible = true
                                    else
                                        line.Visible = false
                                    end
                                else
                                    line.Visible = false
                                end
                            end
                        else
                            for _, line in ipairs(o.Skeleton) do line.Visible = false end
                        end
                    elseif espObjects[char] then
                        local o = espObjects[char]
                        o.Box.Visible = false; o.Name.Visible = false; o.Dist.Visible = false
                        o.Tracer.Visible = false; o.HealthText.Visible = false
                        o.Info.Visible = false; o.HeadDot.Visible = false
                        for _, line in ipairs(o.Skeleton) do line.Visible = false end
                    end
                end
            end
        end

        for char, objs in pairs(espObjects) do
            if not currentTargets[char] or not IsValidTarget(char, true) then
                for k, d in pairs(objs) do
                    if k == "Skeleton" then
                        for _, line in ipairs(d) do pcall(function() line:Remove() end) end
                    else
                        pcall(function() d:Remove() end)
                    end
                end
                espObjects[char] = nil
            end
        end
        for char, hl in pairs(glowObjects) do
            if not currentTargets[char] or not IsValidTarget(char, true) then
                hl:Destroy(); glowObjects[char] = nil
            end
        end

        -- ==========================================
        -- RAGE AIMBOT & ANTI-AIM (КРУТИЛКА)
        -- ==========================================
        

local hvhAA = state.hvh and state.hvh.aaEnabled and state.hvh.aaEnabled()
if state.rageAntiAim and not hvhAA and player.Character and state.rageEnabled then
    local hrp = player.Character:FindFirstChild("HumanoidRootPart")
    if hrp then
        local spinAngle = math.rad(state.rageSpinSpeed) * dt
        hrp.CFrame = hrp.CFrame * CFrame.Angles(0, spinAngle, 0)
    end
end

        -- 2. Аимбот
        if closestTarget then
            local part  = closestTarget.part
            local info  = closestTarget.info
            local aimAt = part.Position

            if state.ragePrediction > 0 and info.root then
                aimAt = aimAt + info.root.AssemblyLinearVelocity * (state.ragePrediction * 0.2)
            end

            local fire = true
            if state.hitChance < 100 then
                fire = math.random(1, 100) <= state.hitChance
            end

            if fire then
                local targetCF = CFrame.lookAt(cam.CFrame.Position, aimAt)
                
                if state.rageMode then
                    cam.CFrame = targetCF
                else
                    local smooth = state.rageSmooth or 0
                    if smooth <= 0 then
                        cam.CFrame = targetCF
                    else
                        cam.CFrame = cam.CFrame:Lerp(targetCF, 1 - smooth)
                    end
                end

                if state.rageAutoFire then
                    VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 1)
                    VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 1)
                    PlayHitSound()
                end
            end
        end
    end))

    -- =========================================
    -- 9. HEARTBEAT
    -- =========================================
    table.insert(_connections, RunService.Heartbeat:Connect(function(dt)
        if _closed then return end

        if state.envBloom then
            local b = Lighting:FindFirstChild("CustomBloom")
            if not b then
                b = Instance.new("BloomEffect", Lighting)
                b.Name = "CustomBloom"
                tag(b)
            end
            b.Intensity = state.bloomIntensity
            b.Size = 24
            b.Threshold = 1
        else
            local b = Lighting:FindFirstChild("CustomBloom")
            if b then b:Destroy() end
        end

        if state.noFog then
            Lighting.FogEnd = 100000
            Lighting.FogStart = 0
            for _, v in pairs(Lighting:GetChildren()) do
                if v:IsA("Atmosphere") then v.Density = 0 end
            end
        end

        if state.disablePostFx then
            for _, fx in pairs(Lighting:GetChildren()) do
                if fx:IsA("PostEffect") and fx.Name ~= "CSGO_Bloom" and fx.Name ~= "CustomBloom" then
                    fx.Enabled = false
                end
            end
        else
            for _, fx in pairs(Lighting:GetChildren()) do
                if fx:IsA("PostEffect") then fx.Enabled = true end
            end
        end

        if state.removeSmoke then
            pcall(function()
                for _, obj in pairs(Workspace:GetDescendants()) do
                    if obj:IsA("BasePart") or obj:IsA("ParticleEmitter") then
                        local n = string.lower(obj.Name)
                        if n:find("smoke") or n:find("flash") or n:find("grenade") then
                            if obj:IsA("BasePart") then obj.Transparency = 1
                            else obj.Enabled = false end
                        end
                    end
                end
            end)
        end

        if state.removeSky and Lighting:FindFirstChild("Sky") then
            Lighting.Sky.Parent = nil
        end

        if player.Character and player.Character:FindFirstChildOfClass("Humanoid") then
            local hum = player.Character.Humanoid
            if state.speedEnabled then hum.WalkSpeed = state.speedValue end
            if state.bhop and hum:GetState() == Enum.HumanoidStateType.Freefall then UserInputService.JumpRequest:Fire() end
            if state.noclip then
                for _, v in pairs(player.Character:GetDescendants()) do
                    if v:IsA("BasePart") then v.CanCollide = false end
                end
            end
            if state.infJump and hum:GetState() == Enum.HumanoidStateType.Freefall then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
        end
    end))

    task.spawn(function()
        while task.wait(1) do
            if _closed then break end
            if state.antiAfk then
                pcall(function() VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.W, false, game); task.wait(0.1); VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.W, false, game) end)
            end
            if state.autoE then
                pcall(function()
                    VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.E, false, game)
                    task.wait(0.1)
                    VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.E, false, game)
                end)
            end
        end
    end)

    -- =========================================
    -- 10. CLOSING & KEYBINDS
    -- =========================================
    Main.BackgroundTransparency = 1
    Main.Position = UDim2.new(0.5, -360, 0.6, -250)
    local introTween = TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
    TweenService:Create(Main, introTween, {Position = UDim2.new(0.5, -360, 0.5, -250), BackgroundTransparency = 0}):Play()
    TweenService:Create(MainScale, TweenInfo.new(0.4, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), {Scale = 1}):Play()

    local function Cleanup()
        if _closed then return end
        _closed = true

        for _, conn in ipairs(_connections) do
            pcall(function() conn:Disconnect() end)
        end
        table.clear(_connections)

        if ScreenGui  then pcall(function() ScreenGui:Destroy()  end); ScreenGui  = nil end
        if LoadingGui then pcall(function() LoadingGui:Destroy() end); LoadingGui = nil end

        CleanOldGuis()

        Lighting.Ambient        = Color3.fromRGB(0, 0, 0)
        Lighting.OutdoorAmbient = Color3.fromRGB(128, 128, 128)
        Lighting.Brightness     = 2
        Lighting.FogEnd         = 100000
        Lighting.FogStart       = 0
        if Workspace.CurrentCamera then
            Workspace.CurrentCamera.FieldOfView = 70
        end

        if player.Character then
            local hum = player.Character:FindFirstChildOfClass("Humanoid")
            if hum then
                hum.WalkSpeed = 16
                hum.JumpPower = 50
            end
            for _, v in pairs(player.Character:GetDescendants()) do
                if v:IsA("BasePart") then v.CanCollide = true end
            end
        end

        if _G.ClearESP    then pcall(_G.ClearESP)    end
        if _G.ToggleXRay  then pcall(_G.ToggleXRay, false) end
        if selfHighlight  then pcall(function() selfHighlight:Destroy() end); selfHighlight = nil end
        if aimCircle      then pcall(function() aimCircle:Remove()      end); aimCircle     = nil end

        for pName in pairs(activePluginInstances) do
            pcall(UnloadPlugin, pName)
        end
    end

    local isClosing = false
    local function CloseMenu()
        if isClosing then return end
        isClosing = true
        local closeTween = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.In)
        TweenService:Create(MainScale, closeTween, {Scale = 0.8}):Play()
        TweenService:Create(Main, closeTween, {BackgroundTransparency = 1}):Play()
        TweenService:Create(MainStroke, closeTween, {Transparency = 1}):Play()
        if Blur then TweenService:Create(Blur, TweenInfo.new(0.3), {Size = 0}):Play() end
        task.wait(0.3)
        Cleanup()
    end
    _G.SkeetClose = CloseMenu

    CloseBtn.MouseButton1Click:Connect(CloseMenu)

    -- BIND MENU (Right Side)
    local bindGui = Instance.new("ScreenGui")
    bindGui.Name = randName()
    bindGui.ResetOnSpawn = false
    bindGui.Parent = parentGui
    tag(bindGui)

    local bindFrame = Instance.new("Frame")
    bindFrame.Size = UDim2.new(0, 200, 0, 400)
    bindFrame.Position = UDim2.new(1, -210, 0.5, -200)
    bindFrame.BackgroundColor3 = Theme.Panel
    bindFrame.Visible = false
    bindFrame.Parent = bindGui

    local bindList = Instance.new("ScrollingFrame")
    bindList.Size = UDim2.new(1, 0, 1, 0)
    bindList.BackgroundTransparency = 1
    bindList.Parent = bindFrame
    Instance.new("UIListLayout", bindList)

    _G.SCEEThub_OpenBinds = function() bindFrame.Visible = not bindFrame.Visible end
    
    local bindButtons = {}

    local function AddBind(name, stateKey)
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, 0, 0, 28)
        btn.BackgroundColor3 = Theme.Background
        btn.TextColor3 = Theme.Text
        btn.Font = Enum.Font.GothamMedium
        btn.TextSize = 12
        btn.Text = name .. " : [None]"
        btn.BorderSizePixel = 0
        btn.Parent = bindList
        
        local stroke = Instance.new("UIStroke", btn)
        stroke.Color = Theme.Border
        
        if state.keybinds[stateKey] then
            btn.Text = name .. " : " .. tostring(state.keybinds[stateKey].key)
        end

        btn.MouseButton1Click:Connect(function()
            btn.Text = "Press any key..."
            local connection
            connection = UserInputService.InputBegan:Connect(function(input, processed)
                if processed then return end
                if input.KeyCode ~= Enum.KeyCode.Unknown then
                    state.keybinds[stateKey] = {
                        key = input.KeyCode,
                        mode = "Hold"
                    }
                    btn.Text = name .. " : " .. tostring(input.KeyCode)
                    connection:Disconnect()
                end
            end)
        end)
        
        table.insert(bindButtons, btn)
    end

    AddBind("Ragebot", "rageEnabled")
    AddBind("ESP", "espEnabled")
    AddBind("Silent Aim", "silentAim")
    AddBind("Rage Mode (Snap)", "rageMode")
    
    ApplyTheme()
    RefreshPluginList()
    SwitchTab("Visuals")

    -- Обработка нажатий биндов и меню
    table.insert(_connections, UserInputService.InputBegan:Connect(function(input, processed)
        if _closed then return end

        if input.KeyCode == Enum.KeyCode.Delete then
            CloseMenu()
            return
        end

        if input.KeyCode == state.menuKey or input.KeyCode == state.toggleKey then
            Main.Visible = not Main.Visible
            return
        end

        if processed then return end

        for stateKey, data in pairs(state.keybinds) do
            if data.key == input.KeyCode then
                state[stateKey] = not state[stateKey]
                for _, ref in ipairs(UI_References.Checkboxes) do
                    if ref.key == stateKey then
                        ref.update(state[stateKey])
                    end
                end
            end
        end
    end))
end)

if not success then warn("[SCEEThub Error]: " .. tostring(errorMessage)) else print("[SCEEThub]: v14.4 UNIVERSAL Loaded.") end
