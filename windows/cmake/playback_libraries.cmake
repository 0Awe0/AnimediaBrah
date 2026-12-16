# media_kit_video consumes libmpv and ANGLE from these build directories.
function(fetch_playback_archive url sha256 destination)
  get_filename_component(archive_name "${url}" NAME)
  set(archive "${CMAKE_BINARY_DIR}/${archive_name}")
  if(EXISTS "${archive}")
    file(SHA256 "${archive}" cached_sha256)
  endif()
  if(NOT "${cached_sha256}" STREQUAL "${sha256}")
    file(DOWNLOAD "${url}" "${archive}.part"
      EXPECTED_HASH "SHA256=${sha256}" TLS_VERIFY ON TIMEOUT 180)
    file(RENAME "${archive}.part" "${archive}")
  endif()
  file(MAKE_DIRECTORY "${destination}")
  execute_process(
    COMMAND "${CMAKE_COMMAND}" -E tar xf "${archive}"
    WORKING_DIRECTORY "${destination}"
    RESULT_VARIABLE extraction)
  if(NOT extraction EQUAL 0)
    message(FATAL_ERROR "Could not extract ${archive_name}")
  endif()
endfunction()

set(mpv_source "${CMAKE_BINARY_DIR}/libmpv-0.42.0-ffmpeg-9.1")
fetch_playback_archive(
  "https://github.com/labyrinth-apps/libmpv-builds/releases/download/windows-20261124-mpv0.42.0-ff9.1-g3fd3031/mpv-dev-x86_64-20261124-git-b0841e8c4d.7z"
  "a80be6d0bb2b5b6396eec5148ffaf46f4177e62b284302efe0215d306c91b9af"
  "${mpv_source}")
file(COPY "${mpv_source}/include/mpv/" DESTINATION "${CMAKE_BINARY_DIR}/libmpv/include")
file(COPY "${mpv_source}/libmpv.dll.a" DESTINATION "${CMAKE_BINARY_DIR}/libmpv")

set(angle_source "${CMAKE_BINARY_DIR}/ANGLE")
fetch_playback_archive(
  "https://github.com/alexmercerind/flutter-windows-ANGLE-OpenGL-ES/releases/download/v1.0.1/ANGLE.7z"
  "cc5911bb15d596fd5a2b362613ad35b7093b427117269a7359054a65746a5f9a"
  "${angle_source}")

set(MEDIA_KIT_LIBS_AVAILABLE ON)
set(ANIMEDIABRAH_PLAYBACK_LIBRARIES
  "${mpv_source}/libmpv-2.dll"
  "${angle_source}/d3dcompiler_47.dll"
  "${angle_source}/libEGL.dll"
  "${angle_source}/libGLESv2.dll"
  "${angle_source}/vk_swiftshader.dll"
  "${angle_source}/vulkan-1.dll"
  "${angle_source}/zlib.dll")
