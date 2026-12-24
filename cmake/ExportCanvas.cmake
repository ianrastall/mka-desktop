# Exports the Godot project as MkaCanvas.exe and MkaCanvas.pck. Debug and Release builds share the
# project's import folder, so only one exports at a time.
file(LOCK "${LOCK}" TIMEOUT 300)
file(MAKE_DIRECTORY "${OUT}")
execute_process(COMMAND "${GODOT}" --headless --path "${PROJECT}" --export-release Windows "${OUT}/MkaCanvas.exe"
    RESULT_VARIABLE result OUTPUT_VARIABLE output ERROR_VARIABLE output)
if(NOT result EQUAL 0 OR NOT EXISTS "${OUT}/MkaCanvas.pck")
    message(FATAL_ERROR "Godot could not export the canvas program.\n${output}")
endif()
file(TOUCH "${OUT}/MkaCanvas.exe" "${OUT}/MkaCanvas.pck")
