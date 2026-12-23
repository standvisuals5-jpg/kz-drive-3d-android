#include "kz/sergek_system.hpp"
#include "kz/vehicle_physics.hpp"
#include "kz/economy_mission.hpp"
#include "kz/arena_engine.hpp"
#include "kz/city_world.hpp"

#include <cstdint>

extern "C" {

// Clean C ABI exported inside libkzcore.so for Android NDK / Godot GDExtension / FFI.
struct KzEngineHandle {
    kz::CityWorld world;
    kz::SergekSystem sergek;
    kz::VehiclePhysics physics;
    kz::VehicleState car;
    kz::TuningSpec tuning;
    kz::EconomyMissionSystem economy;
    kz::ArenaEngine arena;
    float sim_time = 0.0f;

    KzEngineHandle() : sergek(3932) {
        for (const auto& cam : world.default_cameras()) {
            sergek.add_camera(cam);
        }
    }
};

KzEngineHandle* kz_engine_create() {
    return new KzEngineHandle();
}

void kz_engine_destroy(KzEngineHandle* h) {
    delete h;
}

void kz_engine_step(KzEngineHandle* h, float dt, float throttle, float brake, float steer, int handbrake, int nitro) {
    if (!h) return;
    h->sim_time += dt;
    kz::VehicleInput in{throttle, brake, steer, handbrake != 0, nitro != 0};
    h->physics.step(h->car, in, h->tuning, dt);

    kz::FineRecord fine;
    h->sergek.update(dt, h->car.position, h->car.speed_kmh, h->tuning.has_radar_detector, fine);

    int32_t arena_bonus = 0;
    h->arena.step(dt, h->sim_time, h->car, arena_bonus);
    if (arena_bonus > 0) {
        h->economy.add_money(arena_bonus);
    }
}

float kz_engine_car_speed_kmh(const KzEngineHandle* h) {
    return h ? h->car.speed_kmh : 0.0f;
}

int32_t kz_engine_total_fines(const KzEngineHandle* h) {
    return h ? h->sergek.total_unpaid_kzt() : 0;
}

int64_t kz_engine_money_kzt(const KzEngineHandle* h) {
    return h ? h->economy.money_kzt() : 0;
}

int32_t kz_engine_pay_fines_discounted(KzEngineHandle* h) {
    if (!h) return 0;
    int64_t money = h->economy.money_kzt();
    int32_t paid = 0;
    if (h->sergek.pay_all_discounted(money, paid)) {
        h->economy.spend_money(paid);
        return paid;
    }
    return 0;
}

} // extern "C"
