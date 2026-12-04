-- Flowey sends the player through two openings. Asgore first marks the
-- openings with his trident, then alternates between them on the return.
return function(a, kingFirst)
    local side = kingFirst and 1 or -1
    local gate = side * 56
    local stakes = a.difficulty == 1 and {-gate} or {-gate, gate}
    -- The opening stakes frame the centre. The flower marks the starting
    -- position once, so leaving it early lets the first volley pass behind.
    a.footprint(a.mark(1.7), 0.92)
    if kingFirst then
        a.spears(stakes, false, 1, 0.94)
        a.wait(1.05)
        a.cue("flower", 2.8)
        a.bloom(-gate, -46, 0.18)
    else
        a.bloom(-gate, -46, -0.18)
        a.wait(1.05)
        a.cue("king", 2.8)
        a.spears(stakes, false, 1, 0.94)
    end
    a.wait(1.22)
    a.cue("flower", 2.4)
    a.hedgeRow(side, 23 * side, 0.91)
    a.wait(0.55)
    a.cue("king", 2.1)
    a.spears({-23 * side, -54 * side}, true, -side, 0.85)
    a.wait(2.05)

    -- The shield exchange ends with an unshielded stroke that catches the
    -- row where the player last stood, with enough warning to leave it.
    a.soul("kindness")
    local row = a.clamp(Player.y, -59, 59)
    a.cue("king", 2.3)
    local lanes = {row}
    if a.difficulty >= 2 then lanes[#lanes + 1] = row - 40 * side end
    if a.difficulty == 4 then lanes[#lanes + 1] = row + 40 * side end
    a.spears(lanes, true, side, 0.92)
    a.wait(0.48)
    a.cue("flower", 2.6)
    a.returning(-side * 103, 39 * side, math.atan(Player.y - 39 * side, Player.x + side * 103))
    a.wait(1.23)
    a.cue("king", 2.4)
    a.diagonal(-side)
    a.wait(2.0)
    a.soul("relay")

    -- The horizontal gate turns upright. Leave the old row, pass through
    -- the lit gap and parry the king as he reaches the same opening.
    a.cue("flower", 2.5)
    a.hedgeRow(-side, gate, 1.0, true)
    a.wait(0.34)
    a.cue("king", 2.3)
    a.spears({-gate}, false, 1, 0.90)
    a.wait(1.73)
    a.blueTrident(true)

    -- The last three exchanges speed up. Each bud blooms on the previous
    -- footprint as the next staff stroke lights up in the other axis.
    for pass = 1, math.ceil(a.maxTier / 2) do
        local mark = a.mark(2.1)
        local across = pass % 2 == 1
        a.cue("flower", 1.8)
        a.footprint(mark, 0.78)
        if pass > 1 then
            a.root(not across, across and mark.x or mark.y)
        end
        a.wait(0.28)
        a.cue("king", 2.0)
        local lane = across and a.clamp(mark.y, -58, 58) or a.clamp(mark.x, -122, 122)
        local doubleStrike = a.difficulty == 4 or (a.difficulty == 3 and pass > 1)
        a.spears(doubleStrike and {lane, lane + side * 40} or {lane}, across, side, 0.85)
        a.wait(1.50 - pass * 0.10)
        side = -side
    end
    -- The last two lances occupy the original stakes. The open strip
    -- between them leads through the returning thorns.
    a.cue("flower", 2.8)
    a.hedgeRow(side, 0, 0.90, true)
    a.wait(0.35)
    a.cue("king", 2.4)
    a.spears(stakes, false, 1, 0.88)
    a.wait(0.68)
    -- Turn the final gap ninety degrees after the lances have marked its sides.
    a.cue("flower", 1.8)
    a.hedgeRow(-side, 21 * side, 0.77)
    a.wait(2.14)
end
