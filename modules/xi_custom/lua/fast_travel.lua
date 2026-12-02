-----------------------------------
-- xi_custom: faster base movement speed
--
-- Proof of the custom-server pipeline for milestone 3: a small, easily reverted mechanic change.
-- Retail base speed is 50 (5 yalms/s). 63 is about 26 percent faster, under the server's
-- map.SPEED_LIMIT cap of 80.
--
-- Revert: delete the xi_custom line from server/modules/init.txt and restart the map container.
-----------------------------------
require('modules/module_utils')
-----------------------------------
local m = Module:new('xi_custom_fast_travel')

m:addOverride('xi.player.onGameIn', function(player, firstLogin, zoning)
    super(player, firstLogin, zoning)

    player:setBaseSpeed(63)

    if not zoning then
        player:printToPlayer(string.format('xi_custom: base movement speed %d (retail 50)', player:getBaseSpeed()), xi.msg.channel.SYSTEM_3)
    end
end)
