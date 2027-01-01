add_library(services STATIC
    src/canvas.cpp include/sophia/canvas.hpp
    src/process_group.cpp src/process_group.hpp
)
target_include_directories(services PUBLIC include PRIVATE src)
target_link_libraries(services PUBLIC Qt6::Core)
set_target_properties(services PROPERTIES AUTOMOC ON)
titania_set_warnings(services)

# The canvas program goes in a folder beside the player. Godot 4.8 and its Windows export template are
# needed to build it.
file(GLOB godot_folders "$ENV{LOCALAPPDATA}/Programs/Godot-4.8*")
find_program(MKA_GODOT Godot_v4.8-stable_win64_console HINTS ${godot_folders} REQUIRED
    DOC "The console program of Godot 4.8")
file(GLOB_RECURSE canvas_sources CONFIGURE_DEPENDS
    "${PROJECT_SOURCE_DIR}/canvases/*.gd" "${PROJECT_SOURCE_DIR}/canvases/*.gdshader"
    "${PROJECT_SOURCE_DIR}/canvases/*.tscn" "${PROJECT_SOURCE_DIR}/canvases/*.png"
    "${PROJECT_SOURCE_DIR}/canvases/*.jpg" "${PROJECT_SOURCE_DIR}/canvases/*.import")
list(FILTER canvas_sources EXCLUDE REGEX "/(\\.godot|tests|tools)/")
set(canvas_stage "${CMAKE_RUNTIME_OUTPUT_DIRECTORY}/canvas")
add_custom_command(OUTPUT "${canvas_stage}/SophiaCanvas.exe" "${canvas_stage}/SophiaCanvas.pck"
    COMMAND "${CMAKE_COMMAND}" "-DGODOT=${MKA_GODOT}" "-DPROJECT=${PROJECT_SOURCE_DIR}/canvases"
        "-DOUT=${canvas_stage}" "-DLOCK=${PROJECT_SOURCE_DIR}/build/canvas-export.lock"
        -P "${PROJECT_SOURCE_DIR}/cmake/ExportCanvas.cmake"
    DEPENDS ${canvas_sources} "${PROJECT_SOURCE_DIR}/canvases/project.godot"
        "${PROJECT_SOURCE_DIR}/canvases/export_presets.cfg" "${PROJECT_SOURCE_DIR}/cmake/ExportCanvas.cmake"
    VERBATIM)
add_custom_target(canvas_program ALL DEPENDS "${canvas_stage}/SophiaCanvas.exe" "${canvas_stage}/SophiaCanvas.pck")
