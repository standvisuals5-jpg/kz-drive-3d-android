#include "kz_bridge_node.hpp"
#include <godot_cpp/core/class_db.hpp>

using namespace godot;

void KzBridgeNode::_bind_methods() {
    ClassDB::bind_method(D_METHOD("calculate_fine_kzt", "recorded_kmh", "limit_kmh", "has_radar"), &KzBridgeNode::calculate_fine_kzt);
    ClassDB::bind_method(D_METHOD("set_mrp_kzt", "mrp"), &KzBridgeNode::set_mrp_kzt);
    ClassDB::bind_method(D_METHOD("get_mrp_kzt"), &KzBridgeNode::get_mrp_kzt);
}

KzBridgeNode::KzBridgeNode() : sergek_(3932) {
    for (const auto& cam : world_.default_cameras()) {
        sergek_.add_camera(cam);
    }
}

int32_t KzBridgeNode::calculate_fine_kzt(float recorded_kmh, float limit_kmh, bool has_radar) const {
    kz::FineType ft;
    return sergek_.calculate_speed_fine(recorded_kmh, limit_kmh, ft, has_radar);
}

void KzBridgeNode::set_mrp_kzt(int32_t mrp) {
    sergek_.set_mrp(mrp);
}

int32_t KzBridgeNode::get_mrp_kzt() const {
    return sergek_.mrp();
}
