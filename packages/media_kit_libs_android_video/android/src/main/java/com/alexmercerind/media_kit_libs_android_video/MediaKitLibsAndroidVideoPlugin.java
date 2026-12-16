/*
 * Adapted from media_kit, copyright (c) 2021 and onwards Hitesh Kumar Saini.
 * Distributed under the MIT License in the package root.
 */
package com.alexmercerind.media_kit_libs_android_video;

import android.util.Log;
import androidx.annotation.NonNull;
import com.alexmercerind.mediakitandroidhelper.MediaKitAndroidHelper;
import io.flutter.embedding.engine.plugins.FlutterPlugin;

public final class MediaKitLibsAndroidVideoPlugin implements FlutterPlugin {
    @Override
    public void onAttachedToEngine(@NonNull FlutterPluginBinding binding) {
        try {
            System.loadLibrary("mpv");
            MediaKitAndroidHelper.setApplicationContextJava(binding.getApplicationContext());
        } catch (UnsatisfiedLinkError error) {
            Log.e("media_kit", "Could not load Android playback libraries.", error);
        }
    }

    @Override
    public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {}
}
