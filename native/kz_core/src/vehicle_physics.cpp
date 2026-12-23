#include "kz/vehicle_physics.hpp"
#include <algorithm>
#include <cmath>

namespace kz {

float VehiclePhysics::max_speed_ms(const TuningSpec& tuning, bool nitro_active) const {
    float base = 32.0f + static_cast<float>(tuning.engine_level - 1) * 7.5f
                 + static_cast<float>(tuning.turbo_level - 1) * 4.5f;
    if (nitro_active) {
        base += 14.0f;
    }
    return base;
}

float VehiclePhysics::engine_accel_ms2(const TuningSpec& tuning) const {
    return 24.0f + static_cast<float>(tuning.engine_level - 1) * 5.0f
           + static_cast<float>(tuning.turbo_level - 1) * 3.5f;
}

void VehiclePhysics::update_gear_and_rpm(VehicleState& state, const TuningSpec& tuning) {
    const float max_kmh = (32.0f + static_cast<float>(tuning.engine_level - 1) * 7.5f) * 3.6f;
    const float ratio = std::clamp(state.speed_kmh / std::max(max_kmh, 80.0f), 0.0f, 1.0f);
    if (state.speed_kmh < 2.0f) {
        state.gear = 1;
        state.rpm = 900.0f;
        return;
    }
    state.gear = std::clamp(static_cast<int>(ratio * 5.5f) + 1, 1, 6);
    const float gear_span = 1.0f / 6.0f;
    const float local = std::fmod(ratio, gear_span) / gear_span;
    state.rpm = 2200.0f + local * 4800.0f;
}

void VehiclePhysics::step(VehicleState& state, const VehicleInput& input, const TuningSpec& tuning, float dt) const {
    const float fx = std::sin(state.yaw);
    const float fz = std::cos(state.yaw);
    const float rx = std::cos(state.yaw);
    const float rz = -std::sin(state.yaw);

    const float accel = engine_accel_ms2(tuning);
    if (input.throttle > 0.0f) {
        state.vx += fx * accel * input.throttle * dt;
        state.vz += fz * accel * input.throttle * dt;
    }
    if (input.brake > 0.0f) {
        state.vx -= fx * accel * 0.85f * input.brake * dt;
        state.vz -= fz * accel * 0.85f * input.brake * dt;
    }

    const bool nitro_active = input.nitro && state.nitro > 0.5f && (input.throttle > 0.05f || state.speed_ms > 4.0f);
    if (nitro_active) {
        state.vx += fx * 28.0f * dt;
        state.vz += fz * 28.0f * dt;
        state.nitro = std::max(0.0f, state.nitro - 26.0f * dt);
    } else {
        state.nitro = std::min(100.0f, state.nitro + 10.0f * dt);
    }

    float fwd = state.vx * fx + state.vz * fz;
    float lat = state.vx * rx + state.vz * rz;

    const float speed_factor = std::min(std::abs(fwd) / 8.0f, 1.0f);
    const float dir_sign = (fwd >= -0.5f) ? 1.0f : -1.0f;
    const float turn_rate = input.handbrake ? 3.25f : 2.35f;
    state.yaw += input.steer * turn_rate * speed_factor * dir_sign * dt;
    state.steer_angle += (input.steer * 0.52f - state.steer_angle) * std::min(1.0f, 10.0f * dt);

    const float tire_bonus = 1.0f + static_cast<float>(tuning.tire_level - 1) * 0.18f;
    const float lateral_grip = input.handbrake ? 1.9f : (7.8f * tire_bonus);
    lat *= std::max(0.0f, 1.0f - lateral_grip * dt);

    const float drag = (input.throttle > 0.05f || input.brake > 0.05f) ? 0.5f : 1.9f;
    fwd *= std::max(0.0f, 1.0f - drag * dt);

    const float cap = max_speed_ms(tuning, nitro_active);
    fwd = std::clamp(fwd, -16.0f, cap);

    const float nfx = std::sin(state.yaw);
    const float nfz = std::cos(state.yaw);
    const float nrx = std::cos(state.yaw);
    const float nrz = -std::sin(state.yaw);

    state.vx = nfx * fwd + nrx * lat;
    state.vz = nfz * fwd + nrz * lat;
    state.speed_ms = std::sqrt(state.vx * state.vx + state.vz * state.vz);
    state.speed_kmh = state.speed_ms * 3.6f;
    state.drifting = input.handbrake && std::abs(lat) > 3.2f && state.speed_ms > 9.0f;

    // Suspension visual roll & pitch
    const float target_roll = std::clamp(-lat * 0.015f - input.steer * speed_factor * 0.045f, -0.11f, 0.11f);
    const float target_pitch = std::clamp((input.brake - input.throttle) * 0.055f, -0.07f, 0.07f);
    state.body_roll += (target_roll - state.body_roll) * std::min(1.0f, 8.0f * dt);
    state.body_pitch += (target_pitch - state.body_pitch) * std::min(1.0f, 8.0f * dt);

    state.position.x = std::clamp(state.position.x + state.vx * dt, -kWorldBound, kWorldBound);
    state.position.z = std::clamp(state.position.z + state.vz * dt, -kWorldBound, kWorldBound);

    update_gear_and_rpm(state, tuning);
}

void VehiclePhysics::resolve_aabb_collision(VehicleState& state, float bx, float bz, float hx, float hz, float car_radius) {
    const float dx = state.position.x - bx;
    const float dz = state.position.z - bz;
    const float ox = (hx + car_radius) - std::abs(dx);
    const float oz = (hz + car_radius) - std::abs(dz);
    if (ox > 0.0f && oz > 0.0f) {
        if (ox < oz) {
            state.position.x += (dx > 0.0f) ? ox : -ox;
            state.vx *= -0.35f;
        } else {
            state.position.z += (dz > 0.0f) ? oz : -oz;
            state.vz *= -0.35f;
        }
    }
}

} // namespace kz
