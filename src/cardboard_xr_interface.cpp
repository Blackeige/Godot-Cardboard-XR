#include "cardboard_xr_interface.h"

#include <godot_cpp/classes/rendering_server.hpp>
#include <godot_cpp/classes/time.hpp>
#include <godot_cpp/classes/xr_server.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <cmath>

#include "cardboard_backend.h"

namespace godot {
namespace backend = gcb::backend;

// Same prediction horizon as the SDK's sample and Unity plugin.
static constexpr int64_t PREDICTION_NS = 50000000;

StringName CardboardXRInterface::_get_name() const { return "Cardboard"; }
uint32_t CardboardXRInterface::_get_capabilities() const { return XRInterface::XR_STEREO; }
bool CardboardXRInterface::_is_initialized() const { return initialized_; }
XRInterface::TrackingStatus CardboardXRInterface::_get_tracking_status() const {
    return initialized_ && !tracking_paused_ ? XRInterface::XR_NORMAL_TRACKING : XRInterface::XR_NOT_TRACKING;
}

void CardboardXRInterface::set_error(const std::string &p_error) {
    if (p_error == error_) return;  // report each problem once, not every frame
    error_ = p_error;
    if (!p_error.empty()) UtilityFunctions::push_error(String("Cardboard: ") + p_error.c_str());
}

bool CardboardXRInterface::_initialize() {
    if (initialized_) return true;
    if (!backend::is_ready()) {
        set_error("SDK not initialized (the Android plugin did not call nativeInit)");
        return false;
    }
    if (display_.x <= 0 || display_.y <= 0) {
        set_error("set_display() must be called before initialize()");
        return false;
    }
    load_profile(true);
    if (!backend::has_lens()) {
        set_error("could not load a viewer profile");
        return false;
    }
    if (!backend::create_tracker()) {
        set_error("could not create the head tracker");
        return false;
    }
    backend::resume_tracker();
    tracking_paused_ = false;
    initialized_ = true;
    return true;
}

void CardboardXRInterface::_uninitialize() {
    if (!initialized_) return;
    initialized_ = false;
    backend::pause_tracker();
    backend::destroy_tracker();
    // Single-threaded rendering: this is the thread that owns the GL context.
    pipeline_.destroy();
    backend::destroy_renderer();
    backend::destroy_lens();
    meshes_dirty_ = true;
}

void CardboardXRInterface::load_profile(bool p_force) {
    std::vector<uint8_t> params = backend::saved_profile();
    const bool saved = !params.empty();
    if (!saved) params = backend::v1_profile();
    if (!p_force && params == profile_) return;
    if (backend::create_lens(params, display_.x, display_.y)) {
        profile_ = params;
        profile_is_saved_ = saved;
        meshes_dirty_ = true;
    }
}

bool CardboardXRInterface::reload_viewer_profile() {
    if (!initialized_) return false;
    const std::vector<uint8_t> before = profile_;
    load_profile(false);
    return before != profile_;
}

Vector2i CardboardXRInterface::eye_size() const {
    // Even sizes: some tilers dislike odd render targets.
    const int w = static_cast<int>(std::lround(display_.x * 0.5f * render_scale_)) & ~1;
    const int h = static_cast<int>(std::lround(display_.y * render_scale_)) & ~1;
    return Vector2i(w, h);
}

Vector2 CardboardXRInterface::_get_render_target_size() { return Vector2(eye_size()); }
uint32_t CardboardXRInterface::_get_view_count() { return 2; }

void CardboardXRInterface::_process() {
    if (!initialized_ || tracking_paused_) return;
    float position[3] = {0, 0, 0};
    float q[4] = {0, 0, 0, 1};
    backend::get_pose(PREDICTION_NS, landscape_left_, position, q);
    // The SDK returns the view (world to head) transform; the camera needs its inverse.
    const Transform3D view(Basis(Quaternion(q[0], q[1], q[2], q[3]).normalized()),
            Vector3(position[0], position[1], position[2]));
    const Transform3D raw = view.affine_inverse();
    if (recenter_pending_) {
        const Vector3 forward = -raw.basis.get_column(2);
        yaw_offset_ = std::atan2(-forward.x, -forward.z);
        recenter_pending_ = false;
    }
    head_ = Transform3D(Basis(Vector3(0, 1, 0), -yaw_offset_), Vector3()) * raw;
}

Transform3D CardboardXRInterface::_get_camera_transform() { return head_; }

Transform3D CardboardXRInterface::_get_transform_for_view(uint32_t p_view, const Transform3D &p_cam_transform) {
    float m[16] = {1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1};
    backend::eye_from_head(static_cast<int>(p_view), m);
    const double scale = XRServer::get_singleton()->get_world_scale();
    Transform3D head = head_;
    head.origin *= scale;
    return p_cam_transform * head * Transform3D(Basis(), Vector3(-m[12], -m[13], -m[14]) * scale);
}

PackedFloat64Array CardboardXRInterface::_get_projection_for_view(uint32_t p_view, double, double p_z_near, double p_z_far) {
    float m[16] = {1, 0, 0, 0, 0, 1, 0, 0, 0, 0, -1, -1, 0, 0, -0.1f, 0};
    backend::projection(static_cast<int>(p_view), static_cast<float>(p_z_near), static_cast<float>(p_z_far), m);
    PackedFloat64Array out;
    out.resize(16);
    for (int i = 0; i < 16; ++i) out[i] = m[i];
    return out;
}

bool CardboardXRInterface::_pre_draw_viewport(const RID &) { return initialized_; }

void CardboardXRInterface::_post_draw_viewport(const RID &, const Rect2 &) {
    if (!initialized_ || !viewport_.is_valid()) return;
    RenderingServer *rs = RenderingServer::get_singleton();
    // get_render_target_texture() only works with the Vulkan renderers, so ask
    // the RenderingServer for the viewport texture instead.
    const uint64_t handle = rs->texture_get_native_handle(rs->viewport_get_texture(viewport_));
    const Vector2i eye = eye_size();
    const uint64_t start = Time::get_singleton()->get_ticks_usec();
    std::string error;
    const bool ok = pipeline_.render(static_cast<uint32_t>(handle), eye.x, eye.y, display_.x, display_.y,
            distortion_, meshes_dirty_, error);
    ++frames_;
    if (ok) {
        meshes_dirty_ = false;
        const double usec = static_cast<double>(Time::get_singleton()->get_ticks_usec() - start);
        copy_usec_ = copy_usec_ == 0.0 ? usec : copy_usec_ * 0.95 + usec * 0.05;
    } else {
        ++failed_frames_;
    }
    set_error(error);
}

bool CardboardXRInterface::is_sdk_ready() const { return backend::is_ready(); }

void CardboardXRInterface::set_display(const Vector2i &p_size, bool p_landscape_left) {
    landscape_left_ = p_landscape_left;
    if (p_size == display_) return;
    display_ = p_size;
    if (initialized_) load_profile(true);
}

void CardboardXRInterface::set_render_scale(float p_scale) { render_scale_ = CLAMP(p_scale, 0.3f, 1.5f); }
void CardboardXRInterface::set_viewport_rid(const RID &p_viewport) { viewport_ = p_viewport; }
void CardboardXRInterface::set_distortion_enabled(bool p_enabled) { distortion_ = p_enabled; }
void CardboardXRInterface::set_low_pass_filter(int p_cutoff_hz) {
    if (p_cutoff_hz > 0) backend::set_low_pass_filter(p_cutoff_hz);
}
int64_t CardboardXRInterface::get_output_handle() const { return pipeline_.output_texture(); }
Vector2i CardboardXRInterface::get_output_size() const { return Vector2i(pipeline_.output_width(), pipeline_.output_height()); }
int CardboardXRInterface::get_output_generation() const { return pipeline_.generation(); }
Transform3D CardboardXRInterface::get_head_transform() const { return head_; }
Quaternion CardboardXRInterface::get_head_orientation() const { return head_.basis.get_rotation_quaternion(); }

void CardboardXRInterface::recenter(bool p_full_reset) {
    if (p_full_reset) {
        backend::reset_tracker();
        yaw_offset_ = 0.0;
    } else {
        recenter_pending_ = true;  // keeps pitch and roll tied to gravity
    }
}

void CardboardXRInterface::pause_tracking() {
    if (!initialized_ || tracking_paused_) return;
    backend::pause_tracker();
    tracking_paused_ = true;
}

void CardboardXRInterface::resume_tracking() {
    if (!initialized_ || !tracking_paused_) return;
    backend::resume_tracker();
    tracking_paused_ = false;
}

void CardboardXRInterface::scan_viewer_qr() { backend::scan_qr_code(); }
void CardboardXRInterface::save_viewer_url(const String &p_url) { backend::save_profile_uri(p_url.utf8().get_data()); }

Dictionary CardboardXRInterface::get_viewer_info() const {
    Dictionary d;
    d["saved_profile"] = profile_is_saved_;
    d["profile_bytes"] = static_cast<int64_t>(profile_.size());
    d["changed_count"] = backend::profile_changed_count();
    float fov[4] = {0, 0, 0, 0};
    backend::field_of_view(0, fov);
    d["left_eye_fov_degrees"] = Vector4(fov[0], fov[1], fov[2], fov[3]) * 57.2957795f;
    float m[16] = {1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1};
    backend::eye_from_head(0, m);
    d["inter_lens_distance"] = std::fabs(m[12]) * 2.0f;
    return d;
}

Dictionary CardboardXRInterface::get_stats() const {
    Dictionary d;
    d["frames"] = frames_;
    d["failed_frames"] = failed_frames_;
    d["post_process_cpu_usec"] = copy_usec_;
    d["eye_size"] = eye_size();
    d["output_size"] = get_output_size();
    d["distortion"] = distortion_;
    return d;
}

String CardboardXRInterface::get_last_error() const { return String(error_.c_str()); }

void CardboardXRInterface::_bind_methods() {
#define BIND(m_name, ...) ClassDB::bind_method(D_METHOD(#m_name, ##__VA_ARGS__), &CardboardXRInterface::m_name)
    BIND(is_sdk_ready);
    BIND(set_display, "size", "landscape_left");
    BIND(set_render_scale, "scale");
    BIND(set_viewport_rid, "viewport");
    BIND(set_distortion_enabled, "enabled");
    BIND(set_low_pass_filter, "cutoff_hz");
    BIND(get_output_handle);
    BIND(get_output_size);
    BIND(get_output_generation);
    BIND(get_head_transform);
    BIND(get_head_orientation);
    BIND(recenter, "full_reset");
    BIND(pause_tracking);
    BIND(resume_tracking);
    BIND(reload_viewer_profile);
    BIND(scan_viewer_qr);
    BIND(save_viewer_url, "url");
    BIND(get_viewer_info);
    BIND(get_stats);
    BIND(get_last_error);
#undef BIND
}

}  // namespace godot
