#pragma once

#include <godot_cpp/classes/node.hpp>
#include "kz/sergek_system.hpp"
#include "kz/vehicle_physics.hpp"
#include "kz/city_world.hpp"

namespace godot {

class KzBridgeNode : public Node {
    GDCLASS(KzBridgeNode, Node)

protected:
    static void _bind_methods();

private:
    kz::CityWorld world_;
    kz::SergekSystem sergek_;

public:
    KzBridgeNode();
    ~KzBridgeNode() override = default;

    int32_t calculate_fine_kzt(float recorded_kmh, float limit_kmh, bool has_radar) const;
    void set_mrp_kzt(int32_t mrp);
    int32_t get_mrp_kzt() const;
};

} // namespace godot
