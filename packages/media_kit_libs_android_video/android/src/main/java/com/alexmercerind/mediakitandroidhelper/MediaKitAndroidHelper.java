/*
 * Adapted from media_kit, copyright (c) 2021 and onwards Hitesh Kumar Saini.
 * Distributed under the MIT License in the package root.
 */
package com.alexmercerind.mediakitandroidhelper;

import android.content.Context;
import android.net.Uri;
import android.os.ParcelFileDescriptor;
import androidx.annotation.Keep;
import java.io.IOException;

@Keep
public final class MediaKitAndroidHelper {
    static {
        System.loadLibrary("mediakitandroidhelper");
    }

    private static Context applicationContext;

    public static native long newGlobalObjectRef(Object obj);
    public static native void deleteGlobalObjectRef(long ref);
    public static native String copyAssetToFilesDir(String assetName);
    private static native void setApplicationContextNative(Context context);
    public static native int openFileDescriptorNative(String uri);

    public static void setApplicationContextJava(Context context) {
        applicationContext = context;
        setApplicationContextNative(context);
    }

    public static int openFileDescriptorJava(String uri) {
        if (applicationContext == null) {
            return -1;
        }
        try (ParcelFileDescriptor file = applicationContext.getContentResolver()
                .openFileDescriptor(Uri.parse(uri), "r")) {
            return file == null ? -1 : file.detachFd();
        } catch (IOException | IllegalArgumentException | SecurityException error) {
            return -1;
        }
    }
}
