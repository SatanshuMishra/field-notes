cmake_minimum_required(VERSION 3.14)
project(runner LANGUAGES CXX)

add_executable(${BINARY_NAME} WIN32
  "audio_pcm_reader.cpp"
  "audio_peaks_bridge.cpp"
  "file_drop_bridge.cpp"
  "flutter_window.cpp"
  "live_audio_bridge.cpp"
  "main.cpp"
  "pasteboard_bridge.cpp"
  "spell_check_bridge.cpp"
  "system_channels.cpp"
  "utils.cpp"
  "video_frames_bridge.cpp"
  "video_join_bridge.cpp"
  "win32_window.cpp"
  "window_channel.cpp"
  "${FLUTTER_MANAGED_DIR}/generated_plugin_registrant.cc"
  "Runner.rc"
  "runner.exe.manifest"
)

apply_standard_settings(${BINARY_NAME})

target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION=\"${FLUTTER_VERSION}\"")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_MAJOR=${FLUTTER_VERSION_MAJOR}")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_MINOR=${FLUTTER_VERSION_MINOR}")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_PATCH=${FLUTTER_VERSION_PATCH}")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_BUILD=${FLUTTER_VERSION_BUILD}")

target_compile_definitions(${BINARY_NAME} PRIVATE "NOMINMAX")

if("$ENV{FIELD_NOTES_BENCH}" STREQUAL "1")
  target_compile_definitions(${BINARY_NAME} PRIVATE "FIELD_NOTES_BENCH")
endif()

target_link_libraries(${BINARY_NAME} PRIVATE flutter flutter_wrapper_app)
target_link_libraries(${BINARY_NAME} PRIVATE "dwmapi.lib" "mfplat.lib" "mfreadwrite.lib" "mfuuid.lib" "ole32.lib" "runtimeobject.lib" "shell32.lib" "windowscodecs.lib")
target_include_directories(${BINARY_NAME} PRIVATE "${CMAKE_SOURCE_DIR}")

add_dependencies(${BINARY_NAME} flutter_assemble)
