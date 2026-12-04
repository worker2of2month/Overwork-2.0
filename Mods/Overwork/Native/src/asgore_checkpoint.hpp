#pragma once
#include "travel.hpp"
#include <optional>

struct AsgoreCheckpoint {
    Traveler player;
    int attack=0, attempt=0, burning=0, charge=0;
    bool hate=false, opening=false, counterTurn=false, phaseTwo=false;
    int armorPhases=0, healCooldown=0;
    bool counter=false, endure=false, tauntPending=false;
    double speed=120, burnElapsed=0;
};
std::optional<AsgoreCheckpoint> readAsgoreCheckpoint();
enum class AsgoreContinuation { none, battle, epilogue };
AsgoreContinuation asgoreContinuation(const std::optional<AsgoreCheckpoint>& checkpoint=readAsgoreCheckpoint());
void writeAsgoreCheckpoint(const AsgoreCheckpoint&);
