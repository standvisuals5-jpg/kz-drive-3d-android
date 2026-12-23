#include "kz/economy_mission.hpp"

namespace kz {

EconomyMissionSystem::EconomyMissionSystem() {
    steps_ = {
        {0, "МИССИЯ 1/5", "Доберись до Байтерека в центре столицы", DistrictId::Baiterek, 10000, false},
        {1, "МИССИЯ 2/5", "Заедь в ПК-клуб CYBER KZ и забери заказ Армана", DistrictId::PcClubCyberKz, 25000, false},
        {2, "МИССИЯ 3/5", "Пройди камеры Сергек и сделай тюнинг в ТРЦ MEGA", DistrictId::TrcMegaPark, 15000, false},
        {3, "МИССИЯ 4/5", "Посети VIP-клуб ALMATY NIGHT и возьми контракт", DistrictId::VipClubAlmatyNight, 20000, false},
        {4, "МИССИЯ 5/5", "Победи на Опасной Арене ДАЛА (8 точек за 60с)", DistrictId::DangerousArenaDala, 150000, false}
    };
}

void EconomyMissionSystem::add_money(int64_t amount) {
    if (amount > 0) {
        money_kzt_ += amount;
    }
}

bool EconomyMissionSystem::spend_money(int64_t amount) {
    if (amount < 0 || money_kzt_ < amount) {
        return false;
    }
    money_kzt_ -= amount;
    return true;
}

const MissionStep& EconomyMissionSystem::current_mission() const {
    if (current_idx_ >= static_cast<int>(steps_.size())) {
        return steps_.back();
    }
    return steps_[static_cast<size_t>(current_idx_)];
}

bool EconomyMissionSystem::all_completed() const {
    return current_idx_ >= static_cast<int>(steps_.size());
}

bool EconomyMissionSystem::complete_current_mission(int32_t& out_reward) {
    out_reward = 0;
    if (all_completed()) return false;
    auto& step = steps_[static_cast<size_t>(current_idx_)];
    step.completed = true;
    out_reward = step.reward_kzt;
    add_money(out_reward);
    current_idx_++;
    return true;
}

bool EconomyMissionSystem::notify_district_visit(DistrictId district, int32_t& out_reward) {
    out_reward = 0;
    if (all_completed()) return false;
    if (steps_[static_cast<size_t>(current_idx_)].target_district == district) {
        return complete_current_mission(out_reward);
    }
    return false;
}

int32_t EconomyMissionSystem::engine_upgrade_cost(int current_level) const {
    return 20000 + current_level * 12000;
}

} // namespace kz
