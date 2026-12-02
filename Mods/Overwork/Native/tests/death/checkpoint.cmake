string(RANDOM LENGTH 24 ALPHABET 0123456789abcdef run_id)
set(profile "${TEST_BINARY_DIR}/checkpoint-profile-${run_id}")
file(MAKE_DIRECTORY "${profile}")
file(COPY "${CMAKE_CURRENT_LIST_DIR}/Default" DESTINATION "${profile}")
file(COPY "${CMAKE_CURRENT_LIST_DIR}/Mods" DESTINATION "${profile}")
file(COPY "${GAME_DEFAULT}/Sounds/Voices" DESTINATION "${profile}/Default/Sounds")
function(run_checkpoint entry frames marker)
  execute_process(
    COMMAND "${CMAKE_COMMAND}" -E env
        "UTPR_SAVE_DIR=${profile}" "UTPR_OVERWORLD_ASSETS=${CMAKE_CURRENT_LIST_DIR}/ow-assets"
        "${TEST_PROGRAM}" overworld "${entry}" --default "${profile}/Default" --frames "${frames}"
    RESULT_VARIABLE status OUTPUT_VARIABLE output ERROR_VARIABLE errors
  )
  if(NOT status EQUAL 0 OR NOT output MATCHES "${marker}")
      message(FATAL_ERROR "Checkpoint regression failed (${status})\n${output}\n${errors}")
  endif()
endfunction()
run_checkpoint(checkpoint 750 "restored saved checkpoint")
run_checkpoint(--continue 60 "restored events in a fresh process")
run_checkpoint(--continue 5 "loaded page-only checkpoint")
run_checkpoint(textdeath 1500 "lethal dialogue restored the checkpoint and discarded the old text")
run_checkpoint(shopdeath 1500 "lethal shop dialogue returned to the saved map")
run_checkpoint(itemdeath 1500 "item health preserved fractional HP and restored the checkpoint on zero")
run_checkpoint("${CMAKE_CURRENT_LIST_DIR}/manual_save.lua" 30 "save, return, cancel and second confirmation verified")
file(REMOVE_RECURSE "${profile}")
