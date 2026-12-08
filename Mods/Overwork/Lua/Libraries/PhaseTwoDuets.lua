-- The same terrain changes hands twice: the partner opens, a SOUL changes how
-- that space can be used, then the pair attack the player's route through it.
-- A cyan, orange or yellow SOUL stays on for that closing attack: one more
-- front to dash through, brands that chase the sliding heart, or flower buds
-- the heart can shoot before they open. Duets whose SOUL reshapes the box hand
-- the heart a second colour for the closing instead.
-- Each duet lives in its own file, Libraries/Duet<Name>.lua; shared helpers
-- are in Libraries/DuetCommon.lua. The order of the fight is the encounter's
-- phaseTwoSoulKeys.
return {
    afterimage = require("DuetAfterimage"),
    vents = require("DuetVents"),
    hedge = require("DuetHedge"),
    switchback = require("DuetSwitchback"),
    scythes = require("DuetScythes"),
    fuse = require("DuetFuse"),
    bloom = require("DuetBloom"),
    iris = require("DuetIris"),
    volley = require("DuetVolley"),
    weave = require("DuetWeave"),
    ring = require("DuetRing"),
    thicket = require("DuetThicket"),
    canopy = require("DuetCanopy"),
    pyre = require("DuetPyre"),
    tempest = require("DuetTempest"),
    concord = require("DuetConcord"),
}
