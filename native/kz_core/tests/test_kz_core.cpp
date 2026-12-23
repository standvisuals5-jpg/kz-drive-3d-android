#include "kz/arena_engine.hpp"
#include "kz/city_world.hpp"
#include "kz/economy_mission.hpp"
#include "kz/sergek_system.hpp"
#include "kz/vehicle_physics.hpp"

#include <cassert>
#include <cmath>
#include <iostream>

int main() {
    // 1. City world POIs & Sergek cameras
    kz::CityWorld world;
    assert(world.pois().size() >= 7);
    assert(world.default_cameras().size() == 10);
    auto* near_baiterek = world.find_poi_near({2.0f, 0.0f, 5.0f});
    assert(near_baiterek && near_baiterek->id == kz::DistrictId::Baiterek);

    // 2. Sergek MRP fine calculation + radar detector + 50% CSON discount
    kz::SergekSystem sergek(3932);
    for (const auto& cam : world.default_cameras()) {
        sergek.add_camera(cam);
    }
    kz::FineRecord rec;
    bool issued = sergek.update(0.016f, {0.0f, 0.0f, -36.0f}, 110.0f, false, rec);
    assert(issued);
    assert(rec.type == kz::FineType::SpeedingTier3); // 110 vs 60 = +50 km/h -> 20 MRP
    assert(rec.amount_kzt == 3932 * 20);
    assert(sergek.should_trigger_police(40000));

    int64_t wallet = 100000;
    int32_t paid = 0;
    assert(sergek.pay_all_discounted(wallet, paid));
    assert(paid == (3932 * 20) / 2);
    assert(sergek.total_unpaid_kzt() == 0);
    assert(!sergek.should_trigger_police(40000));

    // Radar detector halves fine
    kz::FineType ft;
    int32_t fine_no_radar = sergek.calculate_speed_fine(85.0f, 60.0f, ft, false);
    int32_t fine_with_radar = sergek.calculate_speed_fine(85.0f, 60.0f, ft, true);
    assert(fine_with_radar == fine_no_radar / 2);

    // 3. Vehicle physics acceleration, nitro, drifting & AABB collision
    kz::VehiclePhysics physics;
    kz::VehicleState car;
    kz::TuningSpec tuning;
    kz::VehicleInput gas{1.0f, 0.0f, 0.0f, false, true};
    for (int i = 0; i < 120; ++i) {
        physics.step(car, gas, tuning, 1.0f / 60.0f);
    }
    assert(car.speed_kmh > 80.0f);
    assert(car.gear >= 2);
    assert(car.nitro < 100.0f);

    // 4. Economy & mission state machine
    kz::EconomyMissionSystem eco;
    int32_t reward = 0;
    assert(eco.notify_district_visit(kz::DistrictId::Baiterek, reward));
    assert(reward == 10000);
    assert(eco.current_mission_index() == 1);

    // 5. Arena engine checkpoint collection & victory payout
    kz::ArenaEngine arena;
    arena.start_round();
    assert(arena.status() == kz::ArenaStatus::Running);
    assert(arena.checkpoints().size() == 8);
    int32_t total_bonus = 0;
    for (const auto& cp : arena.checkpoints()) {
        kz::VehicleState test_car;
        test_car.position = cp.position;
        int32_t bonus = 0;
        arena.step(0.016f, 0.0f, test_car, bonus);
        total_bonus += bonus;
    }
    assert(arena.status() == kz::ArenaStatus::Victory);
    assert(total_bonus > 150000);

    std::cout << "ALL KZ_CORE C++17 TESTS PASSED! Total arena payout: " << total_bonus << " KZT\n";
    return 0;
}
