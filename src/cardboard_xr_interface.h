#pragma once
#include <godot_cpp/classes/xr_interface_extension.hpp>
#include <godot_cpp/variant/dictionary.hpp>

#include <string>
#include <vector>

#include "gl_pipeline.h"

namespace godot {

class CardboardXRInterface : public XRInterfaceExtension {
    GDCLASS(CardboardXRInterface, XRInterfaceExtension)

public:
    // XRInterface virtuals.
    StringName _get_name() const override;
    uint32_t _get_capabilities() const override;
    bool _is_initialized() const override;
    bool _initialize() override;
    void _uninitialize() override;
    XRInterface::TrackingStatus _get_tracking_status() const override;
    Vector2 _get_render_target_size() override;
    uint32_t _get_view_count() override;
    Transform3D _get_camera_transform() override;
    Transform3D _get_transform_for_view(uint32_t p_view, const Transform3D &p_cam_transform) override;
    PackedFloat64Array _get_projection_for_view(uint32_t p_view, double p_aspect, double p_z_near, double p_z_far) override;
    void _process() override;
    bool _pre_draw_viewport(const RID &p_render_target) override;
    void _post_draw_viewport(const RID &p_render_target, const Rect2 &p_screen_rect) override;

    // Script API (used by addons/cardboard/cardboard.gd).
    bool is_sdk_ready() const;
    void set_display(const Vector2i &p_size, bool p_landscape_left);
    void set_render_scale(float p_scale);
    void set_viewport_rid(const RID &p_viewport);
    void set_distortion_enabled(bool p_enabled);
    void set_low_pass_filter(int p_cutoff_hz);
    int64_t get_output_handle() const;
    Vector2i get_output_size() const;
    int get_output_generation() const;
    Transform3D get_head_transform() const;
    Quaternion get_head_orientation() const;
    void recenter(bool p_full_reset);
    void pause_tracking();
    void resume_tracking();
    bool reload_viewer_profile();
    void scan_viewer_qr();
    void save_viewer_url(const String &p_url);
    Dictionary get_viewer_info() const;
    Dictionary get_stats() const;
    String get_last_error() const;

protected:
    static void _bind_methods();

private:
    bool initialized_ = false;
    bool tracking_paused_ = false;
    bool landscape_left_ = true;
    bool distortion_ = true;
    bool meshes_dirty_ = true;
    Vector2i display_;
    float render_scale_ = 0.8f;
    double yaw_offset_ = 0.0;
    bool recenter_pending_ = false;
    Transform3D head_;
    RID viewport_;
    std::vector<uint8_t> profile_;
    bool profile_is_saved_ = false;
    gcb::GlPipeline pipeline_;
    std::string error_;
    int64_t frames_ = 0;
    int64_t failed_frames_ = 0;
    double copy_usec_ = 0.0;

    void load_profile(bool p_force);
    Vector2i eye_size() const;
    void set_error(const std::string &p_error);
};

}  // namespace godot
