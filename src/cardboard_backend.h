// Thin layer over the Cardboard SDK so that the rendering code can also be
// exercised on a desktop (tests/host). Only cardboard_backend_android.cpp ships.
#pragma once
#include <cstdint>
#include <string>
#include <vector>

namespace gcb::backend {

// True once the Java side has handed the Activity to the SDK.
bool is_ready();

// Device parameters (serialized protobuf).
std::vector<uint8_t> saved_profile();  // empty when nothing was saved
std::vector<uint8_t> v1_profile();
void scan_qr_code();
void save_profile_uri(const std::string &uri);
int profile_changed_count();

// Lens (eye: 0 = left, 1 = right). Matrices are column-major 4x4.
bool create_lens(const std::vector<uint8_t> &profile, int width, int height);
void destroy_lens();
bool has_lens();
void projection(int eye, float z_near, float z_far, float *out16);
void eye_from_head(int eye, float *out16);
void field_of_view(int eye, float *out4);  // radians: left, right, bottom, top

// Distortion renderer. Render-thread only.
bool create_renderer();
void destroy_renderer();
bool has_renderer();
void upload_meshes();
void render(uint32_t target_fbo, int width, int height, uint32_t left_texture,
        uint32_t right_texture, float top_v, float bottom_v);

// Head tracker.
bool create_tracker();
void destroy_tracker();
void pause_tracker();
void resume_tracker();
void reset_tracker();
void set_low_pass_filter(int cutoff_hz);
void get_pose(int64_t prediction_ns, bool landscape_left, float *position3, float *orientation4);

}  // namespace gcb::backend
