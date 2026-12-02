# Run the observer before the map's own initialization scripts change the scene.
function(write_replay_scene source destination driver)
    file(READ "${source}" scene)
    string(FIND "${scene}" "\n" header_end)
    string(SUBSTRING "${scene}" 0 ${header_end} header)
    string(SUBSTRING "${scene}" ${header_end} -1 records)
    file(WRITE "${destination}" "${header}\n${driver}${records}")
endfunction()
