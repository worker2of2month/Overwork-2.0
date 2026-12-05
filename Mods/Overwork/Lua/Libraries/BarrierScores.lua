-- The seven phase 3.0 rounds at the barrier: the name of each round and the
-- line shown in the action menu before it. The attacks themselves are in
-- Waves/ASGORE_phase3_barrier.lua and Libraries/BarrierForge.lua.
local scores = {
    {"cold_steel", "За спиной Азгора виден свет барьера.", "The barrier glows behind Asgore."},
    {"bellows", "В стекле капсул отражается пламя.", "Flames flicker in the glass of the capsules."},
    {"anvil_tracks", "На камне остались три глубокие царапины.", "Three deep scratches mark the stone."},
    {"honor_guard", "Азгор перехватывает трезубец. Лязг металла разносится по залу.",
     "Asgore shifts his grip. The ring of metal carries through the hall."},
    {"tempered_volley", "От жара воздух дрожит. Свет барьера кажется неровным.",
     "The air shimmers with heat. The light of the barrier wavers."},
    {"hammerfall", "Азгор тяжело дышит. В паузах слышен гул барьера.",
     "Asgore breathes heavily. Between breaths, you hear the barrier hum."},
    {"last_oath", "На миг Азгор оглядывается на шесть душ. Затем снова поднимает трезубец.",
     "Asgore glances back at the six SOULs. Then he raises his trident again."}
}

return {scores = scores}
