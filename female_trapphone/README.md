# Baddies Trap Phone

A female-focused ESX Legacy street-dealing phone resource using ox_inventory, ox_target, ox_lib, and an optional Wasabi MDT adapter.

## Installation

1. Place this folder at `resources/[custom]/baddies_trap_phone`.
2. Ensure `oxmysql` is installed and started, then add `ensure baddies_trap_phone` after `es_extended`, `ox_inventory`, `ox_target`, `ox_lib`, and `oxmysql` in `server.cfg`.
3. Add the `baddies_phone` item and configured product items (`weed_bag`, `coke_bag`, `meth_bag`) to your ox_inventory item definitions.
4. Ensure the ESX item `baddies_phone` is usable by ESX, or bridge your inventory's use-item action to `esx:useItem`.
5. If needed, change `Config.Dispatch.event` or `Config.Dispatch.export` to match your Wasabi MDT version.

## Usage

- Use the `baddies_phone` item to open the phone.
- Click **Request a deal**, then accept, negotiate, decline, block, or track offers.
- Use `/sellbaddies` to start a nearby NPC street sale.
- Configure products, safe zones, police jobs, outcomes, prices, reputation, cooldowns, dispatch, and the persistence table in `config/main.lua`.
- Reputation, total earnings, and sold quantity are stored by ESX identifier and survive reconnects and server restarts.

All payouts, item removal, order ownership, distance checks, cooldowns, and outcomes are validated server-side.
