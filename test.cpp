#include <algorithm>

double hpAfterBurnTick(double hp) {
    const double tick = 1;

    if (hp <= 1) {
        return hp;
    }
    return std::max(hp - tick, 1.0);
}