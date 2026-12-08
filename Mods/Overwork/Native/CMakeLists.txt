cmake_minimum_required(VERSION 3.24)
project(UTPRmaster LANGUAGES C CXX)
include(FetchContent)
set(ZLIB_BUILD_SHARED OFF CACHE BOOL "" FORCE)
set(ZLIB_BUILD_TESTING OFF CACHE BOOL "" FORCE)
FetchContent_Declare(ZLIB URL https://codeload.github.com/madler/zlib/tar.gz/refs/tags/v1.4
    URL_HASH SHA256=4331355048e286908260fdbeaa0b8cf75ceaf2907c75855a093a6487c7032aaa OVERRIDE_FIND_PACKAGE)
FetchContent_MakeAvailable(ZLIB)
if(NOT TARGET ZLIB::ZLIB)
    add_library(ZLIB::ZLIB ALIAS zlibstatic)
endif()
# libpng's pnglibconf generator preprocesses with these directories; the redirected
# find_package(ZLIB) leaves them empty after a reconfigure.
set(ZLIB_INCLUDE_DIRS "${zlib_SOURCE_DIR};${zlib_BINARY_DIR}")
set(PNG_SHARED OFF CACHE BOOL "" FORCE)
set(PNG_TOOLS OFF CACHE BOOL "" FORCE)
set(PNG_TESTS OFF CACHE BOOL "" FORCE)
FetchContent_Declare(libpng URL https://codeload.github.com/pnggroup/libpng/tar.gz/refs/tags/v1.6.59
    URL_HASH SHA256=2540302a1844ad2b2b501977abecfa850f265f97b78f065a712ab4074a89f5b5)
FetchContent_MakeAvailable(libpng)
set(BUILD_EXAMPLES OFF CACHE BOOL "" FORCE)
set(BUILD_GAMES OFF CACHE BOOL "" FORCE)
FetchContent_Declare(raylib URL https://codeload.github.com/raysan5/raylib/tar.gz/refs/tags/5.5
    URL_HASH SHA256=aea98ecf5bc5c5e0b789a76de0083a21a70457050ea4cc2aec7566935f5e258e)
FetchContent_Declare(lua URL https://www.lua.org/ftp/lua-5.3.6.tar.gz
    URL_HASH SHA256=fc5fd69bb8736323f026672b1b7235da613d7177e72558893a0bdcd320466d60)
FetchContent_Declare(pugixml URL https://codeload.github.com/zeux/pugixml/tar.gz/refs/tags/v1.15
    URL_HASH SHA256=b39647064d9e28297a34278bfb897092bf33b7c487906ddfc094c9e8868bddcb)
FetchContent_Declare(discord_rpc URL https://codeload.github.com/discord/discord-rpc/tar.gz/refs/tags/v3.4.0
    URL_HASH SHA256=e13427019027acd187352dacba6c65953af66fdf3c35fcf38fc40b454a9d7855 SOURCE_SUBDIR include)
FetchContent_Declare(rapidjson URL https://codeload.github.com/Tencent/rapidjson/tar.gz/refs/tags/v1.1.0
    URL_HASH SHA256=bf7ced29704a1e696fbccf2a2b4ea068e7774fa37f6d7dd4039d0787f8bed98e SOURCE_SUBDIR include)
FetchContent_MakeAvailable(lua raylib pugixml discord_rpc rapidjson)
set(rpc_src "${discord_rpc_SOURCE_DIR}/src")
add_library(discord_rpc STATIC "${rpc_src}/discord_rpc.cpp" "${rpc_src}/rpc_connection.cpp" "${rpc_src}/serialization.cpp")
target_include_directories(discord_rpc PUBLIC "${discord_rpc_SOURCE_DIR}/include" PRIVATE "${rapidjson_SOURCE_DIR}/include")
find_package(Threads REQUIRED)
target_link_libraries(discord_rpc PRIVATE Threads::Threads)
if(WIN32)
    target_sources(discord_rpc PRIVATE "${rpc_src}/connection_win.cpp" "${rpc_src}/discord_register_win.cpp")
    target_compile_definitions(discord_rpc PRIVATE DISCORD_WINDOWS)
    target_link_libraries(discord_rpc PRIVATE psapi advapi32)
else()
    target_sources(discord_rpc PRIVATE "${rpc_src}/connection_unix.cpp")
    if(APPLE)
        enable_language(OBJC)
        target_sources(discord_rpc PRIVATE "${rpc_src}/discord_register_osx.m")
        target_compile_definitions(discord_rpc PRIVATE DISCORD_OSX)
        target_link_libraries(discord_rpc PRIVATE "-framework AppKit")
    else()
        target_sources(discord_rpc PRIVATE "${rpc_src}/discord_register_linux.cpp")
        target_compile_definitions(discord_rpc PRIVATE DISCORD_LINUX)
    endif()
endif()
file(GLOB lua_sources CONFIGURE_DEPENDS "${lua_SOURCE_DIR}/src/*.c")
list(REMOVE_ITEM lua_sources "${lua_SOURCE_DIR}/src/lua.c" "${lua_SOURCE_DIR}/src/luac.c" "${lua_SOURCE_DIR}/src/llex.c")
if(WIN32)
    list(REMOVE_ITEM lua_sources "${lua_SOURCE_DIR}/src/loadlib.c")
    list(APPEND lua_sources src/lua_module_paths_win32.c)
endif()
add_library(lua53 STATIC ${lua_sources} src/lua_lexer.c)
target_compile_definitions(lua53 PRIVATE LUA_COMPAT_MATHLIB LUA_COMPAT_FLOATSTRING)
target_include_directories(lua53 PUBLIC "${lua_SOURCE_DIR}/src")
if(UNIX)
    target_compile_definitions(lua53 PRIVATE LUA_USE_POSIX)
    target_link_libraries(lua53 PUBLIC m ${CMAKE_DL_LIBS})
endif()

add_executable(UTPRmaster src/main.cpp src/launcher.cpp src/asgore_checkpoint.cpp src/settings.cpp src/platform.cpp src/display.cpp src/files.cpp src/globals.cpp src/audio.cpp src/script.cpp src/png_image.cpp
    src/input.cpp src/input_win32.cpp src/battle.cpp src/overworld.cpp src/dialogue.cpp src/encounter.cpp src/inventory.cpp src/items.cpp
    src/ui.cpp src/shop.cpp src/shaders.cpp src/masks.cpp src/death.cpp src/presence.cpp src/resource_path.cpp src/name_entry.cpp src/intro.cpp
    src/screenshot.cpp src/clipboard_win32.cpp)
target_compile_features(UTPRmaster PRIVATE cxx_std_17)
target_include_directories(UTPRmaster PRIVATE "${raylib_SOURCE_DIR}/src/external/glfw/include")
target_link_libraries(UTPRmaster PRIVATE lua53 raylib pugixml::pugixml discord_rpc png_static)
set(font_files)
foreach(name IN ITEMS floweyend monster mtt overworld overworldsans papyrus sans uibattlesmall
        uidamagetext uidamagetransp uidialog wingdings)
    list(APPEND font_files "${CMAKE_CURRENT_SOURCE_DIR}/../Sprites/UI/Fonts/${name}.png"
        "${CMAKE_CURRENT_SOURCE_DIR}/../Sprites/UI/Fonts/${name}.xml")
endforeach()
foreach(name IN ITEMS menu uidialoglilspace uidialognew)
    list(APPEND font_files "${CMAKE_CURRENT_SOURCE_DIR}/assets/Fonts/${name}.png"
        "${CMAKE_CURRENT_SOURCE_DIR}/assets/Fonts/${name}.xml")
endforeach()
add_custom_target(utpr_assets
    COMMAND ${CMAKE_COMMAND} -E make_directory "$<TARGET_FILE_DIR:UTPRmaster>/assets/Fonts"
    COMMAND ${CMAKE_COMMAND} -E copy_if_different ${font_files} "$<TARGET_FILE_DIR:UTPRmaster>/assets/Fonts"
    COMMAND ${CMAKE_COMMAND} -E copy_directory "${CMAKE_CURRENT_SOURCE_DIR}/assets/NameEntry" "$<TARGET_FILE_DIR:UTPRmaster>/assets/NameEntry"
    COMMAND ${CMAKE_COMMAND} -E copy_directory "${CMAKE_CURRENT_SOURCE_DIR}/assets/SaveMenu" "$<TARGET_FILE_DIR:UTPRmaster>/assets/SaveMenu"
    COMMAND ${CMAKE_COMMAND} -E copy_if_different "${CMAKE_CURRENT_SOURCE_DIR}/assets/Intro.xml" "$<TARGET_FILE_DIR:UTPRmaster>/assets/Intro.xml"
    COMMAND ${CMAKE_COMMAND} -E copy_if_different "${CMAKE_CURRENT_SOURCE_DIR}/assets/ItemBox.png" "$<TARGET_FILE_DIR:UTPRmaster>/assets/ItemBox.png"
    COMMAND ${CMAKE_COMMAND} -E copy_if_different "${CMAKE_CURRENT_SOURCE_DIR}/assets/EncounterBubble.png" "$<TARGET_FILE_DIR:UTPRmaster>/assets/EncounterBubble.png"
    VERBATIM)
add_dependencies(UTPRmaster utpr_assets)
get_filename_component(utpr_game_root "${CMAKE_CURRENT_SOURCE_DIR}/../../.." ABSOLUTE)
if(IS_DIRECTORY "${utpr_game_root}/Resources/Default")
    # A standalone checkout already contains the converted world and shaders.
    add_custom_target(utpr_world_assets
        COMMAND ${CMAKE_COMMAND} -E copy_directory "${utpr_game_root}/ow-assets" "$<TARGET_FILE_DIR:UTPRmaster>/ow-assets"
        COMMAND ${CMAKE_COMMAND} -E copy_directory "${utpr_game_root}/shader-assets" "$<TARGET_FILE_DIR:UTPRmaster>/shader-assets"
        VERBATIM)
    add_dependencies(UTPRmaster utpr_world_assets)
    set(utpr_game_root "${utpr_game_root}/Resources")
endif()
add_custom_command(TARGET UTPRmaster POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E make_directory "$<TARGET_FILE_DIR:UTPRmaster>/licenses"
    COMMAND ${CMAKE_COMMAND} -E copy_if_different "${lua_SOURCE_DIR}/doc/readme.html" "$<TARGET_FILE_DIR:UTPRmaster>/licenses/lua.html"
    COMMAND ${CMAKE_COMMAND} -E copy_if_different "${raylib_SOURCE_DIR}/LICENSE" "$<TARGET_FILE_DIR:UTPRmaster>/licenses/raylib.txt"
    COMMAND ${CMAKE_COMMAND} -E copy_if_different "${pugixml_SOURCE_DIR}/LICENSE.md" "$<TARGET_FILE_DIR:UTPRmaster>/licenses/pugixml.txt"
    COMMAND ${CMAKE_COMMAND} -E copy_if_different "${discord_rpc_SOURCE_DIR}/LICENSE" "$<TARGET_FILE_DIR:UTPRmaster>/licenses/discord-rpc.txt"
    COMMAND ${CMAKE_COMMAND} -E copy_if_different "${rapidjson_SOURCE_DIR}/license.txt" "$<TARGET_FILE_DIR:UTPRmaster>/licenses/rapidjson.txt")
if(MSVC)
    target_compile_definitions(UTPRmaster PRIVATE _CRT_SECURE_NO_WARNINGS)
    target_compile_options(UTPRmaster PRIVATE /utf-8 /permissive- /W4)
endif()
include(CTest)
if(BUILD_TESTING)
    set(unicode_mod "${CMAKE_CURRENT_BINARY_DIR}/Рабочий стол/Новая папка (2)/Mods/Overwork")
    file(MAKE_DIRECTORY "${unicode_mod}/Lua/Animations")
    file(WRITE "${unicode_mod}/Lua/Animations/asgore.lua" "return 215\n")
    file(WRITE "${unicode_mod}/Lua/start.lua" "assert(require('Animations/asgore') == 215)\nEndWave()\n")
    add_test(NAME unicode_module_path COMMAND UTPRmaster battle "${unicode_mod}/Lua/start.lua"
        --mod "${unicode_mod}" --default "${utpr_game_root}/Default" --frames 1)
    add_executable(png_decode_test tests/png_decode.cpp src/png_image.cpp)
    target_compile_features(png_decode_test PRIVATE cxx_std_17)
    target_link_libraries(png_decode_test PRIVATE raylib png_static)
    add_test(NAME png_decode COMMAND png_decode_test "${CMAKE_CURRENT_SOURCE_DIR}/tests/png")
    add_executable(input_test tests/input.cpp src/input.cpp src/input_win32.cpp)
    target_compile_features(input_test PRIVATE cxx_std_17)
    target_include_directories(input_test PRIVATE "${raylib_SOURCE_DIR}/src/external/glfw/include")
    target_link_libraries(input_test PRIVATE raylib)
    add_test(NAME input_states COMMAND input_test)
    add_executable(presence_test tests/presence.cpp src/presence.cpp)
    target_compile_features(presence_test PRIVATE cxx_std_17)
    target_include_directories(presence_test PRIVATE "${discord_rpc_SOURCE_DIR}/include")
    target_link_libraries(presence_test PRIVATE lua53)
    add_test(NAME presence COMMAND presence_test)
    add_executable(audio_mix_test tests/audio_mix.cpp src/audio.cpp src/settings.cpp src/globals.cpp)
    target_compile_features(audio_mix_test PRIVATE cxx_std_17)
    target_link_libraries(audio_mix_test PRIVATE lua53 raylib)
    add_test(NAME audio_mix COMMAND audio_mix_test "${CMAKE_CURRENT_SOURCE_DIR}/.." "${utpr_game_root}/Default")
    option(UTPR_GPU_TESTS "Run pixel comparisons on an available OpenGL display" OFF)
    if(UTPR_GPU_TESTS)
        add_executable(sprite_edges_gpu_test tests/sprite_edges_gpu.cpp src/png_image.cpp)
        target_compile_features(sprite_edges_gpu_test PRIVATE cxx_std_17)
        target_link_libraries(sprite_edges_gpu_test PRIVATE raylib png_static)
        add_test(NAME sprite_edges_gpu COMMAND sprite_edges_gpu_test "${utpr_game_root}/Default/Sprites/ut-heart.png")
        add_executable(masks_gpu_test tests/masks_gpu.cpp src/masks.cpp)
        target_compile_features(masks_gpu_test PRIVATE cxx_std_17)
        target_link_libraries(masks_gpu_test PRIVATE raylib)
        add_test(NAME masks_gpu COMMAND masks_gpu_test "${CMAKE_CURRENT_SOURCE_DIR}/../Sprites/asgore_phase1/attack/tridentswing.png")
    endif()
    add_executable(settings_test tests/settings_profile.cpp src/settings.cpp src/globals.cpp)
    target_compile_features(settings_test PRIVATE cxx_std_17)
    target_link_libraries(settings_test PRIVATE lua53 raylib)
    add_test(NAME settings_restart COMMAND ${CMAKE_COMMAND} -DTEST_PROGRAM=$<TARGET_FILE:settings_test>
        -P ${CMAKE_CURRENT_SOURCE_DIR}/tests/settings_restart.cmake)
    foreach(mode IN ITEMS battle overworld)
        add_test(NAME ${mode}_api COMMAND UTPRmaster ${mode} "${CMAKE_CURRENT_SOURCE_DIR}/tests/${mode}.lua" --frames 180)
    endforeach()
    add_test(NAME soul_movement COMMAND UTPRmaster battle "${CMAKE_CURRENT_SOURCE_DIR}/tests/soul_movement.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --frames 40)
    set_tests_properties(soul_movement PROPERTIES PASS_REGULAR_EXPRESSION "equal movement speed in eight directions")
    set(projectile_test_mod "${CMAKE_CURRENT_BINARY_DIR}/projectile-test-mod")
    foreach(asset IN ITEMS Lua/Monsters/Asgore.lua Lua/Libraries/AsgorePhases.lua Sprites/asgoreempty.png Sprites/asgore_phase1/attack/trident_horizontal.png)
        configure_file("../${asset}" "${projectile_test_mod}/${asset}" COPYONLY)
    endforeach()
    configure_file(tests/waves/test_projectiles.lua "${projectile_test_mod}/Lua/Waves/test_projectiles.lua" COPYONLY)
    set(projectile_test_args --mod "${projectile_test_mod}" --default "${utpr_game_root}/Default")
    add_test(NAME encounter_api COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/encounter.lua"
        ${projectile_test_args} --frames 180)
    foreach(attack IN ITEMS ASGORE_phase1_tridentswing ASGORE_phase1_tridentswing_2 ASGORE_phase1_trident)
        add_test(NAME ${attack} COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore.lua"
            --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --attack ${attack} --frames 5200)
        set_tests_properties(${attack} PROPERTIES PASS_REGULAR_EXPRESSION "Completed ${attack} in [0-9]+ defense frames")
        add_test(NAME interrupt_${attack} COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/death/trident_interrupt.lua"
            --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --attack ${attack} --frames 2500)
        set_tests_properties(interrupt_${attack} PROPERTIES PASS_REGULAR_EXPRESSION "clean return from interrupted ${attack}")
        add_test(NAME pause_${attack} COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_pause.lua"
            --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --attack ${attack} --frames 600)
        set_tests_properties(pause_${attack} PROPERTIES PASS_REGULAR_EXPRESSION "resumed original ${attack}")
    endforeach()
    foreach(pattern IN ITEMS trident tridentswing_2 fireballs)
        add_test(NAME asgore_practice_tiers_${pattern} COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_practice_tiers.lua"
            --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --attack ASGORE_phase1_${pattern} --attack-tier 1 --frames 13500)
        set_tests_properties(asgore_practice_tiers_${pattern} PROPERTIES PASS_REGULAR_EXPRESSION "completed all five practice tiers")
    endforeach()
    foreach(tier RANGE 1 5)
        add_test(NAME asgore_trident_dodge_${tier} COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_trident_dodge.lua"
            --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --attack ASGORE_phase1_trident --attack-tier ${tier} --frames 2000)
        set_tests_properties(asgore_trident_dodge_${tier} PROPERTIES PASS_REGULAR_EXPRESSION "trident and rain cleared without damage")
    endforeach()
    add_test(NAME asgore_hate COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_hate.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --attack ASGORE_phase1_trident --frames 2000)
    set_tests_properties(asgore_hate PROPERTIES PASS_REGULAR_EXPRESSION "trident hits, HATE cap, healing and Cold verified")
    foreach(lang IN ITEMS en ru)
        add_test(NAME asgore_magic_${lang} COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_magic.lua"
            --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --frames 20000)
        set_tests_properties(asgore_magic_${lang} PROPERTIES PASS_REGULAR_EXPRESSION "HATE menu, descriptions, meter and seven spells verified[ \t]+${lang}")
    endforeach()
    file(MAKE_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/test-profiles/asgore_magic_ru")
    file(WRITE "${CMAKE_CURRENT_BINARY_DIR}/test-profiles/asgore_magic_ru/settings.ini"
        "UTPRmaster settings 1\nvolume=0\nfullscreen=0\nwasd=1\nscale=1\nsafeMode=0\nlanguage=1\n")
    add_test(NAME asgore_tracking COMMAND UTPRmaster battle "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_tracking.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --frames 2100)
    set_tests_properties(asgore_tracking PROPERTIES PASS_REGULAR_EXPRESSION "red spear, eye and moving body verified in both directions")
    add_test(NAME asgore_embertrail COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_embertrail.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --attack ASGORE_phase1_embertrail --frames 8500)
    set_tests_properties(asgore_embertrail PROPERTIES PASS_REGULAR_EXPRESSION "five ember trail tiers verified")
    add_test(NAME asgore_shadow COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_shadow.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --attack ASGORE_phase1_tridentshadow --frames 7000)
    set_tests_properties(asgore_shadow PROPERTIES PASS_REGULAR_EXPRESSION "stationary, alternating and sweeping shadows verified")
    add_test(NAME asgore_volley_direction COMMAND UTPRmaster battle "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_volley_direction.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --frames 30)
    set_tests_properties(asgore_volley_direction PROPERTIES PASS_REGULAR_EXPRESSION "fireball directions match their warning sprites")
    foreach(pattern IN ITEMS vise kiln)
        foreach(entry IN ITEMS -1 0 1)
            set(dodge_test "asgore_dodge_${pattern}_${entry}")
            set(dodge_script "${CMAKE_CURRENT_BINARY_DIR}/forge-routes/${dodge_test}.lua")
            configure_file(tests/asgore_forge_dodge.lua.in "${dodge_script}" @ONLY)
            add_test(NAME ${dodge_test} COMMAND UTPRmaster battle "${dodge_script}" --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --frames 2000)
            set_tests_properties(${dodge_test} PROPERTIES PASS_REGULAR_EXPRESSION "master forge cleared without damage")
        endforeach()
    endforeach()
    foreach(pattern IN ITEMS firewheel starburst kiln vise firepress)
        add_test(NAME asgore_forge_${pattern} COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_forge_practice.lua"
            --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --attack ASGORE_phase1_${pattern} --attack-tier 1 --frames 11000)
        set_tests_properties(asgore_forge_${pattern} PROPERTIES PASS_REGULAR_EXPRESSION "verified five tiers of ASGORE_phase1_${pattern}")
    endforeach()
    foreach(pattern IN ITEMS ricochet bellows brand toll cavein drag)
        add_test(NAME asgore_tired_${pattern} COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_tired.lua"
            --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --attack ASGORE_phase1_${pattern} --frames 11000)
        set_tests_properties(asgore_tired_${pattern} PROPERTIES PASS_REGULAR_EXPRESSION "completed five phase 1.5 variants of ASGORE_phase1_${pattern}")
    endforeach()
    add_test(NAME asgore_rounds COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_rounds.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --frames 14500)
    set_tests_properties(asgore_rounds PROPERTIES PASS_REGULAR_EXPRESSION "survived the phase 1 deck through FIGHT")
    add_test(NAME asgore_progression COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_progression.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --frames 65000)
    set_tests_properties(asgore_progression PROPERTIES PASS_REGULAR_EXPRESSION "40 strikes, tears and three-furrow finale verified")
    foreach(difficulty RANGE 1 4)
        add_test(NAME asgore_difficulty_${difficulty} COMMAND ${CMAKE_COMMAND}
            -DTEST_PROGRAM=$<TARGET_FILE:UTPRmaster> "-DGAME_DEFAULT=${utpr_game_root}/Default"
            -Ddifficulty=${difficulty} -P ${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_difficulty.cmake)
    endforeach()
    add_test(NAME asgore_rematches COMMAND ${CMAKE_COMMAND} -DTEST_PROGRAM=$<TARGET_FILE:UTPRmaster>
        "-DGAME_DEFAULT=${utpr_game_root}/Default" -P ${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_rematches.cmake)
    # Generated below: the replay with the blue platformer's planner prepended.
    add_test(NAME asgore_sixroots COMMAND UTPRmaster encounter "${CMAKE_CURRENT_BINARY_DIR}/asgore_sixroots.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --frames 80000)
    set_tests_properties(asgore_sixroots PROPERTIES PASS_REGULAR_EXPRESSION "[0-9]+ confirmed hits: mixed, [0-9]+/[0-9]+")
    add_test(NAME asgore_duet_repeats COMMAND UTPRmaster battle "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_duet_repeats.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --frames 200000)
    set_tests_properties(asgore_duet_repeats PROPERTIES PASS_REGULAR_EXPRESSION "verified fixed duets, their replays and SOUL lessons in the opening and SOUL decks")
    add_test(NAME asgore_soul_controls COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_soul_controls.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --phase 2.5 --frames 16000)
    set_tests_properties(asgore_soul_controls PROPERTIES PASS_REGULAR_EXPRESSION "verified five SOUL controls and restored movement")
    add_test(NAME asgore_soul_lessons COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_soul_lessons.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --phase 2.5 --frames 6000)
    set_tests_properties(asgore_soul_lessons PROPERTIES PASS_REGULAR_EXPRESSION "Chara explained the orange and cyan SOULs once")
    add_test(NAME asgore_training COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_training.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --frames 40000)
    set_tests_properties(asgore_training PROPERTIES PASS_REGULAR_EXPRESSION "training taught 4 lessons and left the SOULs to the battle")
    add_test(NAME asgore_blue_dodge COMMAND UTPRmaster battle "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_blue_dodge.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --frames 4500)
    set_tests_properties(asgore_blue_dodge PROPERTIES PASS_REGULAR_EXPRESSION "verified the tutorial's blue trident without a parry, dodges, the vine platformer and both cleanups")
    set(opening_routes "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_opening_routes.lua")
    set(duet_routes "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_duet_routes.lua")
    set(nohit_input "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_nohit_input.lua")
    set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${opening_routes}" "${duet_routes}" "${nohit_input}")
    file(READ "${nohit_input}" ASGORE_NOHIT_INPUT)
    file(READ "${opening_routes}" ASGORE_OPENING_ROUTES)
    file(READ "${duet_routes}" ASGORE_DUET_ROUTES)
    foreach(group IN ITEMS fire forge trident)
        set(routes "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_first_routes_${group}.lua")
        set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${routes}")
        string(TOUPPER "${group}" group_upper)
        file(READ "${routes}" ASGORE_FIRST_${group_upper}_ROUTES)
    endforeach()
    foreach(first_pattern IN ITEMS bellows brand cavein crown drag embertrail fireballs firepress firewheel
            furrows furrows_reprise kiln ricochet ricochet_taunted starburst toll vise
            trident trident_taunted tridentshadow tridentswing tridentswing_2 tridentswing_2_left campaign)
        set(replay "${CMAKE_CURRENT_BINARY_DIR}/first-routes/${first_pattern}.lua")
        configure_file(tests/asgore_first_nohit.lua.in "${replay}" @ONLY)
        set(check_name "asgore_first_nohit_${first_pattern}")
        add_test(NAME ${check_name} COMMAND UTPRmaster encounter "${replay}"
            --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --phase 1 --frames 72000)
        if(first_pattern STREQUAL "campaign")
            set_tests_properties(${check_name} PROPERTIES PASS_REGULAR_EXPRESSION "40 consecutive defenses, including the finale, without damage")
        else()
            set_tests_properties(${check_name} PROPERTIES PASS_REGULAR_EXPRESSION "${first_pattern} cleared on all five tiers without damage")
        endif()
    endforeach()
    foreach(replay IN ITEMS asgore_opening_nohit asgore_duets_nohit asgore_phase_two_nohit asgore_barrier_nohit
            asgore_ascended_nohit)
        configure_file("tests/${replay}.lua.in" "${CMAKE_CURRENT_BINARY_DIR}/${replay}.lua" @ONLY)
    endforeach()
    add_test(NAME asgore_opening_nohit COMMAND UTPRmaster encounter "${CMAKE_CURRENT_BINARY_DIR}/asgore_opening_nohit.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --phase 2 --frames 80000)
    set_tests_properties(asgore_opening_nohit PROPERTIES PASS_REGULAR_EXPRESSION "all 18 tutorial routes took zero damage")
    add_test(NAME asgore_afterimage_orbit COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_afterimage_orbit.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --phase 2 --frames 3600)
    set_tests_properties(asgore_afterimage_orbit PROPERTIES PASS_REGULAR_EXPRESSION "orbit defeated by Afterimage")
    add_test(NAME asgore_duets_nohit COMMAND UTPRmaster battle "${CMAKE_CURRENT_BINARY_DIR}/asgore_duets_nohit.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --frames 90000)
    set_tests_properties(asgore_duets_nohit PROPERTIES PASS_REGULAR_EXPRESSION "verified 34 phase 2.5 routes without damage")
    add_test(NAME asgore_phase_two_nohit COMMAND UTPRmaster encounter "${CMAKE_CURRENT_BINARY_DIR}/asgore_phase_two_nohit.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --phase 2 --frames 60000)
    set_tests_properties(asgore_phase_two_nohit PROPERTIES PASS_REGULAR_EXPRESSION "23 hits and 23 defenses without taking damage")
    add_test(NAME asgore_barrier_nohit COMMAND UTPRmaster encounter "${CMAKE_CURRENT_BINARY_DIR}/asgore_barrier_nohit.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --frames 20000)
    set_tests_properties(asgore_barrier_nohit PROPERTIES PASS_REGULAR_EXPRESSION "seven barrier defenses and soul absorption completed without taking damage")
    add_test(NAME asgore_ascended_nohit COMMAND UTPRmaster encounter "${CMAKE_CURRENT_BINARY_DIR}/asgore_ascended_nohit.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --frames 16000)
    set_tests_properties(asgore_ascended_nohit PROPERTIES PASS_REGULAR_EXPRESSION "five phase 3.5 defenses and the freed SOULs completed without taking damage"
        ENVIRONMENT "UTPR_SAVE_DIR=${CMAKE_CURRENT_BINARY_DIR}/test-profiles/asgore_ascended_nohit")
    add_test(NAME asgore_barrier_ascension COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_barrier_ascension.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --invincible --frames 30000)
    set_tests_properties(asgore_barrier_ascension PROPERTIES PASS_REGULAR_EXPRESSION "barrier: 7 [+] 5 defenses"
        ENVIRONMENT "UTPR_SAVE_DIR=${CMAKE_CURRENT_BINARY_DIR}/test-profiles/asgore_barrier_ascension")
    set(phase_two_replay "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_sixroots.lua")
    set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${phase_two_replay}")
    file(READ "${phase_two_replay}" replay_script)
    # The mixed route's dodge bot plays the blue SOUL's platformer with the
    # route search's planner, and phase 2.5 and the medley with the no-hit
    # recordings of asgore_phase_two_nohit. The engine's dofile reads only the
    # mod's Lua folders, so both are prepended here.
    set(platform_planner "${CMAKE_CURRENT_SOURCE_DIR}/tools/route_platforms.lua")
    set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${platform_planner}")
    file(READ "${platform_planner}" planner_script)
    file(GENERATE OUTPUT "${CMAKE_CURRENT_BINARY_DIR}/asgore_sixroots.lua" CONTENT
        "RoutePlatforms = (function()\n${planner_script}\nend)()\nSixRootsDuetRoutes = (function()\n${ASGORE_NOHIT_INPUT}\n${ASGORE_DUET_ROUTES}\nend)()\n${replay_script}")
    # Each duet has a fixed target, so the old always-strike-one-actor routes
    # are gone. This route lets the meter time out before every hit: each duet
    # must come back unchanged, and volley and scythes must reach every corner.
    set(replay "${CMAKE_CURRENT_BINARY_DIR}/asgore_phase_two_misses.lua")
    file(GENERATE OUTPUT "${replay}" CONTENT "phaseTwoTestRoute = 'misses'\n${replay_script}")
    add_test(NAME asgore_sixroots_misses COMMAND UTPRmaster encounter "${replay}"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --frames 110000)
    set_tests_properties(asgore_sixroots_misses PROPERTIES PASS_REGULAR_EXPRESSION "[0-9]+ confirmed hits: misses, [0-9]+/[0-9]+")
    foreach(phase IN ITEMS 1 1.5 2)
        add_test(NAME asgore_debug_phase_${phase} COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_debug_phase.lua"
            --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --phase ${phase} --invincible --frames 2000)
        set_tests_properties(asgore_debug_phase_${phase} PROPERTIES PASS_REGULAR_EXPRESSION "verified debug phase[ \t]+${phase}[ \t]+true")
    endforeach()
    add_test(NAME asgore_debug_vulnerable COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_debug_phase.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --phase 1.5 --frames 2000)
    set_tests_properties(asgore_debug_vulnerable PROPERTIES PASS_REGULAR_EXPRESSION "verified debug phase[ \t]+1.5[ \t]+false")
    add_test(NAME asgore_checkpoint COMMAND ${CMAKE_COMMAND} -DTEST_PROGRAM=$<TARGET_FILE:UTPRmaster>
        "-DGAME_DEFAULT=${utpr_game_root}/Default" -P ${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_checkpoint.cmake)
    add_test(NAME asgore_death_retry COMMAND ${CMAKE_COMMAND} -DTEST_PROGRAM=$<TARGET_FILE:UTPRmaster>
        "-DGAME_DEFAULT=${utpr_game_root}/Default" -P ${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_death_retry.cmake)
    add_test(NAME asgore_saved_spell COMMAND ${CMAKE_COMMAND} -DTEST_PROGRAM=$<TARGET_FILE:UTPRmaster>
        "-DGAME_DEFAULT=${utpr_game_root}/Default" -P ${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_saved_spell.cmake)
    add_test(NAME asgore_counter_turns COMMAND ${CMAKE_COMMAND} -DCOUNTER_TURNS=ON -DTEST_PROGRAM=$<TARGET_FILE:UTPRmaster>
        "-DGAME_DEFAULT=${utpr_game_root}/Default" -P ${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_saved_spell.cmake)
    add_test(NAME asgore_bowed_dodge COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_bowed_dodge.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --frames 1700)
    set_tests_properties(asgore_bowed_dodge PROPERTIES PASS_REGULAR_EXPRESSION "bowed timeout dodge and trident block verified")
    add_test(NAME asgore_music COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_music.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --frames 2600)
    set_tests_properties(asgore_music PROPERTIES PASS_REGULAR_EXPRESSION "Asgore music transition verified")
    add_test(NAME asgore_final_practice COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_final_practice.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --attack ASGORE_phase1_final --frames 12000)
    set_tests_properties(asgore_final_practice PROPERTIES PASS_REGULAR_EXPRESSION "standalone three-furrow finale completed")
    set(final_stop "")
    foreach(final_side IN ITEMS -1 1)
        set(final_route "${CMAKE_CURRENT_BINARY_DIR}/final-routes/side${final_side}.lua")
        configure_file(tests/asgore_final_combinations.lua.in "${final_route}" @ONLY)
        add_test(NAME asgore_final_route_${final_side} COMMAND UTPRmaster encounter "${final_route}"
            --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --attack ASGORE_phase1_final --frames 12000)
        set_tests_properties(asgore_final_route_${final_side} PROPERTIES PASS_REGULAR_EXPRESSION "combined finale cleared without damage")
    endforeach()
    set(final_side 1)
    set(final_stop ceiling)
    configure_file(tests/asgore_final_combinations.lua.in "${CMAKE_CURRENT_BINARY_DIR}/final-routes/ceiling.lua" @ONLY)
    add_test(NAME asgore_final_ceiling COMMAND UTPRmaster encounter "${CMAKE_CURRENT_BINARY_DIR}/final-routes/ceiling.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --attack ASGORE_phase1_final --frames 12000)
    set_tests_properties(asgore_final_ceiling PROPERTIES PASS_REGULAR_EXPRESSION "the tall flame reached the stationary soul at the ceiling")
    set(final_stop rock)
    configure_file(tests/asgore_final_combinations.lua.in "${CMAKE_CURRENT_BINARY_DIR}/final-routes/camp.lua" @ONLY)
    add_test(NAME asgore_final_broken_shelter COMMAND UTPRmaster encounter "${CMAKE_CURRENT_BINARY_DIR}/final-routes/camp.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --attack ASGORE_phase1_final --frames 12000)
    set_tests_properties(asgore_final_broken_shelter PROPERTIES PASS_REGULAR_EXPRESSION "the shattered slab cannot shelter the second blast")
    set(final_stop island)
    configure_file(tests/asgore_final_combinations.lua.in "${CMAKE_CURRENT_BINARY_DIR}/final-routes/island.lua" @ONLY)
    add_test(NAME asgore_final_stationary_soul COMMAND UTPRmaster encounter "${CMAKE_CURRENT_BINARY_DIR}/final-routes/island.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --attack ASGORE_phase1_final --frames 12000)
    set_tests_properties(asgore_final_stationary_soul PROPERTIES PASS_REGULAR_EXPRESSION "lava overtook the stationary soul")
    set(final_stop fireball)
    configure_file(tests/asgore_final_combinations.lua.in "${CMAKE_CURRENT_BINARY_DIR}/final-routes/fireball.lua" @ONLY)
    add_test(NAME asgore_final_fireball_hit COMMAND UTPRmaster encounter "${CMAKE_CURRENT_BINARY_DIR}/final-routes/fireball.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --attack ASGORE_phase1_final --frames 12000)
    set_tests_properties(asgore_final_fireball_hit PROPERTIES PASS_REGULAR_EXPRESSION "the fireball hit the undeflected route")
    foreach(skip_at IN ITEMS speech memory rise tears)
        set(skip_test "${CMAKE_CURRENT_BINARY_DIR}/final-skip/${skip_at}.lua")
        configure_file(tests/asgore_final_skip.lua.in "${skip_test}" @ONLY)
        add_test(NAME asgore_final_skip_${skip_at} COMMAND UTPRmaster encounter "${skip_test}"
            --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --attack ASGORE_phase1_final --frames 12000)
        set_tests_properties(asgore_final_skip_${skip_at} PROPERTIES PASS_REGULAR_EXPRESSION "completed finale after skipping ${skip_at}")
    endforeach()
    add_test(NAME asgore_buttons COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_buttons.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --frames 800)
    set_tests_properties(asgore_buttons PROPERTIES PASS_REGULAR_EXPRESSION "three Asgore buttons and MERCY replacement verified")
    add_test(NAME monster_results COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/monster_results.lua" --frames 160)
    set_tests_properties(monster_results PROPERTIES PASS_REGULAR_EXPRESSION "spare and kill rewards verified")
    add_test(NAME attack_transition COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/attack_transition.lua" --frames 130)
    add_test(NAME pause_interface COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/pause_interface.lua" --frames 100)
    set_tests_properties(pause_interface PROPERTIES PASS_REGULAR_EXPRESSION "resumed item selection, both dialogues and attack timing")
    add_test(NAME wave_timer COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/wave_timer.lua"
        --mod "${utpr_game_root}/Mods/Examples" --frames 40)
    set_tests_properties(wave_timer PROPERTIES PASS_REGULAR_EXPRESSION "timed wave excluded eight paused frames")
    add_test(NAME projectile_lifetime COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/projectile_lifetime.lua" ${projectile_test_args} --frames 60)
    set_tests_properties(projectile_lifetime PROPERTIES PASS_REGULAR_EXPRESSION "projectile contacts across battle states verified")
    add_test(NAME scene_layers COMMAND UTPRmaster battle "${CMAKE_CURRENT_SOURCE_DIR}/tests/scene_layers.lua" --frames 3)
    set_tests_properties(scene_layers PROPERTIES PASS_REGULAR_EXPRESSION "sprite and projectile layers verified")
    set_tests_properties(attack_transition PROPERTIES PASS_REGULAR_EXPRESSION "attack target faded with arena")
    add_test(NAME battle_selection COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/battle_selection.lua" --frames 180)
    set_tests_properties(battle_selection PROPERTIES PASS_REGULAR_EXPRESSION "battle selection and monster check verified")
    add_test(NAME monster_speech COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/monster_speech.lua" --frames 180)
    set_tests_properties(monster_speech PROPERTIES PASS_REGULAR_EXPRESSION "simultaneous monster dialogue and skip controls verified")
    add_test(NAME monster_pages COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/monster_pages.lua" --frames 100)
    set_tests_properties(monster_pages PROPERTIES PASS_REGULAR_EXPRESSION "repeating dialogue and encounter line breaks verified")
    add_test(NAME fight_timeout COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/fight_timeout.lua" --frames 220)
    set_tests_properties(fight_timeout PROPERTIES PASS_REGULAR_EXPRESSION "stationary misses overlap the next turn")
    add_test(NAME fight_damage COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/fight_damage.lua" --frames 135)
    set_tests_properties(fight_damage PROPERTIES PASS_REGULAR_EXPRESSION "damage, styled defense miss and healing labels verified")
    add_test(NAME fight_precision COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/fight_precision.lua" --frames 800)
    set_tests_properties(fight_precision PROPERTIES PASS_REGULAR_EXPRESSION "center hit, edge hit and timeout")
    add_test(NAME fight_targets COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/fight_targets.lua" --frames 650)
    set_tests_properties(fight_targets PROPERTIES PASS_REGULAR_EXPRESSION "three retarget timings verified")
    file(GLOB tutorial_waves "${CMAKE_CURRENT_SOURCE_DIR}/../Lua/Waves/bullettest_*.lua")
    foreach(wave IN LISTS tutorial_waves)
        get_filename_component(name "${wave}" NAME_WE)
        add_test(NAME ${name} COMMAND UTPRmaster battle "${wave}" --frames 240)
    endforeach()
    add_test(NAME runtime COMMAND UTPRmaster battle "${CMAKE_CURRENT_SOURCE_DIR}/tests/runtime.lua" --frames 120)
    add_test(NAME projectile_damage COMMAND UTPRmaster battle "${CMAKE_CURRENT_SOURCE_DIR}/tests/projectile_damage.lua" --frames 5)
    set_tests_properties(projectile_damage PROPERTIES PASS_REGULAR_EXPRESSION "projectile defense and immunity verified")
    add_test(NAME trident_collision COMMAND UTPRmaster battle "${CMAKE_CURRENT_SOURCE_DIR}/tests/trident_collision.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --frames 20)
    set_tests_properties(trident_collision PROPERTIES PASS_REGULAR_EXPRESSION "trident edge hits and misses verified")
    add_test(NAME trident_colors COMMAND UTPRmaster battle "${CMAKE_CURRENT_SOURCE_DIR}/tests/trident_colors.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --frames 210)
    set_tests_properties(trident_colors PROPERTIES PASS_REGULAR_EXPRESSION "orange, cyan and red swing contacts verified")
    add_test(NAME asgore_fire_damage COMMAND UTPRmaster battle "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_fire_damage.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --frames 32)
    set_tests_properties(asgore_fire_damage PROPERTIES PASS_REGULAR_EXPRESSION "fire contact damage, recovery and ignition verified")
    add_test(NAME asgore_burn COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/asgore_burn.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --attack ASGORE_phase1_fireballs --frames 2000)
    set_tests_properties(asgore_burn PROPERTIES PASS_REGULAR_EXPRESSION "burn timing, health bar and Cold verified")
    add_test(NAME dialogue COMMAND UTPRmaster battle "${CMAKE_CURRENT_SOURCE_DIR}/tests/dialogue.lua" --frames 240)
    add_test(NAME text_parent COMMAND UTPRmaster battle "${CMAKE_CURRENT_SOURCE_DIR}/tests/text_parent.lua" --frames 2)
    set_tests_properties(text_parent PROPERTIES PASS_REGULAR_EXPRESSION "text position, glyph rotation, detachment and removal verified")
    foreach(mode IN ITEMS battle overworld)
        add_test(NAME text_health_${mode} COMMAND UTPRmaster ${mode} "${CMAKE_CURRENT_SOURCE_DIR}/tests/text_health.lua"
            --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --default "${utpr_game_root}/Default" --frames 10)
        set_tests_properties(text_health_${mode} PROPERTIES PASS_REGULAR_EXPRESSION "health commands and sound verified")
    endforeach()
    add_test(NAME letter_sprites COMMAND UTPRmaster battle "${CMAKE_CURRENT_SOURCE_DIR}/tests/letter_sprites.lua" --frames 30)
    set_tests_properties(letter_sprites PROPERTIES PASS_REGULAR_EXPRESSION "native letter sprites verified")
    foreach(mode IN ITEMS encounter overworld)
        add_test(NAME items_${mode} COMMAND UTPRmaster ${mode} "${CMAKE_CURRENT_SOURCE_DIR}/tests/item_menu.lua" --frames 10000)
        set_tests_properties(items_${mode} PROPERTIES PASS_REGULAR_EXPRESSION "menu completed delayed recovery")
    endforeach()
    add_test(NAME items_encounter_ru COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/item_menu.lua" --frames 10000)
    file(MAKE_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/test-profiles/items_encounter_ru")
    file(WRITE "${CMAKE_CURRENT_BINARY_DIR}/test-profiles/items_encounter_ru/settings.ini"
        "UTPRmaster settings 1\nvolume=0\nfullscreen=0\nwasd=0\nscale=1\nsafeMode=0\nlanguage=1\n")
    set_tests_properties(items_encounter_ru PROPERTIES PASS_REGULAR_EXPRESSION "menu completed delayed recovery[ \t]+ru")
    add_test(NAME portraits COMMAND UTPRmaster overworld "${CMAKE_CURRENT_SOURCE_DIR}/tests/portraits.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --default "${utpr_game_root}/Default" --frames 120)
    set_tests_properties(portraits PROPERTIES PASS_REGULAR_EXPRESSION "static and animated portraits completed")
    add_test(NAME overworld_effects COMMAND UTPRmaster overworld "${CMAKE_CURRENT_SOURCE_DIR}/tests/overworld_effects.lua" --frames 100)
    set_tests_properties(overworld_effects PROPERTIES PASS_REGULAR_EXPRESSION "screen effects completed")
    add_test(NAME shop COMMAND UTPRmaster shop "${CMAKE_CURRENT_SOURCE_DIR}/tests/shop.lua" --frames 180)
    add_test(NAME shop_limits COMMAND UTPRmaster shop "${CMAKE_CURRENT_SOURCE_DIR}/tests/shop_limits.lua" --frames 145)
    add_test(NAME shop_prices COMMAND UTPRmaster shop "${CMAKE_CURRENT_SOURCE_DIR}/tests/shop_prices.lua" --frames 40)
    set_tests_properties(shop_prices PROPERTIES PASS_REGULAR_EXPRESSION "scripted prices, balance cap and purchased equipment verified")
    add_test(NAME shop_interrupt COMMAND UTPRmaster shop "${CMAKE_CURRENT_SOURCE_DIR}/tests/shop_interrupt.lua" --frames 90)
    set_tests_properties(shop_interrupt PROPERTIES PASS_REGULAR_EXPRESSION "merchant restored both selected items")
    set_tests_properties(shop_limits PROPERTIES PASS_REGULAR_EXPRESSION "shop refusals and multi-page topic verified")
    file(MAKE_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/test-mod")
    foreach(source IN ITEMS bundle default)
        set(font_default "${CMAKE_CURRENT_BINARY_DIR}/test-mod")
        if(source STREQUAL "default")
            set(font_default "${utpr_game_root}/Default")
        endif()
        add_test(NAME fonts_${source} COMMAND UTPRmaster battle "${CMAKE_CURRENT_SOURCE_DIR}/tests/fonts.lua"
            --mod "${CMAKE_CURRENT_BINARY_DIR}/test-mod" --default "${font_default}" --frames 1)
    endforeach()
    file(MAKE_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/test-font-encodings/Sprites/UI/Fonts")
    foreach(voice IN ITEMS tem3 uifont)
        configure_file("${CMAKE_CURRENT_SOURCE_DIR}/../Sounds/blink.wav"
            "${CMAKE_CURRENT_BINARY_DIR}/test-font-encodings/Sounds/Voices/${voice}.wav" COPYONLY)
    endforeach()
    add_test(NAME fonts_relocated COMMAND ${CMAKE_COMMAND} -DTEST_PROGRAM=$<TARGET_FILE:UTPRmaster>
        -DASSETS=$<TARGET_FILE_DIR:UTPRmaster>/assets/Fonts -DTEST_BINARY_DIR=${CMAKE_CURRENT_BINARY_DIR}
        -P ${CMAKE_CURRENT_SOURCE_DIR}/tests/relocated_fonts.cmake)
    add_test(NAME font_encodings COMMAND UTPRmaster battle "${CMAKE_CURRENT_SOURCE_DIR}/tests/font_encodings.lua"
        --mod "${CMAKE_CURRENT_BINARY_DIR}/test-font-encodings" --default "${CMAKE_CURRENT_BINARY_DIR}/test-mod" --frames 15)
    set_tests_properties(font_encodings PROPERTIES PASS_REGULAR_EXPRESSION "UTF-16 and Latin-1 font glyphs measured")
    add_test(NAME shaders COMMAND UTPRmaster battle "${CMAKE_CURRENT_SOURCE_DIR}/tests/shaders.lua"
        --mod "${CMAKE_CURRENT_BINARY_DIR}/test-mod" --frames 60)
    add_test(NAME files COMMAND UTPRmaster battle "${CMAKE_CURRENT_SOURCE_DIR}/tests/files.lua"
        --mod "${CMAKE_CURRENT_BINARY_DIR}/test-mod" --frames 1)
    add_test(NAME scene_transition COMMAND UTPRmaster overworld "${CMAKE_CURRENT_SOURCE_DIR}/tests/travel/Lua/Events/gate.lua"
        --default "${utpr_game_root}/Default" --frames 60)
    set_tests_properties(scene_transition PROPERTIES PASS_REGULAR_EXPRESSION "travel round trip verified")
    add_test(NAME scene_transition_parallel COMMAND UTPRmaster overworld test2
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/tests/travel" --default "${CMAKE_CURRENT_SOURCE_DIR}/tests/travel" --frames 120)
    set_tests_properties(scene_transition_parallel PROPERTIES
        ENVIRONMENT "UTPR_OVERWORLD_ASSETS=${CMAKE_CURRENT_SOURCE_DIR}/tests/travel/ow-assets"
        PASS_REGULAR_EXPRESSION "travel round trip verified")
    foreach(mode IN ITEMS normal instant)
        configure_file(tests/travel/Lua/Events/shop_gate.lua "${CMAKE_CURRENT_BINARY_DIR}/travel-tests/shop_${mode}.lua" COPYONLY)
        add_test(NAME shop_transition_${mode} COMMAND UTPRmaster overworld "${CMAKE_CURRENT_BINARY_DIR}/travel-tests/shop_${mode}.lua"
            --mod "${CMAKE_CURRENT_SOURCE_DIR}/tests/travel" --default "${utpr_game_root}/Default" --frames 360)
        set_tests_properties(shop_transition_${mode} PROPERTIES PASS_REGULAR_EXPRESSION "shop round trip verified")
    endforeach()
    foreach(mode IN ITEMS flee custom victory spare)
        configure_file(tests/travel/Lua/Events/reward_gate.lua "${CMAKE_CURRENT_BINARY_DIR}/travel-tests/reward_${mode}.lua" COPYONLY)
        add_test(NAME reward_${mode} COMMAND UTPRmaster overworld "${CMAKE_CURRENT_BINARY_DIR}/travel-tests/reward_${mode}.lua"
            --mod "${CMAKE_CURRENT_SOURCE_DIR}/tests/travel" --default "${utpr_game_root}/Default" --frames 160)
        set_tests_properties(reward_${mode} PROPERTIES PASS_REGULAR_EXPRESSION "reward round trip verified")
    endforeach()
    foreach(mode IN ITEMS normal fast)
        configure_file(tests/travel/Lua/Events/gate.lua "${CMAKE_CURRENT_BINARY_DIR}/travel-tests/${mode}.lua" COPYONLY)
        add_test(NAME scene_transition_${mode} COMMAND UTPRmaster overworld "${CMAKE_CURRENT_BINARY_DIR}/travel-tests/${mode}.lua"
            --mod "${CMAKE_CURRENT_SOURCE_DIR}/tests/travel" --default "${utpr_game_root}/Default" --frames 150)
        set_tests_properties(scene_transition_${mode} PROPERTIES PASS_REGULAR_EXPRESSION "travel round trip verified")
    endforeach()
    add_test(NAME overworld_exits COMMAND ${CMAKE_COMMAND} -DTEST_PROGRAM=$<TARGET_FILE:UTPRmaster>
        -DASSETS=$<TARGET_FILE_DIR:UTPRmaster>/ow-assets -DTEST_BINARY_DIR=${CMAKE_CURRENT_BINARY_DIR}
        -P ${CMAKE_CURRENT_SOURCE_DIR}/tests/npc/portal_route.cmake)
    set_tests_properties(overworld_exits PROPERTIES SKIP_REGULAR_EXPRESSION "Install the overworld assets")
    add_test(NAME player_map_transfer COMMAND ${CMAKE_COMMAND} -DTEST_PROGRAM=$<TARGET_FILE:UTPRmaster>
        -DASSETS=$<TARGET_FILE_DIR:UTPRmaster>/ow-assets -DTEST_BINARY_DIR=${CMAKE_CURRENT_BINARY_DIR}
        "-DGAME_ROOT=${utpr_game_root}" -DREPLAY=player_transfer -P ${CMAKE_CURRENT_SOURCE_DIR}/tests/npc/map_replay.cmake)
    set_tests_properties(player_map_transfer PROPERTIES SKIP_REGULAR_EXPRESSION "Install the overworld assets")
    function(add_snow_replay test_name route script)
        if(EXISTS "${utpr_game_root}/Mods/Examples 2/Lua/Events/${script}.lua")
            add_test(NAME ${test_name} COMMAND ${CMAKE_COMMAND} -DTEST_PROGRAM=$<TARGET_FILE:UTPRmaster>
                -DASSETS=$<TARGET_FILE_DIR:UTPRmaster>/ow-assets -DTEST_BINARY_DIR=${CMAKE_CURRENT_BINARY_DIR}
                "-DGAME_ROOT=${utpr_game_root}" -DREPLAY=${route} -P ${CMAKE_CURRENT_SOURCE_DIR}/tests/npc/map_replay.cmake)
            set_tests_properties(${test_name} PROPERTIES SKIP_REGULAR_EXPRESSION "Install the overworld assets")
        endif()
    endfunction()
    add_snow_replay(ladder_to_shop ladder Ladder)
    if(EXISTS "${utpr_game_root}/Mods/Examples/Lua/Events/EventTest.lua")
        foreach(route IN ITEMS mk_dog asriel_dog chara_dog booster_dog frisk_stare)
            add_test(NAME ${route} COMMAND ${CMAKE_COMMAND} -DTEST_PROGRAM=$<TARGET_FILE:UTPRmaster>
                -DASSETS=$<TARGET_FILE_DIR:UTPRmaster>/ow-assets -DTEST_BINARY_DIR=${CMAKE_CURRENT_BINARY_DIR}
                "-DGAME_ROOT=${utpr_game_root}" -DREPLAY=${route} -P ${CMAKE_CURRENT_SOURCE_DIR}/tests/npc/map_replay.cmake)
            set_tests_properties(${route} PROPERTIES SKIP_REGULAR_EXPRESSION "Install the overworld assets")
        endforeach()
    endif()
    if(EXISTS "${utpr_game_root}/Mods/Examples 2/Lua/Shops/Dummy.lua")
        add_test(NAME merchant_inventory COMMAND ${CMAKE_COMMAND} -DTEST_PROGRAM=$<TARGET_FILE:UTPRmaster>
            -DASSETS=$<TARGET_FILE_DIR:UTPRmaster>/ow-assets -DTEST_BINARY_DIR=${CMAKE_CURRENT_BINARY_DIR}
            "-DGAME_ROOT=${utpr_game_root}" -P ${CMAKE_CURRENT_SOURCE_DIR}/tests/npc/merchant_trip.cmake)
        set_tests_properties(merchant_inventory PROPERTIES SKIP_REGULAR_EXPRESSION "Install the overworld assets")
    endif()
    foreach(response IN ITEMS Accept Decline)
        add_snow_replay(booster_guide_${response} ${response} Secret/caf144b2)
    endforeach()
    foreach(approach IN ITEMS fromLeft fromRight)
        add_snow_replay(frisk_fall_${approach} ${approach} Secret/dac97760)
    endforeach()
    add_snow_replay(chara_cliff Chara Secret/bee6bcfc)
    add_snow_replay(asriel_help AcceptHelp Secret/68302eae)
    add_snow_replay(asriel_decline DeclineHelp Secret/68302eae)
    add_test(NAME npc_interaction COMMAND UTPRmaster overworld interaction
        --default "${CMAKE_CURRENT_SOURCE_DIR}/tests/npc/Default" --frames 94)
    set_tests_properties(npc_interaction PROPERTIES
        ENVIRONMENT "UTPR_OVERWORLD_ASSETS=${CMAKE_CURRENT_SOURCE_DIR}/tests/npc/ow-assets"
        PASS_REGULAR_EXPRESSION "facing, nearest event, touch re-entry and wall sliding verified")
    add_test(NAME map_initialization COMMAND UTPRmaster overworld initialization
        --default "${CMAKE_CURRENT_SOURCE_DIR}/tests/npc/Default" --frames 30)
    set_tests_properties(map_initialization PROPERTIES
        ENVIRONMENT "UTPR_OVERWORLD_ASSETS=${CMAKE_CURRENT_SOURCE_DIR}/tests/npc/ow-assets"
        PASS_REGULAR_EXPRESSION "ordered map initialization verified")
    add_test(NAME map_parallel_events COMMAND UTPRmaster overworld parallel
        --default "${CMAKE_CURRENT_SOURCE_DIR}/tests/npc/Default" --frames 20)
    set_tests_properties(map_parallel_events PROPERTIES
        ENVIRONMENT "UTPR_OVERWORLD_ASSETS=${CMAKE_CURRENT_SOURCE_DIR}/tests/npc/ow-assets"
        PASS_REGULAR_EXPRESSION "parallel event scheduling verified")
    add_test(NAME map_event_errors COMMAND ${CMAKE_COMMAND} -DTEST_PROGRAM=$<TARGET_FILE:UTPRmaster>
        -DTEST_BINARY_DIR=${CMAKE_CURRENT_BINARY_DIR} -P ${CMAKE_CURRENT_SOURCE_DIR}/tests/npc/event_errors.cmake)
    add_test(NAME map_event_geometry COMMAND UTPRmaster overworld geometry
        --default "${CMAKE_CURRENT_SOURCE_DIR}/tests/npc/Default" --frames 160)
    set_tests_properties(map_event_geometry PROPERTIES
        ENVIRONMENT "UTPR_OVERWORLD_ASSETS=${CMAKE_CURRENT_SOURCE_DIR}/tests/npc/ow-assets"
        PASS_REGULAR_EXPRESSION "texture dimensions, scene pose and live NPC collider verified"
        FAIL_REGULAR_EXPRESSION "stack traceback:")
    add_test(NAME overworld_menu COMMAND UTPRmaster overworld menu
        --default "${CMAKE_CURRENT_SOURCE_DIR}/tests/npc/Default" --frames 380)
    set_tests_properties(overworld_menu PROPERTIES
        ENVIRONMENT "UTPR_OVERWORLD_ASSETS=${CMAKE_CURRENT_SOURCE_DIR}/tests/npc/ow-assets"
        PASS_REGULAR_EXPRESSION "overworld equip, drop, empty inventory and cellphone pause verified")
    set_tests_properties(npc_interaction map_initialization map_parallel_events overworld_menu PROPERTIES
        FAIL_REGULAR_EXPRESSION "stack traceback:")
    if(EXISTS "${utpr_game_root}/Mods/Examples/Lua/Events/BoxTest.lua")
        add_test(NAME overworld_choice COMMAND UTPRmaster overworld "${CMAKE_CURRENT_SOURCE_DIR}/tests/overworld_choice.lua"
            --mod "${utpr_game_root}/Mods/Examples" --default "${utpr_game_root}/Default" --frames 300)
        set_tests_properties(overworld_choice PROPERTIES PASS_REGULAR_EXPRESSION "both chest branches verified")
    endif()
    if(EXISTS "${utpr_game_root}/Mods/@0.5.0_SEE_CRATE/Lua/Encounters/TheFinalChoice.lua")
        add_test(NAME story_route COMMAND ${CMAKE_COMMAND} -DTEST_PROGRAM=$<TARGET_FILE:UTPRmaster>
            -DASSETS=$<TARGET_FILE_DIR:UTPRmaster>/ow-assets -DTEST_BINARY_DIR=${CMAKE_CURRENT_BINARY_DIR}
            "-DGAME_ROOT=${utpr_game_root}" -P ${CMAKE_CURRENT_SOURCE_DIR}/tests/story/replay.cmake)
        set_tests_properties(story_route PROPERTIES SKIP_REGULAR_EXPRESSION "Install the overworld assets")
    endif()
    if(EXISTS "${utpr_game_root}/Mods/@OverWorld Test/Lua/Events/Secret/8ba3f2c2.lua")
        add_test(NAME mk_bridge COMMAND ${CMAKE_COMMAND} -DTEST_PROGRAM=$<TARGET_FILE:UTPRmaster>
            -DMAP_FILE=$<TARGET_FILE_DIR:UTPRmaster>/ow-assets/test4.map -DTEST_BINARY_DIR=${CMAKE_CURRENT_BINARY_DIR}
            "-DGAME_ROOT=${utpr_game_root}" -P ${CMAKE_CURRENT_SOURCE_DIR}/tests/npc/mk_replay.cmake)
        set_tests_properties(mk_bridge PROPERTIES SKIP_REGULAR_EXPRESSION "Install the overworld assets")
    endif()
    if(EXISTS "${utpr_game_root}/../ow-assets/last_corridor.map")
        add_test(NAME castle_audience_and_retry COMMAND ${CMAKE_COMMAND} -DTEST_PROGRAM=$<TARGET_FILE:UTPRmaster>
            "-DGAME_DEFAULT=${utpr_game_root}/Default" "-DASSETS=$<TARGET_FILE_DIR:UTPRmaster>/ow-assets"
            -P ${CMAKE_CURRENT_SOURCE_DIR}/tests/castle.cmake)
    endif()
    if(EXISTS "${utpr_game_root}/../ow-assets/castle_barrier_chamber.map")
        add_test(NAME barrier_phase_three_retry COMMAND ${CMAKE_COMMAND} -DTEST_PROGRAM=$<TARGET_FILE:UTPRmaster>
            "-DGAME_DEFAULT=${utpr_game_root}/Default" "-DASSETS=$<TARGET_FILE_DIR:UTPRmaster>/ow-assets"
            -P ${CMAKE_CURRENT_SOURCE_DIR}/tests/barrier_retry.cmake)
        add_test(NAME castle_epilogue_walk COMMAND ${CMAKE_COMMAND} -DTEST_PROGRAM=$<TARGET_FILE:UTPRmaster>
            "-DGAME_DEFAULT=${utpr_game_root}/Default" "-DASSETS=$<TARGET_FILE_DIR:UTPRmaster>/ow-assets"
            -P ${CMAKE_CURRENT_SOURCE_DIR}/tests/epilogue_walk.cmake)
        add_test(NAME epilogue_camp_save COMMAND ${CMAKE_COMMAND} -DTEST_PROGRAM=$<TARGET_FILE:UTPRmaster>
            "-DGAME_DEFAULT=${utpr_game_root}/Default" "-DASSETS=$<TARGET_FILE_DIR:UTPRmaster>/ow-assets"
            -P ${CMAKE_CURRENT_SOURCE_DIR}/tests/camp_save.cmake)
    endif()
    add_test(NAME checkpoint_respawn COMMAND ${CMAKE_COMMAND} -DTEST_PROGRAM=$<TARGET_FILE:UTPRmaster>
        -DTEST_BINARY_DIR=${CMAKE_CURRENT_BINARY_DIR} "-DGAME_DEFAULT=${utpr_game_root}/Default"
        -P ${CMAKE_CURRENT_SOURCE_DIR}/tests/death/checkpoint.cmake)
    add_test(NAME battle_revival COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/death/revive.lua" --frames 720)
    set_tests_properties(battle_revival PROPERTIES PASS_REGULAR_EXPRESSION "revived player in the same encounter")
    add_test(NAME death_screen_skip COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/death/skip.lua" --frames 450)
    set_tests_properties(death_screen_skip PROPERTIES PASS_REGULAR_EXPRESSION "skipped both revivals")
    add_test(NAME asgore_lethal_hit COMMAND UTPRmaster encounter "${CMAKE_CURRENT_SOURCE_DIR}/tests/death/asgore_hit.lua"
        --mod "${CMAKE_CURRENT_SOURCE_DIR}/.." --attack ASGORE_phase1_trident --frames 1500)
    set_tests_properties(asgore_lethal_hit PROPERTIES PASS_REGULAR_EXPRESSION "survived first lethal projectile and revived after the second")
    get_property(engine_tests DIRECTORY PROPERTY TESTS)
    foreach(engine_test IN LISTS engine_tests)
        set_property(TEST ${engine_test} APPEND PROPERTY ENVIRONMENT
            "UTPR_SAVE_DIR=${CMAKE_CURRENT_BINARY_DIR}/test-profiles/${engine_test}")
    endforeach()
endif()
