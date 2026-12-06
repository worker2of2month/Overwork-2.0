# A defeat in the story battle restarts it from the checkpoint, as Resume in
# the menu would, instead of returning to the title screen.
string(RANDOM LENGTH 16 ALPHABET "0123456789abcdef" suffix)
set(profile "${CMAKE_CURRENT_BINARY_DIR}/asgore-retry-${suffix}")
file(MAKE_DIRECTORY "${profile}")
set(mod "${CMAKE_CURRENT_LIST_DIR}/../..")
function(run_scene script frames)
    execute_process(COMMAND "${CMAKE_COMMAND}" -E env "UTPR_SAVE_DIR=${profile}" "${TEST_PROGRAM}"
        encounter "${script}" --mod "${mod}" --default "${GAME_DEFAULT}" --frames "${frames}" ${ARGN}
        OUTPUT_VARIABLE output ERROR_VARIABLE errors RESULT_VARIABLE result)
    if(NOT result EQUAL 0)
        message(FATAL_ERROR "${script}: ${errors}\n${output}")
    endif()
    set(output "${output}" PARENT_SCOPE)
endfunction()
# A phase 1.5 checkpoint on one HP, past the deaths that replay the throne room scene.
file(WRITE "${profile}/seed.lua" [=[
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
function Update()
    SetAlMightyGlobal("Overwork.Asgore.Deaths", 9)
    SetAlMightyGlobal("Overwork.Asgore.LastDefeat", 1)
    SetAlMightyGlobal("Overwork.Asgore.Attempts", 1)
    Player.hp = 1
    SaveAsgoreCheckpoint(1, true, 0, 0, false, 40, 0, false, false, false, false, false, 0)
    print("seeded checkpoint")
    State("DONE")
end
]=])
run_scene("${profile}/seed.lua" 5)
file(WRITE "${profile}/die.lua" [=[
resumeAsgoreCheckpoint = true
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local update = Update
function Update()
    update()
    rawset(Input, "Confirm", Time.frameCount % 2)
    if GetCurrentState() == "DEFENDING" and Player.hp > 0 then Player.Hurt(9999) end
end
]=])
run_scene("${profile}/die.lua" 3000 --resume-battle)
if(NOT output MATCHES "die.lua [|] [0-9]+ frames\nretrying the battle from its checkpoint\nEncounter Asgore.lua [|] [0-9]+ frames")
    message(FATAL_ERROR "The defeat did not restart the battle from its checkpoint:\n${output}")
endif()
message(STATUS "defeat restarted the battle from its checkpoint")
