// Desktop stand-in for cardboard_backend_android.cpp. Never part of the APK.
// Lens maths and distortion renderer are the real SDK code; the viewer profile
// is Cardboard V1, the screen is assumed 395 ppi and the head does not move.
#include "cardboard_backend.h"

#include <memory>

#include "distortion_renderer.h"
#include "include/cardboard.h"
#include "lens_distortion.h"
#include "screen_params.h"
#include "util/is_initialized.h"

namespace cardboard::screen_params {
void getScreenSizeInMeters(int w, int h, float *ow, float *oh) {
    *ow = w / 395.0f * 0.0254f;
    *oh = h / 395.0f * 0.0254f;
}
}  // namespace cardboard::screen_params

namespace gcb::backend {
namespace {
std::unique_ptr<cardboard::LensDistortion> g_lens;
std::unique_ptr<cardboard::DistortionRenderer> g_renderer;
}

bool is_ready() {
    cardboard::util::SetIsInitialized();
    return true;
}
std::vector<uint8_t> saved_profile() { return {}; }
std::vector<uint8_t> v1_profile() { return {1}; }
void scan_qr_code() {}
void save_profile_uri(const std::string &) {}
int profile_changed_count() { return 0; }
bool create_lens(const std::vector<uint8_t> &p, int w, int h) {
    g_lens = std::make_unique<cardboard::LensDistortion>(p.data(), static_cast<int>(p.size()), w, h);
    return true;
}
void destroy_lens() { g_lens.reset(); }
bool has_lens() { return g_lens != nullptr; }
void projection(int e, float n, float f, float *out) {
    if (g_lens) g_lens->GetEyeProjectionMatrix(static_cast<CardboardEye>(e), n, f, out);
}
void eye_from_head(int e, float *out) {
    if (g_lens) g_lens->GetEyeFromHeadMatrix(static_cast<CardboardEye>(e), out);
}
void field_of_view(int e, float *out) {
    if (g_lens) g_lens->GetEyeFieldOfView(static_cast<CardboardEye>(e), out);
}
bool create_renderer() {
    const CardboardOpenGlEsDistortionRendererConfig config{kGlTexture2D};
    g_renderer.reset(reinterpret_cast<cardboard::DistortionRenderer *>(CardboardOpenGlEs3DistortionRenderer_create(&config)));
    return g_renderer != nullptr;
}
void destroy_renderer() { g_renderer.reset(); }
bool has_renderer() { return g_renderer != nullptr; }
void upload_meshes() {
    for (int e = 0; e < 2; ++e) {
        CardboardMesh m = g_lens->GetDistortionMesh(static_cast<CardboardEye>(e));
        g_renderer->SetMesh(&m, static_cast<CardboardEye>(e));
    }
}
void render(uint32_t fbo, int w, int h, uint32_t lt, uint32_t rt, float top_v, float bottom_v) {
    CardboardEyeTextureDescription l{lt, 0.0f, 1.0f, top_v, bottom_v};
    CardboardEyeTextureDescription r{rt, 0.0f, 1.0f, top_v, bottom_v};
    g_renderer->RenderEyeToDisplay(fbo, 0, 0, w, h, &l, &r);
}
bool create_tracker() { return true; }
void destroy_tracker() {}
void pause_tracker() {}
void resume_tracker() {}
void reset_tracker() {}
void set_low_pass_filter(int) {}
void get_pose(int64_t, bool, float *p, float *q) {
    p[0] = p[1] = p[2] = 0;
    q[0] = q[1] = q[2] = 0;
    q[3] = 1;
}
}  // namespace gcb::backend
