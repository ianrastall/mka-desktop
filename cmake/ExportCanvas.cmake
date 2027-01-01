# Exports the Godot project as SophiaCanvas.exe and SophiaCanvas.pck. Debug and Release builds share the
# project's import folder, so only one exports at a time.
file(LOCK "${LOCK}" TIMEOUT 300)
file(MAKE_DIRECTORY "${OUT}")
execute_process(COMMAND "${GODOT}" --headless --path "${PROJECT}" --export-release Windows "${OUT}/SophiaCanvas.exe"
    RESULT_VARIABLE result OUTPUT_VARIABLE output ERROR_VARIABLE output)
if(NOT result EQUAL 0 OR NOT EXISTS "${OUT}/SophiaCanvas.pck")
    message(FATAL_ERROR "Godot could not export the canvas program.\n${output}")
endif()
file(TOUCH "${OUT}/SophiaCanvas.exe" "${OUT}/SophiaCanvas.pck")
