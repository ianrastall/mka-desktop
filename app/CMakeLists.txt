titania_add_app(app
    OUTPUT_NAME MkaDesktop
    DISPLAY_NAME "MKA Desktop"
    ICON resources/app.ico
    SOURCES panel_surface.cpp panel_surface.hpp city_view.cpp city_view.hpp main.cpp main_window.cpp main_window.hpp album_notes_dialog.cpp album_notes_dialog.hpp
)
target_link_libraries(app PRIVATE viewmodels titania::ui_docking Qt6::Network)
qt_add_resources(app app_icon PREFIX "/" BASE resources FILES resources/app.ico)
find_program(FXC fxc REQUIRED)
foreach(stage IN ITEMS vs ps)
    string(TOUPPER "${stage}" entry)
    set(header "${CMAKE_CURRENT_BINARY_DIR}/city_${stage}.h")
    add_custom_command(OUTPUT "${header}" COMMAND "${FXC}" /nologo /O3 /T ${stage}_5_0
        /E ${entry} /Vn city_${stage} /Fh "${header}" "${CMAKE_CURRENT_SOURCE_DIR}/tube_city.hlsl"
        DEPENDS tube_city.hlsl VERBATIM)
    list(APPEND shader_headers "${header}")
endforeach()
add_library(city STATIC city_renderer.cpp city_renderer.hpp music_camera.hpp ${shader_headers})
target_include_directories(city PRIVATE "${CMAKE_CURRENT_BINARY_DIR}" PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}")
target_link_libraries(city PUBLIC Qt6::Gui PRIVATE d3d11)
titania_set_warnings(city)
target_link_libraries(app PRIVATE city)
