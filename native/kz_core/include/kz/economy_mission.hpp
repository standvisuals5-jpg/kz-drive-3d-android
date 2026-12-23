#pragma once

#include "kz/types.hpp"
#include <string>
#include <vector>

namespace kz {

struct MissionStep {
    int index = 0;
    std::string title;
    std::string objective;
    DistrictId target_district = DistrictId::Baiterek;
    int32_t reward_kzt = 0;
    bool completed = false;
};

class EconomyMissionSystem {
public:
    EconomyMissionSystem();

    int64_t money_kzt() const { return money_kzt_; }
    void add_money(int64_t amount);
    bool spend_money(int64_t amount);

    int current_mission_index() const { return current_idx_; }
    const MissionStep& current_mission() const;
    bool complete_current_mission(int32_t& out_reward);
    bool notify_district_visit(DistrictId district, int32_t& out_reward);
    bool all_completed() const;

    int32_t engine_upgrade_cost(int current_level) const;
    int32_t neon_paint_cost() const { return 8000; }
    int32_t radar_detector_cost() const { return 30000; }
    int32_t vip_fine_reduction_cost() const { return 10000; }

private:
    int64_t money_kzt_ = 25000;
    int current_idx_ = 0;
    std::vector<MissionStep> steps_;
};

} // namespace kz
