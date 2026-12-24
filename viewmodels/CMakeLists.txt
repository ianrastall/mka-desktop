add_library(viewmodels STATIC
    include/mkaplayer/main_view_model.hpp
    src/main_view_model.cpp
)
target_include_directories(viewmodels PUBLIC include)
target_link_libraries(viewmodels PUBLIC Qt6::Core Qt6::Gui core services PRIVATE titania::settings)
titania_set_warnings(viewmodels)
target_compile_definitions(viewmodels PRIVATE MKA_PROJECT_VERSION="${PROJECT_VERSION}")
set_target_properties(viewmodels PROPERTIES AUTOMOC ON)
