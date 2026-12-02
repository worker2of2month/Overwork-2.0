#pragma once
#include <algorithm>
#include <cmath>
#include <optional>

namespace utpr::ow {
struct Vector { double x=0, y=0; };
struct Box {
    Vector center, horizontal, vertical; // Half edges in world pixels. A segment has one zero edge.
};
inline double dot(Vector a, Vector b) { return a.x*b.x+a.y*b.y; }
inline double radius(const Box& b, Vector axis) {
    return std::abs(dot(b.horizontal,axis))+std::abs(dot(b.vertical,axis));
}

// Intersect the intervals of time during which the projections overlap on
// every separating axis. The result is a fraction of the proposed movement.
inline std::optional<double> cast(const Box& from, Vector delta, const Box& to, bool blocking=false) {
    double enter=0, exit=1;
    Vector offset{from.center.x-to.center.x,from.center.y-to.center.y};
    for(Vector edge:{from.horizontal,from.vertical,to.horizontal,to.vertical}) {
        double length=std::hypot(edge.x,edge.y);
        if(length<1e-8) continue;
        Vector axis{-edge.y/length,edge.x/length};
        double reach=radius(from,axis)+radius(to,axis), start=dot(offset,axis), speed=dot(delta,axis);
        if(std::abs(speed)<1e-8) {
            if(std::abs(start)>reach+1e-7 || (blocking && std::abs(start)>=reach-1e-7)) return {};
            continue;
        }
        double a=(-reach-start)/speed, b=(reach-start)/speed;
        enter=std::max(enter,std::min(a,b));
        exit=std::min(exit,std::max(a,b));
        if(enter>exit+1e-8) return {};
    }
    if(blocking && exit<=1e-8) return {};
    return enter;
}
}
