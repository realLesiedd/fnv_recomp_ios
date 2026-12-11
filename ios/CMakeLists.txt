cmake_minimum_required(VERSION 3.25)
project(FNVRecompIOS LANGUAGES C CXX OBJC)

if(NOT CMAKE_SYSTEM_NAME STREQUAL "iOS")
    message(FATAL_ERROR "Configure with -DCMAKE_SYSTEM_NAME=iOS and the iphoneos SDK.")
endif()

set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)
set(CMAKE_C_EXTENSIONS ON)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

set(FNV_ROOT "${CMAKE_CURRENT_LIST_DIR}/.." CACHE PATH "FNV recomp source root")
set(FFMPEG_ROOT "" CACHE PATH "Prefix containing iOS arm64 FFmpeg headers and static libraries")
if(NOT FFMPEG_ROOT)
    message(FATAL_ERROR "Build FFmpeg first with tools/build_ffmpeg_ios.sh and pass -DFFMPEG_ROOT=<prefix>.")
endif()

set(FFMPEG_INCLUDE_DIR "${FFMPEG_ROOT}/include")
set(FFMPEG_AVCODEC_LIBRARY "${FFMPEG_ROOT}/lib/libavcodec.a")
set(FFMPEG_AVUTIL_LIBRARY "${FFMPEG_ROOT}/lib/libavutil.a")
foreach(_fnv_ffmpeg_file IN ITEMS
    "${FFMPEG_INCLUDE_DIR}/libavcodec/avcodec.h"
    "${FFMPEG_AVCODEC_LIBRARY}"
    "${FFMPEG_AVUTIL_LIBRARY}")
    if(NOT EXISTS "${_fnv_ffmpeg_file}")
        message(FATAL_ERROR "Missing iOS FFmpeg build output: ${_fnv_ffmpeg_file}")
    endif()
endforeach()
message(STATUS "FNV: using FFmpeg headers and static libraries from ${FFMPEG_ROOT}")

# Compile the actual FNV Windows-API/runtime and D3D9 software-renderer sources
# as arm64 iOS objects. The generated gen/ tree is deliberately absent: it is
# created locally from the owner's own FalloutNV.exe and is never uploaded to CI.
file(GLOB FNV_RUNTIME_SOURCES CONFIGURE_DEPENDS "${FNV_ROOT}/rt/*.c")
list(REMOVE_ITEM FNV_RUNTIME_SOURCES
    "${FNV_ROOT}/rt/platform_null.c"
    "${FNV_ROOT}/rt/platform_sdl.c"
)
add_library(fnv_runtime_ios OBJECT ${FNV_RUNTIME_SOURCES})
target_include_directories(fnv_runtime_ios PRIVATE
    "${FNV_ROOT}/rt"
    "${FFMPEG_INCLUDE_DIR}"
)
target_compile_definitions(fnv_runtime_ios PRIVATE
    FNV_IOS=1
    FNV_IOS_GAME_RUNTIME=1
    SDL_MAIN_HANDLED=1
    _DARWIN_C_SOURCE=1
)
target_compile_options(fnv_runtime_ios PRIVATE
    -fno-strict-aliasing
    -Wno-deprecated-declarations
    -Wno-unused-parameter
)
target_link_libraries(fnv_runtime_ios PRIVATE
    ${FFMPEG_AVCODEC_LIBRARY}
    ${FFMPEG_AVUTIL_LIBRARY}
)

# Generated code contains the user's game-specific translation. Keep this
# disabled in hosted builds; a local developer can opt in after running the
# local-only generator. This target compiles the sources for ARM64 but does not
# yet attach them to the smoke app or start the game runtime.
option(FNV_COMPILE_GENERATED_GAME "Compile local generated game C sources for iOS ARM64" OFF)
set(FNV_GENERATED_DIR "${FNV_ROOT}/gen" CACHE PATH "Local generated FNV C source directory")
if(FNV_COMPILE_GENERATED_GAME)
    file(GLOB FNV_GENERATED_FUNCTIONS CONFIGURE_DEPENDS "${FNV_GENERATED_DIR}/funcs_*.c")
    if(NOT FNV_GENERATED_FUNCTIONS)
        message(FATAL_ERROR "No local generated C functions found in ${FNV_GENERATED_DIR}; run tools/generate_game_local.py first.")
    endif()
    foreach(_fnv_generated_file IN ITEMS "${FNV_GENERATED_DIR}/table.c" "${FNV_GENERATED_DIR}/image.c")
        if(NOT EXISTS "${_fnv_generated_file}")
            message(FATAL_ERROR "Missing generated game source: ${_fnv_generated_file}")
        endif()
    endforeach()
    set(FNV_GENERATED_SOURCES ${FNV_GENERATED_FUNCTIONS}
        "${FNV_GENERATED_DIR}/table.c"
        "${FNV_GENERATED_DIR}/image.c")
    set_source_files_properties(${FNV_GENERATED_SOURCES} PROPERTIES
        COMPILE_OPTIONS "-O1;-g0;-w;-fno-strict-aliasing;-fwrapv;-ffp-contract=off")
    add_library(fnv_generated_ios OBJECT ${FNV_GENERATED_SOURCES})
    target_include_directories(fnv_generated_ios PRIVATE "${FNV_ROOT}/rt")
    target_compile_definitions(fnv_generated_ios PRIVATE FNV_IOS=1)
    message(STATUS "FNV: local generated sources enabled from ${FNV_GENERATED_DIR}")
endif()

option(FNV_BUILD_LOCAL_GAME_APP "Build the iOS app that starts the generated FNV runtime" OFF)
if(FNV_BUILD_LOCAL_GAME_APP AND NOT FNV_COMPILE_GENERATED_GAME)
    message(FATAL_ERROR "FNV_BUILD_LOCAL_GAME_APP requires FNV_COMPILE_GENERATED_GAME=ON and local generated sources.")
endif()

# iOS implements rt/platform.h natively with UIKit and CAMetalLayer. This is
# the same presentation boundary used by the desktop SDL backend, not a demo-only
# view, so the runtime can link it when the game target is assembled.
add_library(fnv_platform_ios STATIC
    platform_ios.m
    SmokeApp/FNVMetalView.m
)
target_include_directories(fnv_platform_ios PUBLIC
    "${FNV_ROOT}/rt"
    "${CMAKE_CURRENT_LIST_DIR}/SmokeApp"
)
target_compile_options(fnv_platform_ios PRIVATE -fobjc-arc)
target_link_libraries(fnv_platform_ios PRIVATE
    "-framework UIKit"
    "-framework Foundation"
    "-framework UniformTypeIdentifiers"
    "-framework Metal"
    "-framework QuartzCore"
)

# This is a real iOS app bundle used to exercise the most important platform
# assumption first: whether the process can reserve and commit the 4 GiB guest
# address window used by mem.c. It intentionally does not pretend to run FNV:
# no generated game code or proprietary game data is present in this build.
# Link the real guest VirtualAlloc implementation into the smoke app so an iPhone run
# validates mem.c itself, not just an app-local mmap approximation.
add_library(fnv_memory_smoke STATIC
    "${FNV_ROOT}/rt/mem.c"
    SmokeApp/runtime_smoke.c
)
target_include_directories(fnv_memory_smoke PRIVATE "${FNV_ROOT}/rt")
target_compile_definitions(fnv_memory_smoke PRIVATE FNV_IOS=1)

add_executable(FNVRecompSmoke MACOSX_BUNDLE SmokeApp/main.m)
target_include_directories(FNVRecompSmoke PRIVATE
    "${FNV_ROOT}/rt"
    "${CMAKE_CURRENT_LIST_DIR}/SmokeApp"
)
target_compile_options(FNVRecompSmoke PRIVATE -fobjc-arc)
set_target_properties(FNVRecompSmoke PROPERTIES
    OUTPUT_NAME "FNVRecompSmoke"
    MACOSX_BUNDLE_INFO_PLIST "${CMAKE_CURRENT_LIST_DIR}/SmokeApp/Info.plist.in"
    XCODE_ATTRIBUTE_CODE_SIGNING_ALLOWED "NO"
    XCODE_ATTRIBUTE_CODE_SIGNING_REQUIRED "NO"
    XCODE_ATTRIBUTE_IPHONEOS_DEPLOYMENT_TARGET "16.0"
)
target_link_libraries(FNVRecompSmoke PRIVATE
    fnv_memory_smoke
    fnv_platform_ios
    "-framework UIKit"
    "-framework Foundation"
    "-framework Metal"
    "-framework QuartzCore"
)

if(FNV_BUILD_LOCAL_GAME_APP)
    find_package(Python3 COMPONENTS Interpreter REQUIRED)
    file(GLOB_RECURSE FNV_APP_ASSET_FILES CONFIGURE_DEPENDS "${FNV_ROOT}/assets/*")
    set(FNV_APP_ASSETS_C "${CMAKE_CURRENT_BINARY_DIR}/fnv_embedded_assets.c")
    add_custom_command(
        OUTPUT "${FNV_APP_ASSETS_C}"
        COMMAND Python3::Interpreter "${FNV_ROOT}/tools/embed_assets.py"
            "${FNV_ROOT}/assets" "${FNV_APP_ASSETS_C}"
        DEPENDS "${FNV_ROOT}/tools/embed_assets.py" ${FNV_APP_ASSET_FILES}
        VERBATIM
    )
    add_executable(FNVRecompGame MACOSX_BUNDLE GameApp/main.m "${FNV_APP_ASSETS_C}")
    target_include_directories(FNVRecompGame PRIVATE
        "${FNV_ROOT}/rt"
        "${CMAKE_CURRENT_LIST_DIR}/SmokeApp"
    )
    target_compile_options(FNVRecompGame PRIVATE -fobjc-arc)
    set_target_properties(FNVRecompGame PROPERTIES
        OUTPUT_NAME "FNVRecompGame"
        MACOSX_BUNDLE_INFO_PLIST "${CMAKE_CURRENT_LIST_DIR}/GameApp/Info.plist.in"
        XCODE_ATTRIBUTE_CODE_SIGNING_ALLOWED "NO"
        XCODE_ATTRIBUTE_CODE_SIGNING_REQUIRED "NO"
        XCODE_ATTRIBUTE_IPHONEOS_DEPLOYMENT_TARGET "16.0"
    )
    target_link_libraries(FNVRecompGame PRIVATE
        fnv_runtime_ios
        fnv_generated_ios
        fnv_platform_ios
        ${FFMPEG_AVCODEC_LIBRARY}
        ${FFMPEG_AVUTIL_LIBRARY}
        "-framework UIKit"
        "-framework Foundation"
        "-framework Metal"
        "-framework QuartzCore"
    )
endif()
