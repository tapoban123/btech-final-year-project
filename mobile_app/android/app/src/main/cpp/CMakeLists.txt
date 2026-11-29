cmake_minimum_required(VERSION 3.18.1)

project("whisper_plugin" C CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)

add_library(whisper_plugin SHARED
    whisper_plugin.cpp
    whisper.cpp
    ggml.c
    ggml-alloc.c
    ggml-backend.c
    ggml-quants.c
)

target_include_directories(whisper_plugin PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}
)

find_library(log-lib log)

target_link_libraries(whisper_plugin
    ${log-lib}
    m
)
