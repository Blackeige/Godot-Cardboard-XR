package org.godotcardboard;

import android.app.Activity;
import android.content.Context;
import android.os.Build;
import android.view.Surface;
import android.view.View;
import android.view.Window;
import android.view.WindowManager;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

/** Android side of the addon. Nothing here runs on the per-frame image path. */
public class GodotCardboardPlugin extends GodotPlugin {
    private TrackingMonitor monitor;
    private boolean initialized;
    private volatile boolean vrMode;

    public GodotCardboardPlugin(Godot godot) {
        super(godot);
    }

    @Override
    public String getPluginName() {
        return "GodotCardboard";
    }

    private static native void nativeInit(Activity activity);

    @UsedByGodot
    public void initializeSdk() {
        Activity activity = getActivity();
        if (initialized || activity == null) {
            return;
        }
        System.loadLibrary("godot_cardboard");
        nativeInit(activity);
        initialized = true;
    }

    /** Immersive full screen, drawing into the display cutout, screen kept on. */
    @UsedByGodot
    public void setVrMode(final boolean enabled) {
        vrMode = enabled;
        final Activity activity = getActivity();
        if (activity == null) {
            return;
        }
        activity.runOnUiThread(() -> applyWindowFlags(activity, enabled));
    }

    @SuppressWarnings("deprecation")
    private void applyWindowFlags(Activity activity, boolean enabled) {
        Window window = activity.getWindow();
        View decor = window.getDecorView();
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            WindowManager.LayoutParams params = window.getAttributes();
            params.layoutInDisplayCutoutMode = enabled
                    ? WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
                    : WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_DEFAULT;
            window.setAttributes(params);
        }
        if (enabled) {
            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
            decor.setSystemUiVisibility(View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
                    | View.SYSTEM_UI_FLAG_FULLSCREEN
                    | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                    | View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                    | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
                    | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        }
        // Leaving VR keeps the system bars as the Godot export preset set them.
    }

    @UsedByGodot
    @SuppressWarnings("deprecation")
    public int getDisplayRotation() {
        Activity activity = getActivity();
        return activity == null ? Surface.ROTATION_90
                : activity.getWindowManager().getDefaultDisplay().getRotation();
    }

    @UsedByGodot
    public void startTrackingMonitor() {
        Activity activity = getActivity();
        if (activity == null) {
            return;
        }
        if (monitor == null) {
            monitor = new TrackingMonitor((Context) activity);
        }
        monitor.start();
    }

    @UsedByGodot
    public void stopTrackingMonitor() {
        if (monitor != null) {
            monitor.stop();
        }
    }

    /** Milliseconds since the last gyroscope sample, -1 if there is no gyroscope. */
    @UsedByGodot
    public int getGyroAgeMs() {
        return monitor == null ? -1 : monitor.ageMs();
    }

    @UsedByGodot
    public float getGyroRateHz() {
        return monitor == null ? 0f : monitor.rateHz();
    }

    @UsedByGodot
    public int getGyroGapCount() {
        return monitor == null ? 0 : monitor.gapCount();
    }

    @Override
    public void onMainResume() {
        if (vrMode) {
            setVrMode(true);
        }
    }
}
