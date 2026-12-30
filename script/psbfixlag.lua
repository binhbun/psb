
if not game:IsLoaded() then game.Loaded:Wait() end

local Players = game:GetService("Players")
while not Players.LocalPlayer do task.wait() end
local LocalPlayer = Players.LocalPlayer

local TARGET_FPS = 30 
local LINK = "https://discord.gg/d27HpZz22g"

shared.PSB_Agreed = shared.PSB_Agreed or false

local function runFix()
    local Lighting  = game:GetService("Lighting")
    local Workspace = workspace

    if TARGET_FPS ~= 0 and type(setfpscap) == "function" then
        pcall(setfpscap, TARGET_FPS)
    end

    local function isSky(v)
        return v:IsA("Sky") or v:IsA("Atmosphere") or v:IsA("Clouds")
    end
    local function removeSky(v)
        if isSky(v) then task.defer(function() pcall(v.Destroy, v) end) end
    end
    for _, v in ipairs(Lighting:GetChildren()) do removeSky(v) end
    Lighting.ChildAdded:Connect(removeSky)
    local terrain = Workspace:FindFirstChildOfClass("Terrain")
    if terrain then
        for _, v in ipairs(terrain:GetChildren()) do removeSky(v) end
        terrain.ChildAdded:Connect(removeSky)
    end

    local FX_CLASSES = {
        ParticleEmitter = true, Trail = true, Beam = true, Fire = true,
        Smoke = true, Sparkles = true, Highlight = true, Explosion = true
    }
    local BODY_NAMES = {
        Head = true, Torso = true, ["Left Arm"] = true, ["Right Arm"] = true,
        ["Left Leg"] = true, ["Right Leg"] = true, UpperTorso = true,
        LowerTorso = true, HumanoidRootPart = true, Handle = true
    }
    local PROTECT_WORDS = {
        "fruit","chest","drop","coin","beli","money","item","pickup","portal",
        "teleport","door","lever","pad","spawn","shop","npc","quest","board",
        "sign","island","sea","map","town","castle","ship","house","cafe",
        "forest","desert","snow","dock","port","gate","bridge","mountain",
        "cave","tower","arena","mansion","dojo","temple","fort","boat","sword",
        "gun","tool","weapon","body","arm","leg","head","torso","player"
    }

    local function hasProtectedWord(name)
        local l = name:lower()
        for _, w in ipairs(PROTECT_WORDS) do
            if l:find(w, 1, true) then return true end
        end
        return false
    end

    local function killFx(v)
        if not v.Parent then return end
        pcall(function()
            if v:IsA("ParticleEmitter") then
                v.Enabled = false
                v:Clear()
            elseif v:IsA("Explosion") then
                v.BlastPressure = 0
                v.BlastRadius = 0
            else
                v.Enabled = false
            end
            v:Destroy()
        end)
    end

    local function isInsideStaticMap(part)
        local anc, depth = part.Parent, 0
        while anc and anc ~= Workspace and depth < 5 do
            if anc:IsA("Model") then
                if anc:FindFirstChildOfClass("Humanoid") then return false end
                local n = 0
                for _, d in ipairs(anc:GetChildren()) do
                    if d:IsA("BasePart") and d.Anchored and d.CanCollide then
                        n += 1
                        if n >= 4 then return true end
                    end
                end
            end
            anc = anc.Parent
            depth += 1
        end
        return false
    end

    local function isProtectedPart(part)
        if BODY_NAMES[part.Name] then return true end
        if part:FindFirstAncestorOfClass("Tool")
        or part:FindFirstAncestorOfClass("Accessory")
        or part:FindFirstAncestorOfClass("Accoutrement") then
            return true
        end
        local anc, depth = part.Parent, 0
        while anc and anc ~= Workspace and depth < 3 do
            if anc:FindFirstChildOfClass("Humanoid") and part.CanCollide then
                return true
            end
            if hasProtectedWord(anc.Name) then return true end
            anc = anc.Parent
            depth += 1
        end
        if hasProtectedWord(part.Name) then return true end
        if part:FindFirstChildOfClass("ProximityPrompt") then return true end
        return isInsideStaticMap(part)
    end

    local function isSkillPart(part)
        if not part:IsA("BasePart") or part:IsA("Terrain") then return false end
        if part.CanCollide or isProtectedPart(part) then return false end
        local mat = part.Material
        local glow = mat == Enum.Material.Neon
            or mat == Enum.Material.ForceField
            or mat == Enum.Material.Glass
        if part.Massless then return true end
        if glow and part.Transparency < 1 then return true end
        if (part:IsA("MeshPart") or part:FindFirstChildOfClass("SpecialMesh"))
        and part.Size.Magnitude >= 4 then
            return true
        end
        return not part.Anchored and part.Transparency < 1 and part.Size.Magnitude >= 3
    end

    local function isSkillModel(obj)
        if obj == LocalPlayer.Character then return false end
        if obj:FindFirstChildOfClass("Humanoid") then return false end
        if obj:FindFirstChildOfClass("ProximityPrompt") then return false end
        if hasProtectedWord(obj.Name) then return false end
        local solid, skill, total = 0, 0, 0
        for _, d in ipairs(obj:GetDescendants()) do
            if d:IsA("BasePart") then
                total += 1
                if d.Anchored and d.CanCollide then
                    solid += 1
                    if solid >= 2 then return false end
                elseif isSkillPart(d) then
                    skill += 1
                end
            end
        end
        return total > 0 and skill >= total * 0.7
    end

    local WANTED = {
        Part = true, MeshPart = true, WedgePart = true,
        TrussPart = true, Model = true, Folder = true
    }

    local function process(v)
        if not v.Parent then return end
        local cls = v.ClassName
        if FX_CLASSES[cls] then
            killFx(v)
        elseif cls == "Model" or cls == "Folder" then
            if isSkillModel(v) then v:Destroy() end
        elseif WANTED[cls] then
            if isSkillPart(v) then v:Destroy() end
        end
    end

    local queue, head, tail = {}, 1, 0
    Workspace.DescendantAdded:Connect(function(v)
        if FX_CLASSES[v.ClassName] or WANTED[v.ClassName] then
            tail += 1
            queue[tail] = v
        end
    end)
    game:GetService("RunService").Heartbeat:Connect(function()
        local start = os.clock()
        while head <= tail and os.clock() - start < 0.002 do
            local v = queue[head]
            queue[head] = nil
            head += 1
            pcall(process, v)
        end
        if head > tail then head, tail = 1, 0 end
    end)

    task.spawn(function()
        while task.wait(1) do
            local d = Workspace:FindFirstChild("Debris")
            if d then
                for _, v in ipairs(d:GetChildren()) do pcall(v.Destroy, v) end
            end
        end
    end)

    for i, v in ipairs(Workspace:GetDescendants()) do
        if FX_CLASSES[v.ClassName] or WANTED[v.ClassName] then
            pcall(process, v)
        end
        if i % 250 == 0 then task.wait() end
    end
end

local function startAutoRerun()
    local lastJobId = game.JobId
    task.spawn(function()
        while task.wait(2) do
            local ok, currentJobId = pcall(function() return game.JobId end)
            if ok and currentJobId ~= lastJobId then
                lastJobId = currentJobId
                if shared.PSB_Agreed then
                    task.wait(3)
                    pcall(runFix)
                end
            end
        end
    end)
end

if shared.PSB_Agreed then
    task.spawn(function()
        task.wait(3)
        pcall(runFix)
    end)
end
startAutoRerun()

local parent = (type(gethui) == "function" and gethui())
    or LocalPlayer:WaitForChild("PlayerGui")

local old = parent:FindFirstChild("PSB_Dialog")
if old then old:Destroy() end

local function new(class, props, par)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    o.Parent = par
    return o
end

local gui = new("ScreenGui", {
    Name = "PSB_Dialog", ResetOnSpawn = false, DisplayOrder = 999
}, parent)

local box = new("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(340, 210),
    BackgroundColor3 = Color3.fromRGB(22, 24, 32),
    BorderSizePixel = 0
}, gui)
new("UICorner", { CornerRadius = UDim.new(0, 14) }, box)
new("UIStroke", { Color = Color3.fromRGB(0, 190, 255), Thickness = 2 }, box)

local function label(y, h, text, size, color)
    return new("TextLabel", {
        Position = UDim2.fromOffset(16, y),
        Size = UDim2.new(1, -32, 0, h),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        Text = text, TextSize = size, TextWrapped = true,
        TextColor3 = color or Color3.new(1, 1, 1)
    }, box)
end

local function button(x, w, text, color)
    local b = new("TextButton", {
        Position = UDim2.new(x, 0, 1, -54),
        Size = UDim2.new(w, 0, 0, 40),
        BackgroundColor3 = color, BorderSizePixel = 0,
        Font = Enum.Font.GothamBold, TextSize = 16,
        Text = text, TextColor3 = Color3.new(1, 1, 1)
    }, box)
    new("UICorner", { CornerRadius = UDim.new(0, 8) }, b)
    return b
end

label(12, 30, "PSB GAMING", 24, Color3.fromRGB(0, 190, 255))
local msg = label(48, 90,
    "Bạn có muốn tối ưu FPS,\nXoá Mây Trời, Hiệu ứng, Chiêu 3D\nđể giảm lag không?", 16)

local yes = button(0.06, 0.41, "Đồng ý", Color3.fromRGB(30, 160, 80))
local no  = button(0.53, 0.41, "Không", Color3.fromRGB(190, 60, 60))

no.Activated:Connect(function()
    shared.PSB_Agreed = false
    gui:Destroy()
end)

yes.Activated:Connect(function()
    if not yes.Visible then return end
    yes.Visible, no.Visible = false, false
    msg.Text = "Đang xử lý, vui lòng chờ..."

    shared.PSB_Agreed = true 

    local ok, err = pcall(runFix)
    if not ok then warn("PSB GAMING:", err) end

    msg.Text = ok
        and ("Đã xoá thành công, đừng quên vào nhóm.\nCập nhật bản update thường xuyên.\nDiscord: " .. LINK)
        or "Có lỗi xảy ra. Nhấn F9 để xem chi tiết."

    local close = button(0.53, 0.41, "Đóng", Color3.fromRGB(80, 85, 100))
    close.Activated:Connect(function()
        gui.Enabled = false
    end)

    if ok and type(setclipboard) == "function" then
        local copy = button(0.06, 0.41, "Copy link", Color3.fromRGB(88, 101, 242))
        copy.Activated:Connect(function()
            pcall(setclipboard, LINK)
            copy.Text = "Đã copy!"
        end)
    else
        close.Position = UDim2.new(0.295, 0, 1, -54)
    end
end)
