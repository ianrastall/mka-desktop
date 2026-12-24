find_program(CARGO cargo REQUIRED)
set(MKA_RUST_TARGET x86_64-pc-windows-msvc)
set(MKA_CARGO_DIR "${CMAKE_BINARY_DIR}/cargo")
set(MKA_CARGO_ARGS --locked --target-dir "${MKA_CARGO_DIR}")
if(CMAKE_BUILD_TYPE STREQUAL "Release")
    list(APPEND MKA_CARGO_ARGS --release)
    set(cargo_profile release)
else()
    set(cargo_profile debug)
endif()
set(cargo_bin "${MKA_CARGO_DIR}/${MKA_RUST_TARGET}/${cargo_profile}")
set(stage "${CMAKE_RUNTIME_OUTPUT_DIRECTORY}")
set(rust_library "${cargo_bin}/mka_player_native.lib")
set(cli_exe "${stage}/mka-desktop-cli.exe")
set(abi_dll "${stage}/mka_player_ffi.dll")
set(abi_lib "${cargo_bin}/mka_player_ffi.dll.lib")
set(engine_dll "${stage}/libmpv-2.dll")
file(GLOB_RECURSE rust_sources CONFIGURE_DEPENDS
    "${PROJECT_SOURCE_DIR}/core/*.rs" "${PROJECT_SOURCE_DIR}/core/Cargo.toml"
    "${PROJECT_SOURCE_DIR}/cli/*.rs" "${PROJECT_SOURCE_DIR}/cli/Cargo.toml"
    "${PROJECT_SOURCE_DIR}/proto/*.proto")
add_custom_command(
    OUTPUT "${rust_library}" "${cli_exe}" "${abi_dll}" "${abi_lib}" "${engine_dll}"
    COMMAND "${CARGO}" build --workspace ${MKA_CARGO_ARGS}
    COMMAND "${CMAKE_COMMAND}" -E make_directory "${stage}"
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different "${cargo_bin}/mpharness.exe" "${cli_exe}"
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different "${cargo_bin}/mka_player_ffi.dll" "${abi_dll}"
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different "${MKA_LIBMPV_DIR}/libmpv-2.dll" "${engine_dll}"
    DEPENDS ${rust_sources} "${PROJECT_SOURCE_DIR}/Cargo.toml" "${PROJECT_SOURCE_DIR}/Cargo.lock"
        "${PROJECT_SOURCE_DIR}/rust-toolchain.toml" "${PROJECT_SOURCE_DIR}/.cargo/config.toml"
        "${MKA_LIBMPV_DIR}/libmpv-2.dll"
    WORKING_DIRECTORY "${PROJECT_SOURCE_DIR}"
    USES_TERMINAL VERBATIM)
add_custom_target(rust_core ALL DEPENDS "${rust_library}" "${cli_exe}" "${abi_dll}" "${abi_lib}" "${engine_dll}")
add_library(core STATIC IMPORTED GLOBAL)
set_target_properties(core PROPERTIES IMPORTED_LOCATION "${rust_library}"
    INTERFACE_INCLUDE_DIRECTORIES "${CMAKE_CURRENT_SOURCE_DIR}/include"
    INTERFACE_LINK_LIBRARIES "advapi32;bcrypt;ntdll;userenv;ws2_32")
add_dependencies(core rust_core)
add_library(core_c SHARED IMPORTED GLOBAL)
set_target_properties(core_c PROPERTIES IMPORTED_LOCATION "${abi_dll}" IMPORTED_IMPLIB "${abi_lib}"
    INTERFACE_INCLUDE_DIRECTORIES "${PROJECT_SOURCE_DIR}/core_c/include")
add_dependencies(core_c rust_core)
set(MKA_CARGO "${CARGO}" PARENT_SCOPE)
set(MKA_CARGO_ARGS "${MKA_CARGO_ARGS}" PARENT_SCOPE)
set(MKA_CLI "${cli_exe}" PARENT_SCOPE)
set(MKA_ENGINE "${engine_dll}" PARENT_SCOPE)
