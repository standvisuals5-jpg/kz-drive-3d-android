#pragma once

#include "kz/types.hpp"
#include <vector>

namespace kz {

enum class ArenaStatus : uint8_t {
    Idle = 0,
    Running = 1,
    Victory = 2,
    TimeOut = 3
};

class ArenaEngine {
public:
    static constexpr float kArenaCenterX = 165.0f;
    static constexpr float kArenaCenterZ = 145.0f;
    static constexpr float kArenaRadius = 46.0f;
    static constexpr int kCheckpointCount = 8;
    static constexpr float kRoundDurationSec = 60.0f;

    void start_round();
    void abort_round();

    // Returns bitmask: bit0 = checkpoint collected, bit1 = hazard hit, bit2 = round finished
    uint32_t step(float dt, float total_time_sec, VehicleState& car, int32_t& out_bonus_kzt);

    ArenaStatus status() const { return status_; }
    int collected_count() const { return collected_; }
    float remaining_time() const { return time_left_; }
    int combo() const { return combo_; }
    const std::vector<ArenaCheckpoint>& checkpoints() const { return checkpoints_; }

private:
    ArenaStatus status_ = ArenaStatus::Idle;
    int collected_ = 0;
    float time_left_ = kRoundDurationSec;
    int combo_ = 0;
    float combo_timer_ = 0.0f;
    std::vector<ArenaCheckpoint> checkpoints_;
};

} // namespace kz
