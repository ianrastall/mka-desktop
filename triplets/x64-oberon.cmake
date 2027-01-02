set(VCPKG_TARGET_ARCHITECTURE x64)
set(VCPKG_CRT_LINKAGE dynamic)
set(VCPKG_LIBRARY_LINKAGE static)
set(VCPKG_C_FLAGS "/sdl /guard:cf /guard:ehcont")
set(VCPKG_CXX_FLAGS "/sdl /guard:cf /guard:ehcont")
set(VCPKG_LINKER_FLAGS "/guard:cf /guard:ehcont /CETCOMPAT")
# Expat 2.9.0 dispatches every internal entity kind and asserts on the unreachable default.
if(PORT STREQUAL "expat")
    string(APPEND VCPKG_C_FLAGS " /wd4703")
endif()
# libpng uses unsigned negation for its simplified read and write API.
if(PORT STREQUAL "libpng")
    string(APPEND VCPKG_C_FLAGS " /wd4146")
endif()
