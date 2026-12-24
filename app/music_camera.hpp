#pragma once

#include <algorithm>
#include <cmath>
#include <numbers>

namespace mkaplayer::ui {

// The eye orbits continuously. Changing tracks or disabling the camera
// changes the velocity without reversing the accumulated roll.
class MusicCamera {
    double pace_ = 1, spin_ = 0, rise_ = 0;
    double angle_ = 0, blend_ = 0;
    double rate_ = 1, height_ = 0, turn_ = 0;

public:
    double rate() const { return rate_; }
    float offset() const { return float(angle_); } // radians
    float height() const { return float(height_); }
    float turn() const { return float(turn_); }
    float lens() const { return float(1.-.085*std::log2(rate_)); }
    bool active() const { return blend_>0; }

    void advance(double& metres, double dt, double base, bool enabled,
                 double drive, double rotation, double lift)
    {
        if (dt<=0) return;
        if (!enabled && !active()) {
            metres+=base*dt;
            return;
        }
        const int steps=std::clamp(int(std::ceil(dt*60.)),1,120);
        const double step=dt/steps;
        const double speedSmoothing=1.-std::exp(-step/.95);
        const double steering=1.-std::exp(-step/1.25);
        for (int i=0; i<steps; ++i) {
            blend_=std::clamp(blend_+step*(enabled ? 1./3. : -1./6.),0.,1.);
            pace_+=(.75+3.25*drive-pace_)*speedSmoothing;
            spin_+=(.12*std::numbers::pi*rotation-spin_)*steering;
            rise_+=(135.*lift-rise_)*steering;
            const double mix=blend_*blend_*(3.-2.*blend_);
            const double next=1.+(pace_-1.)*mix;
            metres+=base*(rate_+next)*.5*step;
            rate_=next;
            turn_=spin_*mix;
            angle_+=step*turn_;
            height_=rise_*mix;
        }
        angle_=std::remainder(angle_,2.*std::numbers::pi);
    }
};
}
