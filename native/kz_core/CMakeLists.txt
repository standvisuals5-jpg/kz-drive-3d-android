cmake_minimum_required(VERSION 3.16)
project(kz_core LANGUAGES CXX)

add_library(kz_core SHARED
    src/sergek_system.cpp
    src/vehicle_physics.cpp
    src/economy_mission.cpp
    src/arena_engine.cpp
    src/city_world.cpp
    src/c_api.cpp
)

target_include_directories(kz_core PUBLIC
    ${CMAKE_CURRENT_SOURCE_DIR}/include
)

if (MSVC)
    target_compile_options(kz_core PRIVATE /W4 /WX)
else()
    target_compile_options(kz_core PRIVATE -Wall -Wextra -Werror)
endif()

if (NOT ANDROID)
    add_executable(test_kz_core tests/test_kz_core.cpp)
    target_link_libraries(test_kz_core PRIVATE kz_core)
    add_test(NAME kz_core_unit_tests COMMAND test_kz_core)
endif()
