-- Use different packaged atlases so both descriptors are loaded in one process.
local function measure(name, xml, sample)
    local file = Misc.OpenFile("Sprites/UI/Fonts/" .. name .. ".xml", "rw")
    file.Write(xml, false)
    local t = CreateText("[instant][font:" .. name .. "]" .. sample, {0, 100}, 500)
    assert(#t.GetLetters() == utf8.len(sample) and t.GetTextWidth() == 26, name)
    t.Remove()
end

local function descriptor(letter)
    return '<?xml version="1.0" encoding="iso-8859-1"?><font><charspacing>2</charspacing><spritesheet>'
        .. '<sprite name="space"><rect x="0" y="0" w="3" h="8"/></sprite>'
        .. '<sprite name="' .. letter .. '"><rect x="10" y="0" w="11" h="8"/></sprite>'
        .. '<sprite name="&#x26;"><rect x="22" y="0" w="8" h="8"/></sprite></spritesheet></font>'
end
for _, spec in ipairs({{"sans", "<I2", "\255\254"}, {"papyrus", ">I2", "\254\255"}}) do
    local bytes = {spec[3]}
    for _, code in utf8.codes(descriptor("Я")) do bytes[#bytes+1] = string.pack(spec[2], code) end
    measure(spec[1], table.concat(bytes), "Я &")
end
measure("mtt", descriptor(string.char(233)), "é &")

-- Switching to an atlas without a voice keeps the current speaker.
local sample = CreateText("[speed:0][voice:tem3]A[font:mtt]&[novoice]&[font:uidialog]A", {0, 100}, 500)
sample.progressmode = "none"
local frames = 0
function Update()
    frames = frames + 1
    assert(sample.currentReferenceCharacter == math.min(frames,4), "zero speed should print one glyph per update")
    local sounds = {}
    for i=1,16 do
        local id="BubbleSound"..i
        if not NewAudio.Exists(id) then break end
        if NewAudio.GetPlayTime(id)==0 and not NewAudio.isStopped(id) then
            sounds[#sounds+1]=NewAudio.GetAudioName(id,false)
        end
    end
    local expected = ({"voices/tem3","voices/tem3","","voices/uifont"})[frames]
    assert(table.concat(sounds,",")==expected, "voice at glyph "..frames)
    if sample.lineComplete then
        print("UTF-16 and Latin-1 font glyphs measured and speaker changes verified")
        EndWave()
    end
end
