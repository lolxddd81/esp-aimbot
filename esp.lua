-- SWILL Roblox Silent Aim + ESP v4.1
-- Только для локального отображения, не видно другим игрокам

local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Camera = workspace.CurrentCamera
local Mouse = LocalPlayer:GetMouse()

-- Настройки Silent Aim
local SILENT_AIM_ENABLED = true
local SILENT_AIM_KEY = Enum.UserInputType.MouseButton2
local FOV_RADIUS = 120  -- Радиус круга FOV в пикселях
local FOV_VISIBLE = true
local AUTO_LOCK = true  -- Автоматическая привязка к ближайшему к курсору игроку
local BONE_SELECTION = "Head"  -- "Head", "Torso", "HumanoidRootPart"
local SMOOTHNESS = 0.7

-- Настройки ESP (Drawing API - видно только вам)
local ESP_ENABLED = true
local SHOW_BOX = true
local SHOW_TRACER = true
local SHOW_NAMES = true
local SHOW_HEALTH = true
local SHOW_DISTANCE = true
local MAX_DISTANCE = 1000

-- Глобальные переменные
local target = nil
local aiming = false
local espObjects = {}
local connections = {}

-- Создаем FOV круг (только для вас)
local fovCircle = Drawing.new("Circle")
fovCircle.Visible = FOV_VISIBLE
fovCircle.Radius = FOV_RADIUS
fovCircle.Color = Color3.fromRGB(255, 0, 0)
fovCircle.Thickness = 2
fovCircle.Transparency = 0.7
fovCircle.Position = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)

-- Функция для получения ближайшего игрока в FOV
function getClosestPlayerInFOV()
    local closestPlayer = nil
    local closestDistance = FOV_RADIUS
    
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and player.Character then
            local character = player.Character
            local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
            local head = character:FindFirstChild("Head")
            
            if humanoidRootPart then
                local screenPos, onScreen = Camera:WorldToViewportPoint(humanoidRootPart.Position)
                if onScreen then
                    local mousePos = Vector2.new(Mouse.X, Mouse.Y)
                    local screenPoint = Vector2.new(screenPos.X, screenPos.Y)
                    local distance = (mousePos - screenPoint).Magnitude
                    
                    if distance < closestDistance then
                        closestDistance = distance
                        closestPlayer = player
                    end
                end
            end
        end
    end
    
    return closestPlayer
end

-- Silent Aim функция: перенаправляет выстрелы на цель
function silentAimHook()
    local oldNamecall
    oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
        local method = getnamecallmethod()
        local args = {...}
        
        if SILENT_AIM_ENABLED and aiming and target and target.Character then
            -- Перехватываем методы связанные с выстрелами/лучами
            if method == "FireServer" or method == "InvokeServer" then
                if tostring(self):find("Remote") or tostring(self):find("Replicated") then
                    -- Меняем параметры на направление к цели
                    local targetPart = target.Character:FindFirstChild(BONE_SELECTION) or target.Character:FindFirstChild("Head")
                    if targetPart then
                        -- Подменяем направление в аргументах
                        for i, arg in ipairs(args) do
                            if typeof(arg) == "Ray" then
                                local origin = arg.Origin
                                local direction = (targetPart.Position - origin).Unit
                                args[i] = Ray.new(origin, direction * 1000)
                            elseif typeof(arg) == "Vector3" then
                                -- Если аргумент - вектор направления
                                args[i] = (targetPart.Position - Camera.CFrame.Position).Unit
                            end
                        end
                    end
                end
            end
        end
        
        return oldNamecall(self, unpack(args))
    end)
end

-- Создание ESP через Drawing API (видно только вам)
function createESP(player)
    if not player.Character then return end
    
    local espTable = {}
    
    -- Бокс
    espTable.box = Drawing.new("Square")
    espTable.box.Visible = false
    espTable.box.Color = Color3.fromRGB(255, 50, 50)
    espTable.box.Thickness = 2
    espTable.box.Filled = false
    
    -- Трейсер
    espTable.tracer = Drawing.new("Line")
    espTable.tracer.Visible = false
    espTable.tracer.Color = Color3.fromRGB(255, 100, 100)
    espTable.tracer.Thickness = 1
    
    -- Имя
    espTable.name = Drawing.new("Text")
    espTable.name.Visible = false
    espTable.name.Color = Color3.fromRGB(255, 255, 255)
    espTable.name.Size = 16
    espTable.name.Font = 2
    espTable.name.Outline = true
    
    -- Дистанция
    espTable.distance = Drawing.new("Text")
    espTable.distance.Visible = false
    espTable.distance.Color = Color3.fromRGB(200, 200, 255)
    espTable.distance.Size = 14
    espTable.distance.Font = 2
    espTable.distance.Outline = true
    
    -- Хилбар
    espTable.healthBar = Drawing.new("Square")
    espTable.healthBarOutline = Drawing.new("Square")
    espTable.healthBar.Visible = false
    espTable.healthBar.Filled = true
    espTable.healthBarOutline.Visible = false
    espTable.healthBarOutline.Filled = false
    espTable.healthBarOutline.Color = Color3.fromRGB(0, 0, 0)
    espTable.healthBarOutline.Thickness = 2
    
    espObjects[player] = espTable
    
    local connection = RunService.RenderStepped:Connect(function()
        if not player.Character or not player.Character:FindFirstChild("HumanoidRootPart") then
            removeESP(player)
            return
        end
        
        local character = player.Character
        local humanoid = character:FindFirstChild("Humanoid")
        local rootPart = character:FindFirstChild("HumanoidRootPart")
        local head = character:FindFirstChild("Head")
        
        if not rootPart or not head then return end
        
        local screenPos, onScreen = Camera:WorldToViewportPoint(rootPart.Position)
        local headScreenPos = Camera:WorldToViewportPoint(head.Position)
        
        if onScreen and ESP_ENABLED then
            -- Бокс
            if SHOW_BOX then
                local height = (headScreenPos.Y - screenPos.Y) * 2
                local width = height / 2
                espTable.box.Size = Vector2.new(width, height)
                espTable.box.Position = Vector2.new(screenPos.X - width/2, screenPos.Y - height/2)
                espTable.box.Visible = true
            else
                espTable.box.Visible = false
            end
            
            -- Трейсер
            if SHOW_TRACER then
                espTable.tracer.From = Vector2.new(Camera.ViewportSize.X/2, Camera.ViewportSize.Y)
                espTable.tracer.To = Vector2.new(screenPos.X, screenPos.Y)
                espTable.tracer.Visible = true
            else
                espTable.tracer.Visible = false
            end
            
            -- Имя и дистанция
            local distance = (LocalPlayer.Character.HumanoidRootPart.Position - rootPart.Position).Magnitude
            if SHOW_NAMES then
                espTable.name.Text = player.Name
                espTable.name.Position = Vector2.new(screenPos.X, screenPos.Y - 60)
                espTable.name.Visible = true
            end
            
            if SHOW_DISTANCE then
                espTable.distance.Text = math.floor(distance) .. " studs"
                espTable.distance.Position = Vector2.new(screenPos.X, screenPos.Y - 40)
                espTable.distance.Visible = true
            end
            
            -- Хилбар
            if SHOW_HEALTH and humanoid then
                local healthPercent = humanoid.Health / humanoid.MaxHealth
                local barWidth = 50
                local barHeight = 4
                local barX = screenPos.X - barWidth/2
                local barY = screenPos.Y - 80
                
                espTable.healthBarOutline.Size = Vector2.new(barWidth, barHeight)
                espTable.healthBarOutline.Position = Vector2.new(barX, barY)
                espTable.healthBarOutline.Visible = true
                
                espTable.healthBar.Size = Vector2.new(barWidth * healthPercent, barHeight)
                espTable.healthBar.Position = Vector2.new(barX, barY)
                espTable.healthBar.Color = Color3.fromRGB(
                    255 * (1 - healthPercent),
                    255 * healthPercent,
                    0
                )
                espTable.healthBar.Visible = true
            else
                espTable.healthBar.Visible = false
                espTable.healthBarOutline.Visible = false
            end
        else
            espTable.box.Visible = false
            espTable.tracer.Visible = false
            espTable.name.Visible = false
            espTable.distance.Visible = false
            espTable.healthBar.Visible = false
            espTable.healthBarOutline.Visible = false
        end
    end)
    
    table.insert(connections, connection)
end

-- Удаление ESP
function removeESP(player)
    if espObjects[player] then
        for _, drawing in pairs(espObjects[player]) do
            drawing:Remove()
        end
        espObjects[player] = nil
    end
end

-- Инициализация ESP для всех игроков
for _, player in ipairs(Players:GetPlayers()) do
    if player ~= LocalPlayer then
        createESP(player)
    end
end

-- Обработка новых игроков
Players.PlayerAdded:Connect(function(player)
    if player ~= LocalPlayer then
        player.CharacterAdded:Connect(function()
            wait(1)
            createESP(player)
        end)
    end
end)

-- Обработка выхода игроков
Players.PlayerRemoving:Connect(function(player)
    removeESP(player)
end)

-- Управление Silent Aim
UserInputService.InputBegan:Connect(function(input)
    if input.UserInputType == SILENT_AIM_KEY then
        aiming = true
        if AUTO_LOCK then
            target = getClosestPlayerInFOV()
        end
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == SILENT_AIM_KEY then
        aiming = false
        target = nil
    end
end)

-- Основной цикл Silent Aim
RunService.RenderStepped:Connect(function()
    -- Обновление позиции FOV круга
    fovCircle.Position = Vector2.new(Mouse.X, Mouse.Y)
    
    -- Автопоиск цели в FOV
    if AUTO_LOCK and aiming then
        target = getClosestPlayerInFOV()
    end
    
    -- Отображение информации о цели
    if target and target.Character then
        fovCircle.Color = Color3.fromRGB(0, 255, 0)  -- Зеленый при наличии цели
    else
        fovCircle.Color = Color3.fromRGB(255, 0, 0)  -- Красный без цели
    end
end)

-- Активация Silent Aim хука
spawn(function()
    wait(2)
    silentAimHook()
end)

-- Горячие клавиши
UserInputService.InputBegan:Connect(function(input)
    if input.KeyCode == Enum.KeyCode.Insert then
        ESP_ENABLED = not ESP_ENABLED
        fovCircle.Visible = not fovCircle.Visible
    end
    
    if input.KeyCode == Enum.KeyCode.Delete then
        SILENT_AIM_ENABLED = not SILENT_AIM_ENABLED
    end
end)

print("[SWILL] Silent Aim + ESP активирован")
print("Insert - Вкл/Выкл ESP и FOV круг")
print("Delete - Вкл/Выкл Silent Aim")
print("ПКМ - Активация Silent Aim")
