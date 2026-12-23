#include "kz/city_world.hpp"

namespace kz {

CityWorld::CityWorld() {
    road_coords_ = {-120.0f, -60.0f, 0.0f, 60.0f, 120.0f};

    pois_ = {
        {DistrictId::Baiterek, "baiterek", "Байтерек", {0,0,0}, {0,0,28}, 30.0f},
        {DistrictId::KhanShatyr, "khanshatyr", "Хан Шатыр", {0,0,-156}, {0,0,-120}, 32.0f},
        {DistrictId::PcClubCyberKz, "pcclub", "ПК-клуб CYBER KZ", {-90,0,-30}, {-60,0,-30}, 22.0f},
        {DistrictId::TrcMegaPark, "trc", "ТРЦ MEGA PARK", {90,0,-30}, {60,0,-30}, 25.0f},
        {DistrictId::VipClubAlmatyNight, "vipclub", "VIP-клуб ALMATY NIGHT", {-90,0,90}, {-60,0,90}, 24.0f},
        {DistrictId::CsonFineTerminal, "cson", "ЦОН (Оплата штрафов)", {30,0,30}, {22,0,12}, 18.0f},
        {DistrictId::DangerousArenaDala, "arena", "Опасная Арена ДАЛА", {165,0,145}, {125,0,120}, 44.0f}
    };

    cameras_ = {
        {1, {0,0,-36}, 60.0f, true, 11.0f, 0.0f},
        {2, {0,0,36}, 60.0f, true, 11.0f, 0.0f},
        {3, {0,0,-90}, 80.0f, true, 11.0f, 0.0f},
        {4, {-60,0,30}, 60.0f, true, 11.0f, 0.0f},
        {5, {60,0,30}, 60.0f, true, 11.0f, 0.0f},
        {6, {-30,0,0}, 60.0f, false, 11.0f, 0.0f},
        {7, {30,0,0}, 60.0f, false, 11.0f, 0.0f},
        {8, {-30,0,60}, 80.0f, false, 11.0f, 0.0f},
        {9, {90,0,60}, 80.0f, false, 11.0f, 0.0f},
        {10, {90,0,120}, 90.0f, false, 11.0f, 0.0f}
    };
}

const PointOfInterest* CityWorld::find_poi_near(const Vec3& pos) const {
    for (const auto& poi : pois_) {
        if (pos.distance_xz(poi.position) <= poi.interact_radius) {
            return &poi;
        }
    }
    return nullptr;
}

} // namespace kz
