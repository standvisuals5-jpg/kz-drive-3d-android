#pragma once

#include "kz/types.hpp"
#include <vector>

namespace kz {

struct BuildingBox {
    float x = 0.0f;
    float z = 0.0f;
    float hx = 6.0f;
    float hz = 6.0f;
    float height = 18.0f;
};

class CityWorld {
public:
    CityWorld();

    const std::vector<PointOfInterest>& pois() const { return pois_; }
    const std::vector<SergekCamera>& default_cameras() const { return cameras_; }
    const std::vector<float>& road_coords() const { return road_coords_; }
    const PointOfInterest* find_poi_near(const Vec3& pos) const;

private:
    std::vector<float> road_coords_;
    std::vector<PointOfInterest> pois_;
    std::vector<SergekCamera> cameras_;
};

} // namespace kz
