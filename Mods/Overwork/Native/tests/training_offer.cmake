# The first audience offers Chara's training; accepting it starts Training.lua.
string(RANDOM LENGTH 16 ALPHABET 0123456789abcdef suffix)
set(work "${CMAKE_CURRENT_BINARY_DIR}/training-offer-${suffix}")
file(MAKE_DIRECTORY "${work}/maps" "${work}/profile")
file(COPY "${ASSETS}/throne_room.map" DESTINATION "${work}/maps")
file(APPEND "${work}/maps/throne_room.map" "\nactor \"Input\" \"${CMAKE_CURRENT_LIST_DIR}/training_offer_route.lua\" 0 0 -2 0 1 0 0\n")
file(GLOB images "${ASSETS}/throne_room*.png")
file(COPY ${images} DESTINATION "${work}/maps")
execute_process(COMMAND "${CMAKE_COMMAND}" -E env "UTPR_SAVE_DIR=${work}/profile"
    "UTPR_OVERWORLD_ASSETS=${work}/maps" "${TEST_PROGRAM}" overworld throne_room --frames 6000
    --default "${GAME_DEFAULT}" OUTPUT_VARIABLE out ERROR_VARIABLE err RESULT_VARIABLE status)
if(NOT status EQUAL 0 OR NOT out MATCHES "offered training before the first audience.*Training.lua")
    message(FATAL_ERROR "${out}\n${err}\nThe first audience did not offer the training")
endif()
message(STATUS "offered training before the first audience")
