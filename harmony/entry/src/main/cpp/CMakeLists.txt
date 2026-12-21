# Minimum CMake version required by the HarmonyOS native toolchain.
cmake_minimum_required(VERSION 3.5.0)
project(pexiov_entry)

set(NATIVERENDER_ROOT_PATH ${CMAKE_CURRENT_SOURCE_DIR})

if(DEFINED PACKAGE_FIND_FILE)
    include(${PACKAGE_FIND_FILE})
endif()

if(DEFINED KN_LIB_NAME)
    add_definitions(-DKN_LIB_NAME="${KN_LIB_NAME}")
endif()

include_directories(${NATIVERENDER_ROOT_PATH}
                    ${NATIVERENDER_ROOT_PATH}/include)

add_library(entry SHARED napi_init.cpp)
target_link_libraries(entry PUBLIC libace_napi.z.so)
