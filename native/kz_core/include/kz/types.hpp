#pragma once

#include <cstdint>
#include <string>
#include <vector>

namespace kz {

struct Vec3 {
    float x = 0.0f;
    float y = 0.0f;
    float z = 0.0f;

    float length_xz() const;
    float distance_xz(const Vec3& other) const;
};

enum class DistrictId : uint8_t {
    Baiterek = 0,
    KhanShatyr = 1,
    PcClubCyberKz = 2,
    TrcMegaPark = 3,
    VipClubAlmatyNight = 4,
    CsonFineTerminal = 5,
    DangerousArenaDala = 6,
    AlatauFoothills = 7
};

enum class TimeOfDay : uint8_t {
    Day = 0,
    Sunset = 1,
    Night = 2
};

enum class FineType : uint8_t {
    SpeedingTier1 = 0,   // +10..20 km/h over limit
    SpeedingTier2 = 1,   // +20..40 km/h over limit
    SpeedingTier3 = 2,   // +40+ km/h over limit
    RedLight = 3,
    BusLane = 4
};

struct FineRecord {
    uint32_t id = 0;
    uint32_t camera_id = 0;
    FineType type = FineType::SpeedingTier1;
    int32_t amount_kzt = 0;
    float recorded_kmh = 0.0f;
    float limit_kmh = 60.0f;
    bool discounted_eligible = true;
    bool paid = false;
};

struct VehicleInput {
    float throttle = 0.0f;   // 0..1
    float brake = 0.0f;      // 0..1
    float steer = 0.0f;      // -1 (right) .. +1 (left)
    bool handbrake = false;
    bool nitro = false;
};

struct VehicleState {
    Vec3 position{0.0f, 0.0f, 42.0f};
    float vx = 0.0f;
    float vz = 0.0f;
    float yaw = 3.14159265f; // radians, facing -Z toward Baiterek
    float speed_ms = 0.0f;
    float speed_kmh = 0.0f;
    float rpm = 900.0f;
    int gear = 1;
    float nitro = 100.0f;
    float body_roll = 0.0f;
    float body_pitch = 0.0f;
    float steer_angle = 0.0f;
    bool drifting = false;
};

struct TuningSpec {
    int engine_level = 1;    // 1..5
    int turbo_level = 1;     // 1..3
    int tire_level = 1;      // 1..3
    bool has_radar_detector = false;
    bool has_neon = false;
    uint32_t color_hex = 0xE63946;
};

struct SergekCamera {
    uint32_t id = 0;
    Vec3 position{};
    float limit_kmh = 60.0f;
    bool along_z = true;
    float trigger_radius = 11.0f;
    float cooldown_sec = 0.0f;
};

struct PointOfInterest {
    DistrictId id = DistrictId::Baiterek;
    std::string code;
    std::string name;
    Vec3 position{};
    Vec3 spawn_position{};
    float interact_radius = 24.0f;
};

struct ArenaCheckpoint {
    Vec3 position{};
    bool collected = false;
};

} // namespace kz
