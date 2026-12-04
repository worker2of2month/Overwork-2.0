function EventPage1()
    -- Across the 320-pixel camera range the 896-pixel panorama shifts 64 world pixels.
    Event.Teleport("ButtressLight", -164 + Misc.cameraX * 0.2, 168)
end
