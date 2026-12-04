-- The original forty lines are the story timeline. Shorter fights keep the
-- choice about the six souls, the message through the glass and the last stand.
local opening = {
    {1, 2, 3, 7, 9, 15, 16, 18, 19, 20},
    {1, 2, 3, 4, 5, 7, 9, 10, 12, 14, 15, 16, 18, 19, 20}
}
local second = {21, 22, 24, 25, 27, 29, 31, 32, 33, 34, 36, 37, 38, 39, 40}

return function(difficulty)
    local first = opening[difficulty]
    if not first then
        return {exhaustedAt = 20, finaleAt = 40, maxTier = 5, storyHit = function(hit) return hit end}
    end
    return {
        exhaustedAt = #first, finaleAt = #first + #second, maxTier = difficulty == 1 and 2 or 4,
        storyHit = function(hit)
            if hit == 0 then return 0 end
            return first[hit] or second[hit - #first]
        end
    }
end
