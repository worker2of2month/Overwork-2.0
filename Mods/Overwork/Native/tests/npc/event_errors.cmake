string(RANDOM LENGTH 16 ALPHABET 0123456789abcdef run_id)
set(root "${TEST_BINARY_DIR}/event-errors-${run_id}")
file(MAKE_DIRECTORY "${root}/maps" "${root}/Default/Lua/Events")
file(WRITE "${root}/Default/Lua/Events/Exists.lua" "function EventPage1() end\n")

function(check_error map actor expected)
    file(WRITE "${root}/maps/${map}.map" "map \"none\" \"Room\" 0 1\n${actor}\n")
    execute_process(COMMAND "${CMAKE_COMMAND}" -E env
        "UTPR_OVERWORLD_ASSETS=${root}/maps" "UTPR_SAVE_DIR=${root}/profile"
        "${TEST_PROGRAM}" overworld "${map}" --default "${root}/Default" --frames 5
        RESULT_VARIABLE status OUTPUT_VARIABLE output ERROR_VARIABLE errors)
    string(FIND "${output}${errors}" "${map} / Gate: ${expected}" found)
    if(NOT status EQUAL 1 OR found EQUAL -1)
        message(FATAL_ERROR "${map} exited with ${status}\n${output}${errors}")
    endif()
endfunction()

check_error(missing_file "actor \"Gate\" \"Missing.lua\" 0 0 1 1 1 1 2" "cannot load event script Missing.lua")
check_error(missing_trigger "actor \"Gate\" \"Exists\" 0 0 7 1 1 1 2" "no trigger for event page 7")
check_error(missing_init "actor \"Gate\" \"Exists\" 0 0 1 1 2 0 0 1 2" "EventPage0 is missing")
check_error(missing_auto "actor \"Gate\" \"Exists\" 0 0 3 1 1 3 2" "EventPage3 is missing")
check_error(missing_parallel "actor \"Gate\" \"Exists.lua\" 0 0 3 1 1 3 3" "EventPage3 is missing")
file(REMOVE_RECURSE "${root}")
