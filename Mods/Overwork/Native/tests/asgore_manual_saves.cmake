# Exercise both actual overworld save slots through the engine's save dialog,
# forced script saves, barrier spawn save and automatic epilogue entry/exit.
set(maps "${profile}/maps")
file(MAKE_DIRECTORY "${maps}")
foreach(room last_corridor throne_ruins)
    file(WRITE "${maps}/${room}.map"
        "map \"\" \"Overwork\" 1 1\nbounds 640 480\nentry 320 200 2\n"
        "actor \"Save\" \"${maps}/driver.lua\" 320 170 1 0 2 0 0 1 2\n")
endforeach()

function(playWorld mode expected)
    configure_file("${CMAKE_CURRENT_LIST_DIR}/asgore_manual_saves.lua.in" "${maps}/driver.lua" @ONLY)
    execute_process(COMMAND "${CMAKE_COMMAND}" -E env "UTPR_SAVE_DIR=${profile}/world"
        "UTPR_OVERWORLD_ASSETS=${maps}" "${TEST_PROGRAM}" overworld ${ARGN}
        --mod "${gameMod}" --default "${GAME_DEFAULT}" --frames 200
        RESULT_VARIABLE status OUTPUT_VARIABLE output ERROR_VARIABLE errors)
    if(NOT status EQUAL 0 OR NOT output MATCHES "${expected}")
        message(FATAL_ERROR "${mode}: ${output}\n${errors}")
    endif()
endfunction()

foreach(scene ordinary epilogue)
    if(scene STREQUAL "epilogue")
        set(entry --epilogue)
        set(resume --continue-epilogue)
        set(key "UTPRmaster.Internal.AsgoreEpilogue.1")
    else()
        set(entry last_corridor)
        set(resume --continue)
        set(key "UTPRmaster.Internal.OverworldSave.1")
    endif()
    string(HEX "${key}" encodedKey)
    set(slot "${profile}/world/globals/k${encodedKey}.value")
    playWorld(automatic "finished automatic saves" ${entry})
    if(EXISTS "${slot}")
        message(FATAL_ERROR "TRUE GENOCIDE automatically created the empty ${scene} slot")
    endif()
    playWorld(seed "finished automatic saves" ${entry})
    file(SHA256 "${slot}" before)
    playWorld(automatic "finished automatic saves" ${entry})
    file(SHA256 "${slot}" after)
    if(NOT before STREQUAL after)
        message(FATAL_ERROR "TRUE GENOCIDE overwrote the previous ${scene} slot")
    endif()
    playWorld(manual "confirmed a manual star save" ${entry})
    playWorld(resume "restored manual TRUE GENOCIDE save" ${resume})
endforeach()
