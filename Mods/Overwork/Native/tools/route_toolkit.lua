-- Route bot policy for the phase 2.5 duet moves of Libraries/DuetKit.lua.
-- Load it after the line that defines SEARCH and before route_search.lua:
--   SEARCH = {wave="sixroots", pattern="...", target="king", round=16, reprise=true, souls=true, seed=1}
--   <this file>
--   <route_search.lua>
-- Kit moves publish the spot where a heart is safe (DuetKitGuide) for rings,
-- the bell, the vine whip, the petal storm, the seed ring, walls with gaps,
-- columns, furrows, the ground wave and the combos; the bot already reads
-- their pieces as obstacles, and this hands it the guide as SEARCH.guide, so
-- it steers there while it dodges (see policy() in route_search.lua). The kit
-- only guides a red or yellow heart, so the SOULs keep their own policies.
-- A guide that the wrapper already set still applies when no kit move speaks.
local cfg = assert(SEARCH, "define SEARCH before loading route_toolkit.lua")
local inner = cfg.guide
-- route_search scores each direction by where a quarter second (30 px) of
-- walking would take the heart, so a spot closer than that reads as "stay".
-- Openings are narrower than that: hand it a point 30 px away in the
-- direction of the spot, until the heart is on it.
local reach = 30
cfg.guide = function(frame)
    if DuetKitGuide then
        local x, y = DuetKitGuide()
        if x then
            local dx, dy = x - Player.x, y - Player.y
            local d = math.sqrt(dx * dx + dy * dy)
            if d < 1.5 then return Player.x, Player.y end
            return Player.x + dx * reach / d, Player.y + dy * reach / d
        end
    end
    if inner then return inner(frame) end
end
-- The guide pulls hard enough to cross a soft obstacle (a preview) on the way
-- to the opening, but a live hazard still outweighs it.
cfg.guideWeight = cfg.guideWeight or 3
-- A new wave defines its own guide; forget the last attempt's.
DuetKitGuide = nil
