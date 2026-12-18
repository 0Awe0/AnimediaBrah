# flutter_inappwebview_windows 0.7.0-beta.3 uses a page-scoped DevTools
# script, which misses out-of-process video frames. Use WebView2's document
# API for our one lifetime-of-the-view script. Never edit the Pub cache.
function(enable_video_surface)
  set(plugin flutter_inappwebview_windows_plugin)
  get_target_property(root ${plugin} SOURCE_DIR)
  get_target_property(sources ${plugin} SOURCES)
  set(unit "in_app_webview/user_content_controller.cpp")
  file(READ "${root}/${unit}" code)
  set(anchor "source = UserContentController::wrapSourceCodeAddChecks(source, userScript);")
  string(FIND "${code}" "${anchor}" location)
  if(location EQUAL -1 OR NOT unit IN_LIST sources)
    message(FATAL_ERROR "Check the WebView2 video surface integration against this plugin version")
  endif()
  set(extension [=[
    if (userScript->groupName == "episode-video-surface") {
      failedLog(webView_->webView->AddScriptToExecuteOnDocumentCreated(
        utf8_to_wide(source).c_str(), nullptr));
      return;
    }
  ]=])
  string(REPLACE "${anchor}" "${anchor}\n${extension}" code "${code}")
  set(output "${CMAKE_CURRENT_BINARY_DIR}/episode_user_content_controller.cpp")
  file(CONFIGURE OUTPUT "${output}" CONTENT "${code}" @ONLY)
  list(REMOVE_ITEM sources "${unit}")
  set_property(TARGET ${plugin} PROPERTY SOURCES "${sources};${output}")
  target_include_directories(${plugin} PRIVATE "${root}/in_app_webview")
endfunction()
enable_video_surface()
