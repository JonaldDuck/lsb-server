-----------------------------------
-- xi_custom: the !xi command, which the replacement client drives from its UI.
--
--   !xi mount                        Toggle a chocobo. Works anywhere, with no key item, level,
--                                    zone or recast checks.
--   !xi hp                           List registered home points. Replies "xi:hp 11,12,14".
--   !xi warp <index>                 Warp to a registered home point, for free, while standing at
--                                    one (like retail's home point menu).
--   !xi job <JOB> <level> [SUB] [l]  GM: change jobs, cap skills, refill HP and MP.
--   !xi gear                         GM: a weapon for the main job, plus leather armor.
--   !xi tp                           GM: set TP to 3000.
--
-- Lines meant for the client start with "xi:"; it reads and hides them.
-----------------------------------
require('modules/module_utils')
require('scripts/globals/teleports')
-----------------------------------
local homepoints = require('modules/xi_custom/lua/xi_homepoint_data')

-- How close to a home point's position you must stand to use it (yalms).
local homepointReach = 8

-- Test weapons by main job. Low-level gear, so any job level 30 or more can equip it.
local jobWeapons =
{
    [xi.job.WAR] = { xi.item.BUTTERFLY_AXE },
    [xi.job.MNK] = { xi.item.CESTI },
    [xi.job.WHM] = { xi.item.MYTHRIL_ROD },
    [xi.job.BLM] = { xi.item.ASH_STAFF },
    [xi.job.RDM] = { xi.item.MYTHRIL_SWORD },
    [xi.job.THF] = { xi.item.MYTHRIL_DAGGER },
    [xi.job.PLD] = { xi.item.MYTHRIL_SWORD },
    [xi.job.DRK] = { xi.item.MYTHRIL_ZAGHNAL },
    [xi.job.BST] = { xi.item.TABARZIN },
    [xi.job.BRD] = { xi.item.MYTHRIL_DAGGER },
    [xi.job.RNG] = { xi.item.MYTHRIL_KUKRI, xi.item.POWER_BOW, xi.item.IRON_ARROW },
    [xi.job.SAM] = { xi.item.UCHIGATANA },
    [xi.job.NIN] = { xi.item.WAKIZASHI },
    [xi.job.DRG] = { xi.item.LANCE },
    [xi.job.SMN] = { xi.item.ASH_STAFF },
    [xi.job.BLU] = { xi.item.MYTHRIL_SWORD },
    [xi.job.COR] = { xi.item.KRIS },
    [xi.job.PUP] = { xi.item.KATARS },
    [xi.job.DNC] = { xi.item.KRIS },
    [xi.job.SCH] = { xi.item.ASH_STAFF },
    [xi.job.GEO] = { xi.item.MAPLE_WAND },
    [xi.job.RUN] = { xi.item.MYTHRIL_CLAYMORE },
}

local armor =
{
    xi.item.LEATHER_BANDANA,
    xi.item.LEATHER_VEST,
    xi.item.LEATHER_GLOVES,
    xi.item.LEATHER_TROUSERS,
    xi.item.LEATHER_HIGHBOOTS,
}

-- The home point the player is standing at in this zone, if any.
local function homepointHere(player)
    local zoneId = player:getZoneID()
    for index, hp in pairs(homepoints) do
        if hp[5] == zoneId then
            local dx = player:getXPos() - hp[1]
            local dz = player:getZPos() - hp[3]
            if math.sqrt(dx * dx + dz * dz) <= homepointReach then
                return index
            end
        end
    end

    return nil
end

local channel = xi.msg.channel.SYSTEM_3

-- Subcommands: (player, args...) handlers. `gm` ones need a GM level above 0.
local subcommands =
{
    mount =
    {
        run = function(player)
            if player:hasStatusEffect(xi.effect.MOUNTED) then
                player:delStatusEffect(xi.effect.MOUNTED)
                return
            end

            if player:isDead() or player:isInEvent() then
                player:printToPlayer(string.format('You cannot mount right now (animation %d).', player:getAnimation()), channel)
                return
            end

            -- Mounting drops out of combat.
            if player:getAnimation() == xi.animation.ATTACK then
                player:disengage()
            end

            player:addStatusEffect(xi.effect.MOUNTED, { power = xi.mount.CHOCOBO, origin = player, silent = true })
        end,
    },

    hp =
    {
        run = function(player)
            local known = {}
            for index = 0, 121 do
                if
                    homepoints[index] and
                    player:hasTeleport(xi.teleport.type.HOMEPOINT, index % 32, math.floor(index / 32))
                then
                    table.insert(known, tostring(index))
                end
            end

            local here = homepointHere(player)
            player:printToPlayer(string.format('xi:hp %s here=%s', table.concat(known, ','), here and tostring(here) or '-'), channel)
        end,
    },

    warp =
    {
        run = function(player, arg)
            local index = tonumber(arg)
            local dest  = index and homepoints[index]
            if dest == nil then
                player:printToPlayer(string.format('No home point %s.', tostring(arg)), channel)
                return
            end

            local here = homepointHere(player)
            if here == nil then
                player:printToPlayer('Stand at a home point to warp.', channel)
                return
            end

            if here == index then
                player:printToPlayer('You are already at that home point.', channel)
                return
            end

            -- Standing at one counts as touching it, as in retail.
            player:addTeleport(xi.teleport.type.HOMEPOINT, here % 32, math.floor(here / 32))

            if not player:hasTeleport(xi.teleport.type.HOMEPOINT, index % 32, math.floor(index / 32)) then
                player:printToPlayer('You have not registered that home point yet.', channel)
                return
            end

            if player:hasStatusEffect(xi.effect.MOUNTED) then
                player:delStatusEffectSilent(xi.effect.MOUNTED)
            end

            player:setPos(dest[1], dest[2], dest[3], dest[4], dest[5])
        end,
    },

    job =
    {
        gm  = true,
        run = function(player, mainName, level, subName, subLevel)
            local mainJob = mainName and xi.job[string.upper(mainName)]
            local lv      = tonumber(level) or player:getMainLvl()
            if mainJob == nil or mainJob == xi.job.NONE or lv < 1 or lv > 99 then
                player:printToPlayer('!xi job <JOB> <level> [SUB] [level], e.g. !xi job WAR 75 NIN 37', channel)
                return
            end

            if player:getPet() then
                player:despawnPet()
            end

            player:changeJob(mainJob)
            player:setLevel(lv)

            local subJob = subName and xi.job[string.upper(subName)]
            if subJob and subJob ~= mainJob and subJob ~= xi.job.NONE then
                player:changesJob(subJob)
                player:setsLevel(tonumber(subLevel) or math.floor(lv / 2))
            end

            -- Weapon skills unlock by skill level, so cap skills for the new level.
            player:capAllSkills()
            player:setHP(player:getMaxHP())
            player:setMP(player:getMaxMP())
            player:printToPlayer(string.format('Now %s %d / sub level %d, skills capped.', string.upper(mainName), player:getMainLvl(), player:getSubLvl()), channel)
        end,
    },

    gear =
    {
        gm  = true,
        run = function(player)
            local items = {}
            for _, id in ipairs(jobWeapons[player:getMainJob()] or {}) do
                table.insert(items, id)
            end

            for _, id in ipairs(armor) do
                table.insert(items, id)
            end

            for _, id in ipairs(items) do
                if not player:hasItem(id) then
                    player:addItem(id)
                end

                player:equipItem(id)
            end

            player:printToPlayer(string.format('Equipped up to %d items; anything your job or level cannot wear stays in your bag.', #items), channel)
        end,
    },

    tp =
    {
        gm  = true,
        run = function(player)
            player:setTP(3000)
        end,
    },
}

xi.module.registerCommand('xi',
{
    cmdprops =
    {
        permission = 0,
        parameters = 'sssss',
    },

    onTrigger = function(player, sub, a, b, c, d)
        local entry = sub and subcommands[sub]
        if entry == nil or (entry.gm and player:getGMLevel() == 0) then
            player:printToPlayer('!xi mount | hp | warp <index> | job <JOB> <lv> [SUB] [lv] | gear | tp', channel)
            return
        end

        entry.run(player, a, b, c, d)
    end,
})
