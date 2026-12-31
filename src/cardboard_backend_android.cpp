#include "cardboard_backend.h"

#include <jni.h>
#include <ctime>

#include "include/cardboard.h"

namespace gcb::backend {
namespace {
bool g_ready = false;
CardboardLensDistortion *g_lens = nullptr;
CardboardDistortionRenderer *g_renderer = nullptr;
CardboardHeadTracker *g_tracker = nullptr;

int64_t boot_time_ns() {
    timespec t{};
    clock_gettime(CLOCK_BOOTTIME, &t);
    return static_cast<int64_t>(t.tv_sec) * 1000000000 + t.tv_nsec;
}
}  // namespace

void initialize_android(JavaVM *vm, jobject activity) {
    if (!g_ready) {
        Cardboard_initializeAndroid(vm, activity);
        g_ready = true;
    }
}

bool is_ready() { return g_ready; }

std::vector<uint8_t> saved_profile() {
    std::vector<uint8_t> out;
    if (!g_ready) return out;
    uint8_t *data = nullptr;
    int size = 0;
    CardboardQrCode_getSavedDeviceParams(&data, &size);
    if (data != nullptr && size > 0) {
        out.assign(data, data + size);
        CardboardQrCode_destroy(data);
    }
    return out;
}

std::vector<uint8_t> v1_profile() {
    std::vector<uint8_t> out;
    if (!g_ready) return out;
    uint8_t *data = nullptr;  // points to a static buffer owned by the SDK
    int size = 0;
    CardboardQrCode_getCardboardV1DeviceParams(&data, &size);
    if (data != nullptr && size > 0) out.assign(data, data + size);
    return out;
}

void scan_qr_code() {
    if (g_ready) CardboardQrCode_scanQrCodeAndSaveDeviceParams();
}

void save_profile_uri(const std::string &uri) {
    if (g_ready && !uri.empty()) {
        CardboardQrCode_saveDeviceParams(reinterpret_cast<const uint8_t *>(uri.data()), static_cast<int>(uri.size()));
    }
}

int profile_changed_count() { return g_ready ? CardboardQrCode_getDeviceParamsChangedCount() : 0; }

bool create_lens(const std::vector<uint8_t> &profile, int width, int height) {
    destroy_lens();
    if (!g_ready || profile.empty() || width <= 0 || height <= 0) return false;
    g_lens = CardboardLensDistortion_create(profile.data(), static_cast<int>(profile.size()), width, height);
    return g_lens != nullptr;
}
void destroy_lens() {
    if (g_lens) CardboardLensDistortion_destroy(g_lens);
    g_lens = nullptr;
}
bool has_lens() { return g_lens != nullptr; }

void projection(int eye, float z_near, float z_far, float *out16) {
    if (g_lens) CardboardLensDistortion_getProjectionMatrix(g_lens, static_cast<CardboardEye>(eye), z_near, z_far, out16);
}
void eye_from_head(int eye, float *out16) {
    if (g_lens) CardboardLensDistortion_getEyeFromHeadMatrix(g_lens, static_cast<CardboardEye>(eye), out16);
}
void field_of_view(int eye, float *out4) {
    if (g_lens) CardboardLensDistortion_getFieldOfView(g_lens, static_cast<CardboardEye>(eye), out4);
}

bool create_renderer() {
    destroy_renderer();
    if (!g_ready) return false;
    const CardboardOpenGlEsDistortionRendererConfig config{kGlTexture2D};
    g_renderer = CardboardOpenGlEs3DistortionRenderer_create(&config);
    return g_renderer != nullptr;
}
void destroy_renderer() {
    if (g_renderer) CardboardDistortionRenderer_destroy(g_renderer);
    g_renderer = nullptr;
}
bool has_renderer() { return g_renderer != nullptr; }

void upload_meshes() {
    if (!g_renderer || !g_lens) return;
    for (int e = 0; e < 2; ++e) {
        CardboardMesh mesh;
        CardboardLensDistortion_getDistortionMesh(g_lens, static_cast<CardboardEye>(e), &mesh);
        CardboardDistortionRenderer_setMesh(g_renderer, &mesh, static_cast<CardboardEye>(e));
    }
}

void render(uint32_t target_fbo, int width, int height, uint32_t left_texture,
        uint32_t right_texture, float top_v, float bottom_v) {
    if (!g_renderer) return;
    CardboardEyeTextureDescription left{left_texture, 0.0f, 1.0f, top_v, bottom_v};
    CardboardEyeTextureDescription right{right_texture, 0.0f, 1.0f, top_v, bottom_v};
    CardboardDistortionRenderer_renderEyeToDisplay(g_renderer, target_fbo, 0, 0, width, height, &left, &right);
}

bool create_tracker() {
    if (!g_ready) return false;
    if (!g_tracker) g_tracker = CardboardHeadTracker_create();
    return g_tracker != nullptr;
}
void destroy_tracker() {
    if (g_tracker) CardboardHeadTracker_destroy(g_tracker);
    g_tracker = nullptr;
}
void pause_tracker() {
    if (g_tracker) CardboardHeadTracker_pause(g_tracker);
}
void resume_tracker() {
    if (g_tracker) CardboardHeadTracker_resume(g_tracker);
}
void reset_tracker() {
    if (g_tracker) CardboardHeadTracker_recenter(g_tracker);
}
void set_low_pass_filter(int cutoff_hz) {
    if (g_tracker) CardboardHeadTracker_setLowPassFilter(g_tracker, cutoff_hz);
}
void get_pose(int64_t prediction_ns, bool landscape_left, float *position3, float *orientation4) {
    if (!g_tracker) return;
    CardboardHeadTracker_getPose(g_tracker, boot_time_ns() + prediction_ns,
            landscape_left ? kLandscapeLeft : kLandscapeRight, position3, orientation4);
}

}  // namespace gcb::backend
