-- The marker owns its artwork so interrupting the wave also removes the frame.
return function(x, y, width, height, signScale, color)
    local marker = CreateProjectile("empty", x, y, "ArenaClipped")
    marker.SetVar("type", "warning")
    local function part(image, dx, dy, sx, sy)
        local sprite = CreateSprite(image, "ArenaClipped")
        sprite.SetParent(marker.sprite)
        sprite.SetAnchor(0.5, 0.5)
        sprite.MoveTo(dx, dy)
        sprite.Scale(sx, sy)
        sprite.color = color
    end
    for _, sign in ipairs({-1, 1}) do
        part("px", 0, sign * (height / 2 - 1), width, 2)
        part("px", sign * (width / 2 - 1), 0, 2, height)
    end
    part("warning/warning_exclamation", 0, 0, signScale, signScale)
    return marker
end
