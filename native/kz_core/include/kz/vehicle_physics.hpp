#pragma once

#include "kz/types.hpp"

namespace kz {

// Deterministic arcade-sim vehicle physics model tuned for mobile touch control
// and responsive drifting on asphalt and arena surfaces.
class VehiclePhysics {
public:
    static constexpr float kWorldBound = 240.0f;

    void step(VehicleState& state, const VehicleInput& input, const TuningSpec& tuning, float dt) const;

    float max_speed_ms(const TuningSpec& tuning, bool nitro_active) const;
    float engine_accel_ms2(const TuningSpec& tuning) const;
    static void update_gear_and_rpm(VehicleState& state, const TuningSpec& tuning);
    static void resolve_aabb_collision(VehicleState& state, float bx, float bz, float hx, float hz, float car_radius = 2.0f);
};

} // namespace kz
