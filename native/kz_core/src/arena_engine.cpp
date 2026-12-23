#include "kz/arena_engine.hpp"
#include <cmath>

namespace kz {

void ArenaEngine::start_round() {
    status_ = ArenaStatus::Running;
    collected_ = 0;
    time_left_ = kRoundDurationSec;
    combo_ = 0;
    combo_timer_ = 0.0f;
    checkpoints_.clear();
    checkpoints_.reserve(kCheckpointCount);

    for (int i = 0; i < kCheckpointCount; ++i) {
        const float angle = (static_cast<float>(i) / kCheckpointCount) * 6.2831853f + 0.3f;
        const float dist = (i % 2 == 0) ? 29.0f : 19.0f;
        ArenaCheckpoint cp;
        cp.position = {
            kArenaCenterX + std::cos(angle) * dist,
            0.0f,
            kArenaCenterZ + std::sin(angle) * dist
        };
        cp.collected = false;
        checkpoints_.push_back(cp);
    }
}

void ArenaEngine::abort_round() {
    status_ = ArenaStatus::Idle;
    combo_ = 0;
}

uint32_t ArenaEngine::step(float dt, float total_time_sec, VehicleState& car, int32_t& out_bonus_kzt) {
    out_bonus_kzt = 0;
    if (status_ != ArenaStatus::Running) {
        return 0;
    }
    uint32_t events = 0;

    if (combo_timer_ > 0.0f) {
        combo_timer_ -= dt;
        if (combo_timer_ <= 0.0f) combo_ = 0;
    }

    // Constrain vehicle inside circular arena ring
    const float dx = car.position.x - kArenaCenterX;
    const float dz = car.position.z - kArenaCenterZ;
    const float dist = std::sqrt(dx * dx + dz * dz);
    const float limit = kArenaRadius - 3.5f;
    if (dist > limit && dist > 0.001f) {
        const float nx = dx / dist;
        const float nz = dz / dist;
        car.position.x = kArenaCenterX + nx * limit;
        car.position.z = kArenaCenterZ + nz * limit;
        car.vx *= -0.5f;
        car.vz *= -0.5f;
    }

    // Rotating fiery hazard barriers
    for (int h = 0; h < 2; ++h) {
        const float ha = total_time_sec * 1.15f + static_cast<float>(h) * 3.14159265f;
        for (float r = 8.0f; r <= 26.0f; r += 9.0f) {
            const float hx = kArenaCenterX + std::cos(ha) * r;
            const float hz = kArenaCenterZ + std::sin(ha) * r;
            const float hdx = car.position.x - hx;
            const float hdz = car.position.z - hz;
            if (hdx * hdx + hdz * hdz < 3.6f * 3.6f) {
                car.vx = hdx * 6.0f;
                car.vz = hdz * 6.0f;
                combo_ = 0;
                events |= (1u << 1);
            }
        }
    }

    // Checkpoint collection
    for (auto& cp : checkpoints_) {
        if (cp.collected) continue;
        if (car.position.distance_xz(cp.position) < 5.5f) {
            cp.collected = true;
            collected_++;
            combo_++;
            combo_timer_ = 7.0f;
            out_bonus_kzt += 5000 + combo_ * 1500;
            events |= (1u << 0);
        }
    }

    if (collected_ >= kCheckpointCount) {
        status_ = ArenaStatus::Victory;
        out_bonus_kzt += 150000;
        events |= (1u << 2);
        return events;
    }

    time_left_ -= dt;
    if (time_left_ <= 0.0f) {
        time_left_ = 0.0f;
        status_ = ArenaStatus::TimeOut;
        events |= (1u << 2);
    }
    return events;
}

} // namespace kz
