#include "kz/sergek_system.hpp"
#include <algorithm>
#include <cmath>

namespace kz {

float Vec3::length_xz() const {
    return std::sqrt(x * x + z * z);
}

float Vec3::distance_xz(const Vec3& other) const {
    const float dx = x - other.x;
    const float dz = z - other.z;
    return std::sqrt(dx * dx + dz * dz);
}

SergekSystem::SergekSystem(int32_t mrp_kzt) : mrp_kzt_(mrp_kzt) {}

void SergekSystem::add_camera(const SergekCamera& camera) {
    cameras_.push_back(camera);
}

void SergekSystem::set_mrp(int32_t mrp_kzt) {
    if (mrp_kzt > 0) {
        mrp_kzt_ = mrp_kzt;
    }
}

int32_t SergekSystem::calculate_speed_fine(float recorded_kmh, float limit_kmh, FineType& out_type, bool has_radar) const {
    const float excess = recorded_kmh - limit_kmh;
    int32_t mrp_multiplier = 5;
    if (excess >= 40.0f) {
        out_type = FineType::SpeedingTier3;
        mrp_multiplier = 20;
    } else if (excess >= 20.0f) {
        out_type = FineType::SpeedingTier2;
        mrp_multiplier = 10;
    } else {
        out_type = FineType::SpeedingTier1;
        mrp_multiplier = 5;
    }
    int32_t fine = mrp_kzt_ * mrp_multiplier;
    if (has_radar) {
        fine = fine / 2;
    }
    return fine;
}

bool SergekSystem::update(float dt, const Vec3& car_pos, float car_kmh, bool has_radar, FineRecord& out_fine) {
    bool triggered = false;
    for (auto& cam : cameras_) {
        if (cam.cooldown_sec > 0.0f) {
            cam.cooldown_sec = std::max(0.0f, cam.cooldown_sec - dt);
        }
        const float dist = car_pos.distance_xz(cam.position);
        const float grace_kmh = 10.0f; // Standard KZ camera tolerance
        if (!triggered && dist <= cam.trigger_radius && cam.cooldown_sec <= 0.0f && car_kmh > (cam.limit_kmh + grace_kmh)) {
            cam.cooldown_sec = 4.0f;
            FineRecord rec;
            rec.id = next_fine_id_++;
            rec.camera_id = cam.id;
            rec.recorded_kmh = car_kmh;
            rec.limit_kmh = cam.limit_kmh;
            rec.amount_kzt = calculate_speed_fine(car_kmh, cam.limit_kmh, rec.type, has_radar);
            rec.discounted_eligible = true;
            rec.paid = false;
            records_.push_back(rec);
            out_fine = rec;
            triggered = true;
        }
    }
    return triggered;
}

int32_t SergekSystem::total_unpaid_kzt() const {
    int32_t total = 0;
    for (const auto& rec : records_) {
        if (!rec.paid) {
            total += rec.amount_kzt;
        }
    }
    return total;
}

int32_t SergekSystem::discounted_payoff_kzt() const {
    return total_unpaid_kzt() / 2;
}

bool SergekSystem::pay_all_discounted(int64_t& player_money_kzt, int32_t& out_paid_amount) {
    const int32_t unpaid = total_unpaid_kzt();
    if (unpaid <= 0) {
        out_paid_amount = 0;
        return false;
    }
    const int32_t cost = unpaid / 2;
    if (player_money_kzt < cost) {
        return false;
    }
    player_money_kzt -= cost;
    for (auto& rec : records_) {
        rec.paid = true;
    }
    out_paid_amount = cost;
    return true;
}

int32_t SergekSystem::reduce_fines_by(int32_t amount_kzt) {
    int32_t remaining = std::max(0, amount_kzt);
    int32_t reduced = 0;
    for (auto& rec : records_) {
        if (rec.paid || remaining <= 0) continue;
        if (rec.amount_kzt <= remaining) {
            remaining -= rec.amount_kzt;
            reduced += rec.amount_kzt;
            rec.amount_kzt = 0;
            rec.paid = true;
        } else {
            rec.amount_kzt -= remaining;
            reduced += remaining;
            remaining = 0;
        }
    }
    return reduced;
}

bool SergekSystem::should_trigger_police(int32_t threshold_kzt) const {
    return total_unpaid_kzt() >= threshold_kzt;
}

} // namespace kz
