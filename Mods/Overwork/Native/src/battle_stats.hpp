#pragma once
#include <algorithm>
#include <iterator>

namespace utpr {
inline constexpr int thresholds[]={10,30,70,120,200,300,500,800,1200,1700,2500,3500,5000,7000,
                                    10000,15000,25000,50000,99999};
inline int levelFromExperience(int exp) {
    return 1+static_cast<int>(std::upper_bound(std::begin(thresholds),std::end(thresholds),exp)-std::begin(thresholds));
}
inline int baseHealth(int level) { return 16+4*level+(level>=20?3:0); }
inline int baseAttack(int level) { return 8+2*level; }
inline int baseDefense(int level) { return 10+(level-1)/4; }
}
