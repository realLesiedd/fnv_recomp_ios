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

include(FetchContent)
set(SDL_SHARED OFF CACHE BOOL "Build SDL as a static library" FORCE)
set(SDL_STATIC ON CACHE BOOL "Build SDL as a static library" FORCE)
set(SDL_TEST OFF CACHE BOOL "Do not build SDL test programs" FORCE)
set(SDL_TESTS OFF CACHE BOOL "Do not build SDL tests" FORCE)
set(SDL_INSTALL_TESTS OFF CACHE BOOL "Do not install SDL tests" FORCE)
FetchContent_Declare(
    SDL2
    GIT_REPOSITORY https://github.com/libsdl-org/SDL.git
    GIT_TAG release-2.32.10
    GIT_SHALLOW TRUE
)
FetchContent_MakeAvailable(SDL2)

if(TARGET SDL2::SDL2-static)
    set(FNV_SDL_TARGET SDL2::SDL2-static)
elseif(TARGET SDL2-static)
    set(FNV_SDL_TARGET SDL2-static)
else()
    message(FATAL_ERROR "SDL2 2.32.10 did not define its static library target.")
endif()

# Compile the actual FNV Windows-API/runtime and D3D9 software-renderer sources
# as arm64 iOS objects. The generated gen/ tree is deliberately absent: it is
# created locally from the owner's own FalloutNV.exe and is never uploaded to CI.
file(GLOB FNV_RUNTIME_SOURCES CONFIGURE_DEPENDS "${FNV_ROOT}/rt/*.c")
list(REMOVE_ITEM FNV_RUNTIME_SOURCES "${FNV_ROOT}/rt/platform_null.c")
add_library(fnv_runtime_ios OBJECT ${FNV_RUNTIME_SOURCES})
target_include_directories(fnv_runtime_ios PRIVATE
    "${FNV_ROOT}/rt"
    "${FFMPEG_INCLUDE_DIR}"
)
target_compile_definitions(fnv_runtime_ios PRIVATE
    FNV_IOS=1
    SDL_MAIN_HANDLED=1
    _DARWIN_C_SOURCE=1
)
target_compile_options(fnv_runtime_ios PRIVATE
    -fno-strict-aliasing
    -Wno-deprecated-declarations
    -Wno-unused-parameter
)
target_link_libraries(fnv_runtime_ios PRIVATE
    ${FNV_SDL_TARGET}
    ${FFMPEG_AVCODEC_LIBRARY}
    ${FFMPEG_AVUTIL_LIBRARY}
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
set_target_properties(FNVRecompSmoke PROPERTIES
    OUTPUT_NAME "FNVRecompSmoke"
    MACOSX_BUNDLE_INFO_PLIST "${CMAKE_CURRENT_LIST_DIR}/SmokeApp/Info.plist.in"
    XCODE_ATTRIBUTE_CODE_SIGNING_ALLOWED "NO"
    XCODE_ATTRIBUTE_CODE_SIGNING_REQUIRED "NO"
    XCODE_ATTRIBUTE_IPHONEOS_DEPLOYMENT_TARGET "16.0"
)
target_link_libraries(FNVRecompSmoke PRIVATE
    fnv_memory_smoke
    "-framework UIKit"
    "-framework Foundation"
)
