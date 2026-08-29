local ESX = exports["es_extended"]:getSharedObject()
local playerData = {}
local orders = {}
local nextOrderId = 0

local function createDefaultData()
    return { reputation = 0, earnings = 0, sold = 0, blocked = {} }
end

--- Load a player's persistent trap-phone statistics from the database
--- @param source number The server player ID
--- @return table|nil data The loaded player data
local function loadData(source)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return nil end

    local row = MySQL.single.await(("SELECT reputation, earnings, sold FROM `%s` WHERE identifier = ?"):format(Config.DatabaseTable), { xPlayer.identifier })
    local data = createDefaultData()
    data.identifier = xPlayer.identifier
    if row then
        data.reputation = tonumber(row.reputation) or 0
        data.earnings = tonumber(row.earnings) or 0
        data.sold = tonumber(row.sold) or 0
    end

    playerData[source] = data
    return data
end

--- Get loaded player data, loading it from the database when necessary
--- @param source number The server player ID
--- @return table|nil data The player's persistent data
local function getData(source)
    if playerData[source] then return playerData[source] end
    return loadData(source)
end

--- Persist a player's trap-phone statistics using their ESX identifier
--- @param source number The server player ID
--- @return boolean success Whether the database write succeeded
local function saveData(source)
    local xPlayer = ESX.GetPlayerFromId(source)
    local data = playerData[source]
    local identifier = data and data.identifier or xPlayer and xPlayer.identifier
    if not identifier or not data then return false end

    local affected = MySQL.update.await(([[
        INSERT INTO `%s` (identifier, reputation, earnings, sold)
        VALUES (?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE
            reputation = VALUES(reputation),
            earnings = VALUES(earnings),
            sold = VALUES(sold)
    ]]):format(Config.DatabaseTable), {
        identifier,
        math.floor(data.reputation),
        math.floor(data.earnings),
        math.floor(data.sold)
    })

    return affected ~= nil
end

local function getLevel(reputation)
    local selected = Config.ReputationLevels[1]
    for i = 1, #Config.ReputationLevels do
        if reputation >= Config.ReputationLevels[i].required then selected = Config.ReputationLevels[i] end
    end
    return selected
end

local function countItem(xPlayer, name)
    local item = xPlayer.getInventoryItem(name)
    return item and item.count or 0
end

local function isNearSafeZone(coords)
    for i = 1, #Config.SafeZones do
        if #(coords - Config.SafeZones[i].coords) <= Config.SafeZones[i].radius then return true end
    end
    return false
end

local function sendDispatch(source, reason, coords)
    if not Config.Dispatch.enabled or isNearSafeZone(coords) then return end
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return end
    local ped = GetPlayerPed(source)
    local vehicle = GetVehiclePedIsIn(ped, false)
    local description = ("Trap phone activity: %s"):format(reason)
    local payload = {
        title = "Suspicious Trap Phone Activity",
        description = description,
        coords = { x = coords.x, y = coords.y, z = coords.z },
        jobs = { "police", "sheriff" },
        suspect = xPlayer.getName(),
        vehicle = vehicle ~= 0 and GetDisplayNameFromVehicleModel(GetEntityModel(vehicle)) or "On foot",
        plate = vehicle ~= 0 and GetVehicleNumberPlateText(vehicle) or "N/A",
        duration = Config.Dispatch.blipTime
    }
    if Config.Dispatch.export ~= "" and GetResourceState("wasabi_mdt") == "started" then
        exports["wasabi_mdt"][Config.Dispatch.export](payload)
    else
        TriggerEvent(Config.Dispatch.event, payload)
    end
end

local function buildSnapshot(source)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return nil end
    local data = getData(source)
    local inventory = {}
    for i = 1, #Config.Products do
        local product = Config.Products[i]
        inventory[#inventory + 1] = { name = product.name, label = product.label, count = countItem(xPlayer, product.name) }
    end
    local active = {}
    for id, order in pairs(orders) do
        if order.source == source and order.status == "active" then active[#active + 1] = order end
    end
    return { reputation = data.reputation, earnings = data.earnings, sold = data.sold, level = getLevel(data.reputation), inventory = inventory, orders = active }
end

local function createOffer(source)
    local data = getData(source)
    local productChoices = {}
    for i = 1, #Config.Products do
        if data.reputation >= Config.Products[i].reputation then productChoices[#productChoices + 1] = Config.Products[i] end
    end
    if #productChoices == 0 then return end
    local product = productChoices[math.random(#productChoices)]
    local quantity = math.random(product.min, product.max)
    local area = Config.MeetupAreas[math.random(#Config.MeetupAreas)]
    nextOrderId = nextOrderId + 1
    orders[nextOrderId] = {
        id = nextOrderId, source = source, customer = ("Customer %02d"):format(math.random(10, 99)), product = product.name,
        productLabel = product.label, quantity = quantity, price = product.price * quantity,
        area = area.label, coords = area.coords, status = "offer", expires = os.time() + math.floor(Config.OrderTimeout / 1000)
    }
    TriggerClientEvent("baddies_phone:client:offer", source, orders[nextOrderId])
end

CreateThread(function()
    MySQL.query.await(([[
        CREATE TABLE IF NOT EXISTS `%s` (
            identifier VARCHAR(100) NOT NULL,
            reputation INT NOT NULL DEFAULT 0,
            earnings BIGINT NOT NULL DEFAULT 0,
            sold INT NOT NULL DEFAULT 0,
            PRIMARY KEY (identifier)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]]):format(Config.DatabaseTable))
end)

AddEventHandler("esx:playerLoaded", function(playerId)
    loadData(playerId)
end)

ESX.RegisterUsableItem(Config.PhoneItem, function(source)
    local snapshot = buildSnapshot(source)
    if snapshot then TriggerClientEvent("baddies_phone:client:open", source, snapshot) end
end)

ESX.RegisterServerCallback("baddies_phone:server:snapshot", function(source, cb)
    cb(buildSnapshot(source))
end)

RegisterNetEvent("baddies_phone:server:requestOffer", function()
    local source = source
    if ESX.GetPlayerFromId(source) then createOffer(source) end
end)

RegisterNetEvent("baddies_phone:server:offerAction", function(orderId, action)
    local source = source
    local order = orders[tonumber(orderId)]
    if not order or order.source ~= source or order.status ~= "offer" or order.expires < os.time() then return end
    if action == "decline" or action == "block" then
        order.status = "declined"
        if action == "block" then getData(source).blocked[order.customer] = os.time() + Config.BlockedCustomerMinutes * 60 end
        TriggerClientEvent("baddies_phone:client:refresh", source, buildSnapshot(source))
        return
    end
    if action == "accept" or action == "negotiate" then
        order.status = "active"
        if action == "negotiate" then order.price = math.floor(order.price * Config.NegotiationMultiplier) end
        TriggerClientEvent("baddies_phone:client:trackOrder", source, order)
        TriggerClientEvent("baddies_phone:client:spawnCustomer", source, order)
        TriggerClientEvent("baddies_phone:client:refresh", source, buildSnapshot(source))
    end
end)

RegisterNetEvent("baddies_phone:server:completeSale", function(orderId, targetNetId)
    local source = source
    local order = orders[tonumber(orderId)]
    local xPlayer = ESX.GetPlayerFromId(source)
    if not order or not xPlayer or order.source ~= source or order.status ~= "active" then return end
    if GetGameTimer() - (order.lastAction or 0) < Config.DealCooldown then return end
    order.lastAction = GetGameTimer()
    if #(GetEntityCoords(GetPlayerPed(source)) - order.coords) > 80.0 then return end
    if countItem(xPlayer, order.product) < order.quantity then xPlayer.showNotification("You do not have enough product") return end
    local outcome = "success"
    local roll = math.random(1, 100)
    if roll <= Config.Outcomes.undercover.chance then outcome = "undercover"
    elseif roll <= Config.Outcomes.undercover.chance + Config.Outcomes.robbery.chance then outcome = "robbery"
    elseif roll <= Config.Outcomes.undercover.chance + Config.Outcomes.robbery.chance + Config.Outcomes.scam.chance then outcome = "scam"
    elseif roll <= 100 and math.random(1, 100) <= Config.Outcomes.vip.chance then outcome = "vip" end
    if outcome == "success" or outcome == "vip" then
        xPlayer.removeInventoryItem(order.product, order.quantity)
        local multiplier = outcome == "vip" and 1.35 or getLevel(getData(source).reputation).multiplier
        local payout = math.floor(order.price * multiplier)
        if Config.PaymentAccount == "bank" then xPlayer.addAccountMoney("bank", payout) else xPlayer.addMoney(payout) end
        getData(source).earnings = getData(source).earnings + payout
        getData(source).sold = getData(source).sold + order.quantity
        getData(source).reputation = getData(source).reputation + (outcome == "vip" and Config.Outcomes.vip.reputation or 10)
        xPlayer.showNotification(("Sale complete: $%s (%s)"):format(payout, outcome == "vip" and "VIP bonus" or "clean deal"))
    else
        getData(source).reputation = getData(source).reputation + Config.Outcomes[outcome].reputation
        xPlayer.showNotification(outcome == "undercover" and "The buyer was undercover. Move!" or "The deal went bad")
        if outcome == "undercover" or math.random(1, 100) <= Config.DispatchChance then sendDispatch(source, outcome, GetEntityCoords(GetPlayerPed(source))) end
    end
    order.status = "complete"
    saveData(source)
    TriggerClientEvent("baddies_phone:client:dealResult", source, outcome, buildSnapshot(source))
end)

RegisterNetEvent("baddies_phone:server:streetSale", function()
    local source = source
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return end
    local data = getData(source)
    if data.cooldown and data.cooldown > os.time() then return xPlayer.showNotification("Your network needs a minute") end
    data.cooldown = os.time() + 20
    local product
    for i = 1, #Config.Products do if countItem(xPlayer, Config.Products[i].name) >= Config.Products[i].min then product = Config.Products[i] break end end
    if not product then return xPlayer.showNotification("You have nothing sellable") end
    nextOrderId = nextOrderId + 1
    local playerCoords = GetEntityCoords(GetPlayerPed(source))
    local quantity = math.min(countItem(xPlayer, product.name), product.max)
    orders[nextOrderId] = {
        id = nextOrderId, source = source, customer = "Street contact", product = product.name,
        productLabel = product.label, quantity = quantity, price = product.price * quantity,
        area = "Your location", coords = playerCoords, status = "active",
        expires = os.time() + math.floor(Config.OrderTimeout / 1000)
    }
    TriggerClientEvent("baddies_phone:client:spawnCustomer", source, orders[nextOrderId])
end)

AddEventHandler("playerDropped", function()
    local playerId = source
    saveData(playerId)
    playerData[playerId] = nil
end)

AddEventHandler("onResourceStop", function(resourceName)
    if resourceName ~= GetCurrentResourceName() then return end

    for playerId in pairs(playerData) do
        saveData(playerId)
    end
end)
