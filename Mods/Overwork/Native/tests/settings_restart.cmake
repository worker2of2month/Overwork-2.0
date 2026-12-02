string(RANDOM LENGTH 16 ALPHABET "0123456789abcdef" suffix)
set(profile "${CMAKE_CURRENT_BINARY_DIR}/settings-test-${suffix}")
file(MAKE_DIRECTORY "${profile}")
foreach(phase IN ITEMS write read)
    execute_process(COMMAND "${CMAKE_COMMAND}" -E env "UTPR_SAVE_DIR=${profile}" "${TEST_PROGRAM}" "${phase}"
        COMMAND_ERROR_IS_FATAL ANY)
endforeach()
file(REMOVE_RECURSE "${profile}")
