set(stage "${TEST_BINARY_DIR}/relocated-fonts/Игра")
file(MAKE_DIRECTORY "${stage}/assets" "${stage}/мод" "${stage}/общие")
file(COPY "${TEST_PROGRAM}" DESTINATION "${stage}")
file(COPY "${ASSETS}" DESTINATION "${stage}/assets")
get_filename_component(executable "${TEST_PROGRAM}" NAME)
execute_process(COMMAND "${stage}/${executable}" battle "${CMAKE_CURRENT_LIST_DIR}/fonts.lua"
    --mod "${stage}/мод" --default "${stage}/общие" --frames 1
    WORKING_DIRECTORY "${TEST_BINARY_DIR}" RESULT_VARIABLE status)
if(NOT status EQUAL 0)
    message(FATAL_ERROR "Font metrics failed with Cyrillic install and resource paths")
endif()
