package org.godotcardboard;

import android.content.Context;
import android.hardware.Sensor;
import android.hardware.SensorEvent;
import android.hardware.SensorEventListener;
import android.hardware.SensorManager;
import android.os.SystemClock;

/**
 * The SDK head tracker does not report sensor loss, so this listens to the
 * gyroscope separately and measures sample age, rate and gaps.
 */
final class TrackingMonitor implements SensorEventListener {
    private static final long GAP_NS = 40_000_000L;

    private final SensorManager manager;
    private final Sensor gyroscope;
    private boolean running;
    private volatile long lastArrivalMs;
    private volatile float rateHz;
    private volatile int gaps;
    private long lastSampleNs;

    TrackingMonitor(Context context) {
        manager = (SensorManager) context.getSystemService(Context.SENSOR_SERVICE);
        gyroscope = manager == null ? null : manager.getDefaultSensor(Sensor.TYPE_GYROSCOPE);
    }

    synchronized void start() {
        if (running || gyroscope == null) {
            return;
        }
        lastArrivalMs = SystemClock.elapsedRealtime(); // grace period before "lost"
        lastSampleNs = 0;
        running = manager.registerListener(this, gyroscope, SensorManager.SENSOR_DELAY_GAME);
    }

    synchronized void stop() {
        if (running) {
            manager.unregisterListener(this);
            running = false;
        }
    }

    int ageMs() {
        return gyroscope == null ? -1 : (int) (SystemClock.elapsedRealtime() - lastArrivalMs);
    }

    float rateHz() {
        return rateHz;
    }

    int gapCount() {
        return gaps;
    }

    @Override
    public void onSensorChanged(SensorEvent event) {
        lastArrivalMs = SystemClock.elapsedRealtime();
        if (lastSampleNs > 0) {
            long step = event.timestamp - lastSampleNs;
            if (step > GAP_NS) {
                gaps++;
            }
            if (step > 0) {
                float now = 1e9f / step;
                rateHz = rateHz == 0f ? now : rateHz * 0.98f + now * 0.02f;
            }
        }
        lastSampleNs = event.timestamp;
    }

    @Override
    public void onAccuracyChanged(Sensor sensor, int accuracy) {
    }
}
