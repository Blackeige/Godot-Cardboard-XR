// OpenGL ES 3 work: copy Godot's two-layer eye texture, then let the SDK
// distort it into an output texture. Render-thread only.
#pragma once
#include <cstdint>
#include <string>

namespace gcb {

class GlPipeline {
public:
    // Returns false and fills `error` when the frame could not be produced.
    bool render(uint32_t godot_array_texture, int eye_width, int eye_height, int out_width,
            int out_height, bool distortion, bool meshes_dirty, std::string &error);
    void destroy();

    uint32_t output_texture() const { return out_tex_; }
    int output_width() const { return out_w_; }
    int output_height() const { return out_h_; }
    // Incremented every time the output texture is recreated (GL may reuse names).
    int generation() const { return generation_; }

private:
    bool ensure(int eye_width, int eye_height, int out_width, int out_height, std::string &error);

    uint32_t eye_tex_[2] = {0, 0};
    uint32_t eye_fbo_[2] = {0, 0};
    uint32_t out_tex_ = 0, out_fbo_ = 0, read_fbo_ = 0;
    int eye_w_ = 0, eye_h_ = 0, out_w_ = 0, out_h_ = 0;
    int generation_ = 0;
    bool multiview_checked_ = false;
    bool multiview_ = false;
};

}  // namespace gcb
