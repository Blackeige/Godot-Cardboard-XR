// TEST STAND-IN (desktop only): replaces the protobuf class. Values = Cardboard V1 from cardboard_v1.h
#pragma once
#include <cstdint>
namespace cardboard {
class DeviceParams {
 public:
  enum VerticalAlignmentType { BOTTOM = 0, CENTER = 1, TOP = 2 };
  void ParseFromArray(const uint8_t*, int) {}
  float inter_lens_distance() const { return 0.06f; }
  float tray_to_lens_distance() const { return 0.035f; }
  float screen_to_lens_distance() const { return 0.042f; }
  float left_eye_field_of_view_angles(int) const { return 40.0f; }
  int distortion_coefficients_size() const { return 2; }
  float distortion_coefficients(int i) const { return i == 0 ? 0.441f : 0.156f; }
  VerticalAlignmentType vertical_alignment() const { return BOTTOM; }
};
}
