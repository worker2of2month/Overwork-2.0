function EventPage0()
    local left = GetRealGlobal("shop_exit_frame")
    if not left then return end
    assert(Audio.storecue=="menumove")
    local pos = Event.GetPosition("Player")
    assert(Time.frameCount - left >= 20 and Time.frameCount - left <= 22, "shop exit fade")
    assert(pos[1] == 347 and pos[2] == 769 and Event.GetDirection("Player") == 2)
    assert(Misc.cameraY == 0 and Player.GetGold() == 40 and Inventory.IsItemInTheInventory("Starfait"))
    assert(Player.GetLevel() == 5 and Player.GetDEF() == 10)
    local start = Time.frameCount
    local actions, checks = {}, {}
    local frame = 26  -- The player can open ITEM once the map is visible again.
    local function press(...)
        actions[frame] = {...}
        frame = frame + 1
    end
    local function selectRow(row)
        press("Menu")
        press("Confirm")
        for i = 2, row do press("Down") end
        press("Confirm")
    end
    local dialogs = 0
    _G.OnTextAdvance = function(t, finished)
        if not finished then
            assert(t.lineCount() == 1 and t.GetTextWidth() > 0)
            dialogs = dialogs + 1
        end
    end
    local function dismiss(check)
        frame = frame + 6
        press("Cancel")
        frame = frame + 2
        press("Confirm")
        frame = frame + 4
        checks[frame] = check
        frame = frame + 1
    end

    -- Right wins over Confirm in the action row. INFO must leave the Starfait intact.
    selectRow(1)
    press("Right", "Confirm")
    press("Confirm")
    dismiss(function() assert(dialogs == 1 and Player.GetHP() == 2 and Inventory.GetItemCount() == 4) end)
    selectRow(1)
    press("Confirm")
    dismiss(function() assert(dialogs == 2 and Player.GetHP() == 16 and Inventory.GetItemID("Starfait") == -1) end)
    selectRow(1)
    press("Confirm")
    dismiss(function() assert(dialogs == 3 and Inventory.GetItemID("Testing Dog") == 1) end)
    selectRow(2)
    press("Confirm")
    dismiss(function() assert(Player.GetWeapon() == "Empty Gun" and Player.GetWeaponATK() == 12 and Inventory.GetItemID("Stick") == 3) end)
    selectRow(2)
    press("Confirm")
    dismiss(function()
        assert(Player.GetArmor() == "Cowboy Hat" and Player.GetArmorDEF() == 12 and Inventory.GetItemID("Bandage") == 3)
        assert(Player.GetATK() == 18 and Player.GetDEF() == 10)
    end)
    selectRow(1)
    press("Left")
    press("Confirm")
    dismiss(function()
        assert(dialogs == 6 and Inventory.GetItemCount() == 2 and Inventory.GetItemID("Testing Dog") == -1)
        assert(Player.GetGold() == 40 and Player.GetHP() == 16)
        print("shop round trip verified with inventory, healing and both equipment slots")
        Misc.DestroyWindow()
    end)
    _G.Input = setmetatable({}, {__index = function(_, key)
        local age = Time.frameCount - start
        if checks[age] then
            local check = checks[age]
            checks[age] = nil
            check()
        end
        for _, pressed in ipairs(actions[age] or {}) do if key == pressed then return 1 end end
        return 0
    end})
end

function EventPage1()
    Player.SetGold(350)
    Player.SetEXP(120)
    Audio.storecue="menuconfirm"
    Player.SetHP(2)
    Misc.cameraY = 537
    SetRealGlobal("shop_entry_frame", Time.frameCount)
    local instant = Event.GetName() == "shop_instant"
    SetRealGlobal("shop_instant", instant)
    if instant then General.EnterShop("merchant", true)
    else General.EnterShop("merchant") end
    error("shop entry resumed the calling event")
end
