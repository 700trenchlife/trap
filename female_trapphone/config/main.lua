Config = {}

Config.PhoneItem = "baddies_phone"
Config.Command = "sellbaddies"
Config.SellDistance = 3.0
Config.OfferInterval = 90000
Config.DealCooldown = 12000
Config.OrderTimeout = 180000
Config.PaymentAccount = "cash"
Config.NegotiationMultiplier = 1.15
Config.DispatchChance = 18
Config.WitnessChance = 12
Config.PoliceJobs = { police = true, sheriff = true }
Config.RequiredPolice = 0
Config.BlockedCustomerMinutes = 30
Config.Debug = false
Config.DatabaseTable = "baddies_trapphone_players"

Config.Products = {
    { name = "weed_bag", label = "Pink Haze", min = 1, max = 3, price = 180, reputation = 0 },
    { name = "coke_bag", label = "Snow Dust", min = 1, max = 2, price = 450, reputation = 20 },
    { name = "meth_bag", label = "Crystal Pop", min = 1, max = 2, price = 350, reputation = 45 }
}

Config.CustomerModels = {
    "a_f_y_hipster_02", "a_f_y_business_02", "a_m_y_hipster_01", "a_m_y_business_01"
}

Config.CustomerVehicles = {
    "blista", "sultan", "oracle", "felon"
}

Config.MeetupAreas = {
    { label = "Strawberry", coords = vector3(288.8, -1282.1, 29.6) },
    { label = "Vespucci", coords = vector3(-1168.7, -1471.9, 4.4) },
    { label = "Mirror Park", coords = vector3(1154.3, -454.3, 66.0) },
    { label = "La Mesa", coords = vector3(817.6, -1028.5, 26.4) }
}

Config.SafeZones = {
    { label = "Mission Row PD", coords = vector3(441.2, -981.9, 30.7), radius = 85.0 },
    { label = "Pillbox Hospital", coords = vector3(307.2, -595.4, 43.3), radius = 75.0 },
    { label = "City Hall", coords = vector3(-545.4, -204.2, 38.2), radius = 65.0 }
}

Config.ReputationLevels = {
    { level = 1, label = "New Face", required = 0, multiplier = 1.0 },
    { level = 2, label = "Known Name", required = 100, multiplier = 1.1 },
    { level = 3, label = "Neighborhood Boss", required = 300, multiplier = 1.25 },
    { level = 4, label = "Untouchable", required = 700, multiplier = 1.45 }
}

Config.Outcomes = {
    scam = { chance = 7, reputation = -12 },
    robbery = { chance = 5, reputation = -20 },
    undercover = { chance = 4, reputation = -8 },
    vip = { chance = 8, reputation = 18 }
}

Config.Dispatch = {
    enabled = true,
    event = "wasabi_mdt:server:addDispatch",
    export = "", -- Set to an export name if your Wasabi MDT build uses one.
    blipTime = 90000
}
