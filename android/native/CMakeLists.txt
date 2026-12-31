# Builds libgodot_cardboard.so (GDExtension + Cardboard SDK).
# With -DGCB_HOST_TEST=ON it builds a desktop library for tests/host instead,
# with stand-ins for the Android-only parts of the SDK.
cmake_minimum_required(VERSION 3.22)
project(godot_cardboard LANGUAGES CXX)

option(GCB_HOST_TEST "Desktop rendering test build" OFF)
set(GODOT_CPP_DIR "" CACHE PATH "godot-cpp checkout")
if(NOT GODOT_CPP_DIR)
  message(FATAL_ERROR "Pass -DGODOT_CPP_DIR=<godot-cpp checkout>")
endif()
add_subdirectory(${GODOT_CPP_DIR} godot-cpp EXCLUDE_FROM_ALL)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(ROOT ${CMAKE_CURRENT_SOURCE_DIR}/../..)
set(SDK ${CMAKE_CURRENT_SOURCE_DIR}/third_party/cardboard/sdk)

set(PLUGIN_SRCS
  ${ROOT}/src/register_types.cpp
  ${ROOT}/src/cardboard_xr_interface.cpp
  ${ROOT}/src/gl_pipeline.cpp)

if(GCB_HOST_TEST)
  set(SDK_SRCS
    ${SDK}/lens_distortion.cc
    ${SDK}/distortion_mesh.cc
    ${SDK}/polynomial_radial_distortion.cc
    ${SDK}/rendering/opengl_es3_distortion_renderer.cc
    ${SDK}/util/matrix_4x4.cc
    ${SDK}/util/is_initialized.cc)
  add_library(godot_cardboard SHARED ${PLUGIN_SRCS} ${SDK_SRCS}
    ${ROOT}/tests/host/cardboard_backend_host.cpp)
  target_include_directories(godot_cardboard PRIVATE ${ROOT}/tests/host/shim ${SDK} ${ROOT}/src)
  target_compile_definitions(godot_cardboard PRIVATE CARDBOARD_USE_CUSTOM_GL_BINDINGS)
  target_link_libraries(godot_cardboard PRIVATE godot::cpp GLESv2)
else()
  file(GLOB SDK_SRCS
    ${SDK}/*.cc
    ${SDK}/sensors/*.cc
    ${SDK}/sensors/android/*.cc
    ${SDK}/util/*.cc
    ${SDK}/jni_utils/android/*.cc
    ${SDK}/qrcode/android/*.cc
    ${SDK}/qrcode/cardboard_v1/*.cc
    ${SDK}/screen_params/android/*.cc
    ${SDK}/device_params/android/*.cc)
  add_library(godot_cardboard SHARED ${PLUGIN_SRCS} ${SDK_SRCS}
    ${SDK}/rendering/opengl_es3_distortion_renderer.cc
    ${ROOT}/src/cardboard_backend_android.cpp
    ${ROOT}/src/android_bridge.cpp)
  target_include_directories(godot_cardboard PRIVATE ${SDK} ${ROOT}/src)
  target_link_libraries(godot_cardboard PRIVATE godot::cpp android log GLESv2 GLESv3)
  # 16 KB pages (required by recent Android versions).
  target_link_options(godot_cardboard PRIVATE "-Wl,-z,max-page-size=16384")
endif()
set_target_properties(godot_cardboard PROPERTIES PREFIX "lib")
