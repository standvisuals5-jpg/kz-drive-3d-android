#pragma once

#include "kz/types.hpp"
#include <vector>

namespace kz {

// Kazakhstan Monthly Calculation Index (MRP / МРП) based Sergek fine system.
class SergekSystem {
public:
    explicit SergekSystem(int32_t mrp_kzt = 3932);

    void add_camera(const SergekCamera& camera);
    void set_mrp(int32_t mrp_kzt);
    int32_t mrp() const { return mrp_kzt_; }

    // Steps cooldowns and checks if vehicle violated speed limit at any camera.
    // Returns true if a new fine was issued (written to out_fine).
    bool update(float dt, const Vec3& car_pos, float car_kmh, bool has_radar, FineRecord& out_fine);

    // Calculates fine amount in KZT based on excess speed using KZ administrative code tiers.
    int32_t calculate_speed_fine(float recorded_kmh, float limit_kmh, FineType& out_type, bool has_radar) const;

    int32_t total_unpaid_kzt() const;
    int32_t discounted_payoff_kzt() const; // 50% early-payment discount (CSON)
    bool pay_all_discounted(int64_t& player_money_kzt, int32_t& out_paid_amount);
    int32_t reduce_fines_by(int32_t amount_kzt);
    bool should_trigger_police(int32_t threshold_kzt = 40000) const;

    const std::vector<SergekCamera>& cameras() const { return cameras_; }
    const std::vector<FineRecord>& records() const { return records_; }

private:
    int32_t mrp_kzt_;
    uint32_t next_fine_id_ = 1;
    std::vector<SergekCamera> cameras_;
    std::vector<FineRecord> records_;
};

} // namespace kz
