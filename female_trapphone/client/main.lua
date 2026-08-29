local ESX = exports["es_extended"]:getSharedObject()
local uiOpen = false
local trackedOrder
local customerPed
local saleInProgress = false

--- Remove the active customer ped and reset exchange state
local function cleanupCustomer()
    if customerPed and DoesEntityExist(customerPed) then
        SetEntityAsMissionEntity(customerPed, true, true)
        pcall(function()
            exports.ox_target:removeLocalEntity(customerPed, "baddies_customer")
        end)
        DeleteEntity(customerPed)
    end

    customerPed = nil
    saleInProgress = false
end

local function notify(message)
    if GetResourceState("ox_lib") == "started" and lib then
        lib.notify({ description = message, type = "inform" })
        return
    end

    ESX.ShowNotification(message)
end

local function closePhone()
    uiOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = "close" })
end

local function isSafe(coords)
    for i = 1, #Config.SafeZones do if #(coords - Config.SafeZones[i].coords) <= Config.SafeZones[i].radius then return true end end
    return false
end

local function loadModel(model)
    local hash = type(model) == "number" and model or joaat(model)
    if not IsModelInCdimage(hash) or not IsModelValid(hash) then return nil end

    RequestModel(hash)
    local timeout = GetGameTimer() + 10000
    while not HasModelLoaded(hash) do
        Wait(50)
        if GetGameTimer() >= timeout then return nil end
    end

    return hash
end

local function getSpawnCoords(order)
    local angle = math.random() * math.pi * 2
    local distance = math.random(18, 24)
    local spawnX = order.coords.x + math.cos(angle) * distance
    local spawnY = order.coords.y + math.sin(angle) * distance
    local spawnZ = order.coords.z + 50.0

    RequestCollisionAtCoord(spawnX, spawnY, order.coords.z)
    local collisionTimeout = GetGameTimer() + 3000
    while not HasCollisionLoadedAroundEntity(PlayerPedId()) and GetGameTimer() < collisionTimeout do
        Wait(50)
    end

    local foundGround, groundZ = GetGroundZFor_3dCoord(spawnX, spawnY, spawnZ, false)
    if foundGround then
        spawnZ = groundZ
    else
        spawnZ = order.coords.z
    end

    return vector3(spawnX, spawnY, spawnZ)
end

local function createCustomer(order)
    cleanupCustomer()

    if not order or not order.coords or not Config.CustomerModels or #Config.CustomerModels == 0 then
        notify("This deal has no valid meetup location")
        return
    end

    local playerPed = PlayerPedId()
    local model = loadModel(Config.CustomerModels[math.random(#Config.CustomerModels)])
    if not model then
        notify("The customer model could not be loaded")
        return
    end

    local spawnCoords = getSpawnCoords(order)
    customerPed = CreatePed(4, model, spawnCoords.x, spawnCoords.y, spawnCoords.z, 0.0, false, false)
    SetModelAsNoLongerNeeded(model)

    if not DoesEntityExist(customerPed) then
        customerPed = nil
        notify("The customer could not reach the meetup")
        return
    end

    SetEntityAsMissionEntity(customerPed, true, true)
    SetEntityInvincible(customerPed, true)
    SetBlockingOfNonTemporaryEvents(customerPed, true)
    SetPedKeepTask(customerPed, true)
    TaskGoToEntity(customerPed, playerPed, -1, 2.0, 1.0, 0, 0)

    exports.ox_target:addLocalEntity(customerPed, {
        { name = "baddies_customer", icon = "fa-solid fa-handshake", label = "Make exchange", distance = 2.4,
            canInteract = function()
                return not saleInProgress and trackedOrder ~= nil and not isSafe(GetEntityCoords(PlayerPedId()))
            end,
            onSelect = function()
                if saleInProgress or not trackedOrder or not customerPed or not DoesEntityExist(customerPed) then return end

                saleInProgress = true
                TaskTurnPedToFaceEntity(customerPed, playerPed, 1000)
                TaskStartScenarioInPlace(playerPed, "WORLD_HUMAN_STAND_MOBILE", 0, true)
                Wait(1800)
                ClearPedTasks(playerPed)
                TriggerServerEvent("baddies_phone:server:completeSale", trackedOrder.id)
            end }
    })

    notify(("Customer incoming at %s for %sx %s"):format(order.area or "the meetup", order.quantity, order.productLabel))
end

RegisterNetEvent("baddies_phone:client:open", function(snapshot)
    uiOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = "open", data = snapshot })
end)

RegisterNetEvent("baddies_phone:client:refresh", function(snapshot) SendNUIMessage({ action = "data", data = snapshot }) end)
RegisterNetEvent("baddies_phone:client:offer", function(offer) SendNUIMessage({ action = "offer", data = offer }); notify("New customer offer received") end)
RegisterNetEvent("baddies_phone:client:trackOrder", function(order) trackedOrder = order; SendNUIMessage({ action = "track", data = order }); SetNewWaypoint(order.coords.x, order.coords.y) end)
RegisterNetEvent("baddies_phone:client:dealResult", function(outcome, snapshot)
    cleanupCustomer()
    trackedOrder = nil
    SendNUIMessage({ action = "result", outcome = outcome, data = snapshot })
end)
RegisterNetEvent("baddies_phone:client:spawnCustomer", function(order)
    if not order or not order.id or not order.coords then
        notify("The customer location could not be found")
        return
    end

    trackedOrder = order
    SetNewWaypoint(order.coords.x, order.coords.y)
    createCustomer(order)
end)

RegisterCommand(Config.Command, function()
    if isSafe(GetEntityCoords(PlayerPedId())) then notify("Street selling is not available in this safe zone") return end
    TriggerServerEvent("baddies_phone:server:streetSale")
end, false)

RegisterNUICallback("close", function(_, cb) closePhone(); cb("ok") end)
RegisterNUICallback("offerAction", function(data, cb) TriggerServerEvent("baddies_phone:server:offerAction", data.id, data.action); cb("ok") end)
RegisterNUICallback("requestOffer", function(_, cb) TriggerServerEvent("baddies_phone:server:requestOffer"); cb("ok") end)
RegisterNUICallback("track", function(data, cb) if data.coords then SetNewWaypoint(data.coords.x, data.coords.y) end; cb("ok") end)

CreateThread(function()
    while true do
        Wait(Config.OfferInterval)
        if uiOpen then TriggerServerEvent("baddies_phone:server:requestOffer") end
    end
end)

AddEventHandler("onResourceStop", function(resourceName)
    if resourceName ~= GetCurrentResourceName() then return end
    cleanupCustomer()
end)

-- Order expiration is validated server-side because os.time is unavailable in the client runtime.
