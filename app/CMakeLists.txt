titania_add_app(app
    OUTPUT_NAME MkaDesktop
    DISPLAY_NAME "MKA Desktop"
    ICON resources/app.ico
    SOURCES main.cpp main_window.cpp main_window.hpp album_notes_dialog.cpp album_notes_dialog.hpp
)
target_link_libraries(app PRIVATE viewmodels titania::ui_docking Qt6::Network)
qt_add_resources(app app_icon PREFIX "/" BASE resources FILES resources/app.ico)
add_dependencies(app canvas_program)
