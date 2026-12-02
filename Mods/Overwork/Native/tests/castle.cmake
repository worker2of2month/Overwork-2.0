string(RANDOM LENGTH 16 ALPHABET 0123456789abcdef suffix)
set(work "${CMAKE_CURRENT_BINARY_DIR}/castle-${suffix}")
file(MAKE_DIRECTORY "${work}/maps")
foreach(map last_corridor throne_room)
    file(COPY "${ASSETS}/${map}.map" DESTINATION "${work}/maps")
    file(APPEND "${work}/maps/${map}.map" "\nactor \"Input\" \"${CMAKE_CURRENT_LIST_DIR}/castle_route.lua\" 0 0 -2 0 1 0 0\n")
    file(GLOB images "${ASSETS}/${map}*.png")
    file(COPY ${images} DESTINATION "${work}/maps")
endforeach()
function(check_scene expected)
    execute_process(COMMAND "${CMAKE_COMMAND}" -E env "UTPR_SAVE_DIR=${profile}"
        "UTPR_OVERWORLD_ASSETS=${work}/maps" "${TEST_PROGRAM}" ${ARGN}
        --default "${GAME_DEFAULT}" OUTPUT_VARIABLE out ERROR_VARIABLE err RESULT_VARIABLE status)
    if(NOT status EQUAL 0 OR NOT out MATCHES "${expected}")
        message(FATAL_ERROR "${out}\n${err}\nMissing: ${expected}")
    endif()
endfunction()
foreach(language 0 1)
    set(profile "${work}/profile-${language}")
    file(MAKE_DIRECTORY "${profile}")
    file(WRITE "${profile}/settings.ini"
        "UTPRmaster settings 1\nvolume=100\nfullscreen=0\nwasd=1\nscale=1\nsafeMode=0\nlanguage=${language}\n")
    check_scene("saved chest contents, prepared bag and equipment"
        overworld last_corridor --frames 6000)
    check_scene("verified castle audience and battle.*Encounter Asgore.lua"
        overworld --continue --frames 6000)
    foreach(expected "dying before the later checkpoint" "continued directly into the fight after death")
        check_scene("${expected}" encounter "${CMAKE_CURRENT_LIST_DIR}/castle_retry.lua"
            --mod "${CMAKE_CURRENT_LIST_DIR}/../.." --frames 150)
    endforeach()
    check_scene("verified castle audience and battle.*Encounter Asgore.lua"
        overworld --continue --frames 6000)
    file(READ "${profile}/asgore-phase-1-5.sav" empty_bag)
    if(NOT empty_bag MATCHES "\"Chara\" \"Burnt Pan\" \"Cloudy Glasses\"\n0\n$")
        message(FATAL_ERROR "The castle battle should preserve equipped gear and an intentionally empty bag.")
    endif()
endforeach()
file(REMOVE_RECURSE "${work}")
