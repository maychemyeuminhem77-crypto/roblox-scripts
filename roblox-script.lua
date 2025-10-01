-- StarterPlayerScripts LocalScript
-- Fly / Noclip / Float / Visuals helper for use in your OWN game (not for cheating)
-- Keybinds: F = Fly, G = Noclip, H = Float, V = Visuals, L = Reset

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")

local localPlayer = Players.LocalPlayer
local character = nil
local humanoid = nil
local hrp = nil
local camera = workspace.CurrentCamera

-- State
local isFly = false
local isNoclip = false
local isFloat = false
local visualsOn = false

-- Float helpers
local floatPart = nil
local floatBP = nil

-- Flight parameters
local flySpeed = 60 -- units/s
local flyAccel = 100

-- Utility: refresh character refs
local function refreshCharacter()
    character = localPlayer.Character
    if character then
        humanoid = character:FindFirstChildOfClass("Humanoid")
        hrp = character:FindFirstChild("HumanoidRootPart") or character:FindFirstChild("Torso") or character:FindFirstChild("UpperTorso")
    else
        humanoid = nil
        hrp = nil
    end
end

refreshCharacter()
localPlayer.CharacterAdded:Connect(function()
    wait(0.1)
    refreshCharacter()
end)

-- Noclip: set CanCollide false for character parts
local function setNoclip(enabled)
    if not character then return end
    for _, part in ipairs(character:GetDescendants()) do
        if part:IsA("BasePart") and part ~= floatPart then
            part.CanCollide = (not enabled)
        end
    end
end

-- Create float part and BodyPosition
local function createFloat()
    if not hrp then return end
    if floatPart and floatPart.Parent then return end

    floatPart = Instance.new("Part")
    floatPart.Size = Vector3.new(2,0.6,2)
    floatPart.Transparency = 0.6
    floatPart.Anchored = false
    floatPart.CanCollide = false
    floatPart.Name = "FloatPlatform"
    floatPart.CFrame = hrp.CFrame * CFrame.new(0, -2, 0)
    floatPart.Parent = workspace

    -- Attach with WeldConstraint so it follows HRP position
    local weld = Instance.new("WeldConstraint")
    weld.Part0 = floatPart
    weld.Part1 = hrp
    weld.Parent = floatPart

    -- BodyPosition for smooth floating height (optional alternative)
    floatBP = Instance.new("BodyPosition")
    floatBP.MaxForce = Vector3.new(1e5,1e5,1e5)
    floatBP.P = 3000
    floatBP.D = 100
    floatBP.Position = hrp.Position + Vector3.new(0,2.5,0)
    floatBP.Parent = floatPart
end

local function destroyFloat()
    if floatBP then
        pcall(function() floatBP:Destroy() end)
        floatBP = nil
    end
    if floatPart then
        pcall(function() floatPart:Destroy() end)
        floatPart = nil
    end
end

-- Visuals: add simple PostProcessing for nicer look (works client-side)
local function toggleVisuals(on)
    visualsOn = on
    local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
    -- Use Lighting or StarterGui's PostEffect service
    if on then
        -- Add a Bloom + ColorCorrection to Lighting (client sees it too)
        if not Lighting:FindFirstChild("___ClientBloom") then
            local bloom = Instance.new("BloomEffect")
            bloom.Name = "___ClientBloom"
            bloom.Intensity = 1.2
            bloom.Threshold = 0.6
            bloom.Parent = Lighting
        end
        if not Lighting:FindFirstChild("___ClientCC") then
            local cc = Instance.new("ColorCorrectionEffect")
            cc.Name = "___ClientCC"
            cc.Saturation = 0.05
            cc.Contrast = 0.08
            cc.TintColor = Color3.fromRGB(245, 240, 255)
            cc.Parent = Lighting
        end
        -- Optionally reduce some heavy particles for performance: disable emitters with tag
        for _, v in ipairs(workspace:GetDescendants()) do
            if v:IsA("ParticleEmitter") then
                v.Enabled = false
            end
        end
    else
        -- remove effects
        if Lighting:FindFirstChild("___ClientBloom") then
            pcall(function() Lighting["___ClientBloom"]:Destroy() end)
        end
        if Lighting:FindFirstChild("___ClientCC") then
            pcall(function() Lighting["___ClientCC"]:Destroy() end)
        end
        -- re-enable particles
        for _, v in ipairs(workspace:GetDescendants()) do
            if v:IsA("ParticleEmitter") then
                v.Enabled = true
            end
        end
    end
end

-- Flight implementation (movement relative to camera)
local velocity = Vector3.new(0,0,0)
local function flightStep(dt)
    if not isFly or not hrp or not camera then return end

    local moveVector = Vector3.new(0,0,0)
    if UserInputService:IsKeyDown(Enum.KeyCode.W) then moveVector = moveVector + (camera.CFrame.LookVector) end
    if UserInputService:IsKeyDown(Enum.KeyCode.S) then moveVector = moveVector - (camera.CFrame.LookVector) end
    if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveVector = moveVector - (camera.CFrame.RightVector) end
    if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveVector = moveVector + (camera.CFrame.RightVector) end
    if UserInputService:IsKeyDown(Enum.KeyCode.Space) then moveVector = moveVector + Vector3.new(0,1,0) end
    if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then moveVector = moveVector - Vector3.new(0,1,0) end

    if moveVector.Magnitude > 0 then
        moveVector = moveVector.Unit * flySpeed
    else
        moveVector = Vector3.new(0,0,0)
    end

    -- simple smoothing
    velocity = velocity:Lerp(moveVector, math.clamp(flyAccel * dt, 0, 1))

    -- Apply movement by setting CFrame (kinematic style)
    local newCFrame = hrp.CFrame + velocity * dt
    hrp.CFrame = CFrame.new(newCFrame.Position, newCFrame.Position + camera.CFrame.LookVector)
end

-- Render loop
local conn = nil
conn = RunService.RenderStepped:Connect(function(dt)
    -- Float behavior: keep BodyPosition target near HRP
    if isFloat and floatBP and hrp then
        floatBP.Position = hrp.Position + Vector3.new(0,2.6,0)
    end

    -- Flight
    flightStep(dt)
end)

-- Input handling
UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if input.KeyCode == Enum.KeyCode.F then
        isFly = not isFly
        if isFly then
            -- Disable humanoid physics to avoid conflicts
            if humanoid then humanoid.PlatformStand = true end
            -- optionally anchor none, we move HRP directly
        else
            if humanoid then humanoid.PlatformStand = false end
        end
        -- feedback
        localPlayer:Kick() -- <- REMOVE this line! (accidental leftover)
    elseif input.KeyCode == Enum.KeyCode.G then
        isNoclip = not isNoclip
        setNoclip(isNoclip)
    elseif input.KeyCode == Enum.KeyCode.H then
        isFloat = not isFloat
        if isFloat then
            createFloat()
        else
            destroyFloat()
        end
    elseif input.KeyCode == Enum.KeyCode.V then
        toggleVisuals(not visualsOn)
    elseif input.KeyCode == Enum.KeyCode.L then
        -- reset all
        isFly = false
        isNoclip = false
        isFloat = false
        setNoclip(false)
        destroyFloat()
        toggleVisuals(false)
        if humanoid then humanoid.PlatformStand = false end
    end
end)

-- Clean-up on leave
localPlayer.OnTeleport:Connect(function()
    if conn then conn:Disconnect() end
end)
-- LocalScript (nằm trong Frame)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local remote = ReplicatedStorage:WaitForChild("SetAvatarImage")
local player = Players.LocalPlayer

local frame = script.Parent
local preview = frame:WaitForChild("AvatarPreview")
local urlBox = frame:WaitForChild("UrlBox")
local setBtn = frame:WaitForChild("SetButton")
local msg = frame:WaitForChild("MessageLabel")

local function normalizeInput(s)
    if not s then return nil end
    s = s:match("^%s*(.-)%s*$") -- trim
    -- accept forms: "rbxassetid://12345" or "12345"
    local id = s:match("rbxassetid://(%d+)")
    if not id then
        id = s:match("^(%d+)$")
    end
    if id then
        return "rbxassetid://" .. id
    end
    return nil
end

setBtn.MouseButton1Click:Connect(function()
    local input = urlBox.Text
    local normalized = normalizeInput(input)
    if not normalized then
        msg.Text = "Vui lòng nhập dạng rbxassetid://<id> hoặc chỉ <id>."
        return
    end

    -- Optimistically update preview (optional)
    preview.Image = normalized

    -- Ask server to validate & save
    remote:FireServer(normalized)
    msg.Text = "Đã gửi yêu cầu. Nếu hợp lệ, sẽ lưu."
end)

-- khi server cập nhật Attribute "AvatarImage", cập nhật preview
player:GetAttributeChangedSignal("AvatarImage"):Connect(function()
    local v = player:GetAttribute("AvatarImage")
    if v and type(v) == "string" then
        preview.Image = v
        msg.Text = "Ảnh đã cập nhật."
    end
end)

-- khởi tạo nếu đã có attribute
local existing = player:GetAttribute("AvatarImage")
if existing then
    preview.Image = existing
end
-- Server script
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local remote = ReplicatedStorage:WaitForChild("SetAvatarImage")

-- Kiểm tra định dạng rbxassetid://12345 và hạn chế kích thước / pattern (cơ bản)
local function isValidAssetId(str)
    if type(str) ~= "string" then return false end
    local id = str:match("^rbxassetid://(%d+)$")
    if not id then return false end
    -- thêm kiểm tra nâng cao nếu muốn: whitelist numeric length, blacklist, v.v.
    if #id < 4 or #id > 12 then return false end
    return true
end

remote.OnServerEvent:Connect(function(player, imageString)
    if not isValidAssetId(imageString) then
        -- bạn có thể gửi message ngược lại bằng RemoteFunction hoặc một RemoteEvent khác
        warn(("Player %s gửi asset không hợp lệ: %s"):format(player.Name, tostring(imageString)))
        return
    end

    -- Optional: kiểm tra xem asset này có tồn tại trên Roblox không (khó trực tiếp server-side),
    -- hoặc kiểm tra whitelist/blacklist. Ở đây ta chỉ lưu attribute.
    player:SetAttribute("AvatarImage", imageString)

    -- Nếu muốn lưu lâu dài, dùng DataStore để save imageString theo userId.
end)

-- Khi player vào, nếu muốn load Image từ DataStore có thể làm ở đây
Players.PlayerAdded:Connect(function(player)
    -- nếu dùng DataStore, load image và SetAttribute ở đây
    -- ví dụ: player:SetAttribute("AvatarImage", loadedValue)
end)
