#include "gl_pipeline.h"

#include <GLES3/gl3.h>
#include <cstring>

#include "cardboard_backend.h"

namespace gcb {
namespace {

// Everything this file and the SDK distortion renderer may change.
struct GlState {
    GLint draw_fbo, read_fbo, program, vao, array_buffer, active_texture, texture0, sampler0;
    GLint viewport[4], scissor_box[4];
    GLfloat clear_color[4];
    GLboolean color_mask[4];
    GLboolean scissor, cull, depth, blend, stencil;

    GlState() {
        glGetIntegerv(GL_DRAW_FRAMEBUFFER_BINDING, &draw_fbo);
        glGetIntegerv(GL_READ_FRAMEBUFFER_BINDING, &read_fbo);
        glGetIntegerv(GL_CURRENT_PROGRAM, &program);
        glGetIntegerv(GL_VERTEX_ARRAY_BINDING, &vao);
        glGetIntegerv(GL_ARRAY_BUFFER_BINDING, &array_buffer);
        glGetIntegerv(GL_ACTIVE_TEXTURE, &active_texture);
        glActiveTexture(GL_TEXTURE0);
        glGetIntegerv(GL_TEXTURE_BINDING_2D, &texture0);
        glGetIntegerv(GL_SAMPLER_BINDING, &sampler0);
        glGetIntegerv(GL_VIEWPORT, viewport);
        glGetIntegerv(GL_SCISSOR_BOX, scissor_box);
        glGetFloatv(GL_COLOR_CLEAR_VALUE, clear_color);
        glGetBooleanv(GL_COLOR_WRITEMASK, color_mask);
        scissor = glIsEnabled(GL_SCISSOR_TEST);
        cull = glIsEnabled(GL_CULL_FACE);
        depth = glIsEnabled(GL_DEPTH_TEST);
        blend = glIsEnabled(GL_BLEND);
        stencil = glIsEnabled(GL_STENCIL_TEST);
    }

    static void set(GLenum cap, GLboolean on) { on ? glEnable(cap) : glDisable(cap); }

    ~GlState() {
        glBindFramebuffer(GL_DRAW_FRAMEBUFFER, draw_fbo);
        glBindFramebuffer(GL_READ_FRAMEBUFFER, read_fbo);
        glUseProgram(program);
        glBindVertexArray(vao);
        glBindBuffer(GL_ARRAY_BUFFER, array_buffer);
        glBindTexture(GL_TEXTURE_2D, texture0);
        glBindSampler(0, sampler0);
        glActiveTexture(active_texture);
        glViewport(viewport[0], viewport[1], viewport[2], viewport[3]);
        glScissor(scissor_box[0], scissor_box[1], scissor_box[2], scissor_box[3]);
        glClearColor(clear_color[0], clear_color[1], clear_color[2], clear_color[3]);
        glColorMask(color_mask[0], color_mask[1], color_mask[2], color_mask[3]);
        set(GL_SCISSOR_TEST, scissor);
        set(GL_CULL_FACE, cull);
        set(GL_DEPTH_TEST, depth);
        set(GL_BLEND, blend);
        set(GL_STENCIL_TEST, stencil);
    }
};

bool has_extension(const char *name) {
    GLint count = 0;
    glGetIntegerv(GL_NUM_EXTENSIONS, &count);
    for (GLint i = 0; i < count; ++i) {
        const char *ext = reinterpret_cast<const char *>(glGetStringi(GL_EXTENSIONS, i));
        if (ext && std::strcmp(ext, name) == 0) return true;
    }
    return false;
}

void make_target(uint32_t &tex, uint32_t &fbo, int width, int height) {
    glGenTextures(1, &tex);
    glBindTexture(GL_TEXTURE_2D, tex);
    glTexStorage2D(GL_TEXTURE_2D, 1, GL_RGBA8, width, height);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
    glGenFramebuffers(1, &fbo);
    glBindFramebuffer(GL_FRAMEBUFFER, fbo);
    glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, tex, 0);
}

}  // namespace

bool GlPipeline::ensure(int ew, int eh, int ow, int oh, std::string &error) {
    if (out_tex_ && ew == eye_w_ && eh == eye_h_ && ow == out_w_ && oh == out_h_) return true;
    destroy();
    for (int e = 0; e < 2; ++e) {
        make_target(eye_tex_[e], eye_fbo_[e], ew, eh);
        if (glCheckFramebufferStatus(GL_FRAMEBUFFER) != GL_FRAMEBUFFER_COMPLETE) error = "eye framebuffer incomplete";
    }
    make_target(out_tex_, out_fbo_, ow, oh);
    if (glCheckFramebufferStatus(GL_FRAMEBUFFER) != GL_FRAMEBUFFER_COMPLETE) error = "output framebuffer incomplete";
    glGenFramebuffers(1, &read_fbo_);
    eye_w_ = ew;
    eye_h_ = eh;
    out_w_ = ow;
    out_h_ = oh;
    ++generation_;
    if (!error.empty()) {
        destroy();
        return false;
    }
    return true;
}

bool GlPipeline::render(uint32_t array_texture, int ew, int eh, int ow, int oh, bool distortion,
        bool meshes_dirty, std::string &error) {
    if (array_texture == 0 || ew <= 0 || eh <= 0 || ow <= 0 || oh <= 0) {
        error = "no eye texture";
        return false;
    }
    GlState state;  // restores Godot's state on return
    while (glGetError() != GL_NO_ERROR) {
    }
    if (!multiview_checked_) {
        multiview_checked_ = true;
        multiview_ = has_extension("GL_OVR_multiview2") || has_extension("GL_OVR_multiview") ||
                has_extension("GL_OCULUS_multiview");
    }
    if (!multiview_) {
        error = "this GPU driver has no OVR multiview: not supported by this version";
        return false;
    }

    glBindVertexArray(0);
    glBindSampler(0, 0);
    glDisable(GL_SCISSOR_TEST);
    glDisable(GL_CULL_FACE);
    glDisable(GL_DEPTH_TEST);
    glDisable(GL_STENCIL_TEST);
    glDisable(GL_BLEND);
    glColorMask(GL_TRUE, GL_TRUE, GL_TRUE, GL_TRUE);

    const bool recreated = out_tex_ == 0 || ew != eye_w_ || eh != eye_h_ || ow != out_w_ || oh != out_h_;
    if (!ensure(ew, eh, ow, oh, error)) return false;
    if (!backend::has_renderer()) {
        if (!backend::create_renderer()) {
            error = "could not create the SDK distortion renderer";
            return false;
        }
        meshes_dirty = true;
    }
    if (meshes_dirty || recreated) backend::upload_meshes();

    // Layer -> 2D copy. A blit (not glCopyTexSubImage2D) because Godot's opaque
    // render target is RGB10_A2 and GLES 3.0 forbids that copy into RGBA8.
    for (int e = 0; e < 2; ++e) {
        glBindFramebuffer(GL_READ_FRAMEBUFFER, read_fbo_);
        glFramebufferTextureLayer(GL_READ_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, array_texture, 0, e);
        if (glCheckFramebufferStatus(GL_READ_FRAMEBUFFER) != GL_FRAMEBUFFER_COMPLETE) {
            error = "Godot eye texture is not a two-layer array (are XR shaders enabled?)";
            return false;
        }
        glBindFramebuffer(GL_DRAW_FRAMEBUFFER, eye_fbo_[e]);
        glBlitFramebuffer(0, 0, ew, eh, 0, 0, ew, eh, GL_COLOR_BUFFER_BIT, GL_NEAREST);
    }

    if (distortion) {
        // Godot's GLES3 targets hold the top row first, hence top_v = 0.
        backend::render(out_fbo_, ow, oh, eye_tex_[0], eye_tex_[1], 0.0f, 1.0f);
    } else {
        // Diagnostic path: both eyes side by side, no lens correction.
        glBindFramebuffer(GL_DRAW_FRAMEBUFFER, out_fbo_);
        for (int e = 0; e < 2; ++e) {
            glBindFramebuffer(GL_READ_FRAMEBUFFER, eye_fbo_[e]);
            glBlitFramebuffer(0, 0, ew, eh, e * ow / 2, oh, (e + 1) * ow / 2, 0, GL_COLOR_BUFFER_BIT, GL_LINEAR);
        }
    }

    const GLenum gl_error = glGetError();
    if (gl_error != GL_NO_ERROR) {
        error = "OpenGL error " + std::to_string(gl_error);
        return false;
    }
    return true;
}

void GlPipeline::destroy() {
    if (out_fbo_) glDeleteFramebuffers(1, &out_fbo_);
    if (read_fbo_) glDeleteFramebuffers(1, &read_fbo_);
    for (int e = 0; e < 2; ++e) {
        if (eye_fbo_[e]) glDeleteFramebuffers(1, &eye_fbo_[e]);
        if (eye_tex_[e]) glDeleteTextures(1, &eye_tex_[e]);
        eye_fbo_[e] = eye_tex_[e] = 0;
    }
    if (out_tex_) glDeleteTextures(1, &out_tex_);
    out_tex_ = out_fbo_ = read_fbo_ = 0;
    eye_w_ = eye_h_ = out_w_ = out_h_ = 0;
}

}  // namespace gcb
