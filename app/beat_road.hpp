#pragma once
#include <algorithm>
#include <array>
#include <cmath>

namespace mkaplayer::ui {

// One traveling light front per musical accent. The shader uses elapsed
// time to place the crest in world space. Zero means no visible wave.
class TransitionLight {
    static constexpr double cooldown=25.;
    double elapsed_=cooldown;
public:
    static constexpr double duration=3.25;
    static constexpr double lead=duration-.46;
    float advance(double dt, double untilHit)
    {
        elapsed_+=dt;
        if (elapsed_>=cooldown && untilHit>=lead-.25 && untilHit<=lead)
            elapsed_=lead-untilHit;
        return elapsed_<duration ? float(elapsed_) : 0.f;
    }
    void reset() { elapsed_=cooldown; }
    void preview() { elapsed_=0; }
};

// Times are chapter-relative. Commit new marks just beyond the visible
// tunnel. Later estimates can never displace a mark already on screen.
class BeatRoad {
    struct Mark { double time; bool paired; };
    std::array<Mark,28> marks_{};
    int count_ = 0, number_ = 0;
    double cursor_ = -1, period_ = 0, confirmed_ = -1;

public:
    void clear() { *this = {}; }

    template<class Lookup>
    void update(double now, double velocity, Lookup gridAt)
    {
        if (cursor_<0 || cursor_<now-.5 || cursor_>now+9.) {
            clear();
            cursor_=now-.2;
        }
        int first=0;
        while (first<count_ && marks_[first].time<now-.26) ++first;
        if (first) {
            std::move(marks_.begin()+first,marks_.begin()+count_,marks_.begin());
            count_-=first;
        }
        while (cursor_<=now+2700./velocity && count_<int(marks_.size())) {
            auto grid=gridAt(std::max(0.,cursor_));
            if (grid.period>0) {
                confirmed_=cursor_;
                if (!period_) {
                    cursor_=grid.offset+std::ceil((cursor_-grid.offset)/grid.period)*grid.period;
                    period_=grid.period;
                } else {
                    // Preserve phase through fills. Ease small timing errors
                    // into future gaps and limit a single correction to 12%.
                    const double phase=std::remainder(grid.offset-cursor_,grid.period);
                    cursor_+=std::clamp(phase*.5,-.12*period_,.12*period_);
                    period_+=std::clamp(grid.period-period_,-.16*period_,.16*period_);
                }
            } else if (!period_ || cursor_-confirmed_>12.) {
                period_=0;
                if (cursor_>now) break;
                cursor_=now+.05;
                break;
            }
            marks_[count_++]={cursor_,(number_++%4)==0};
            cursor_+=period_;
        }
    }

    // Encode the fourth-beat flag in the sign. Bias keeps recently
    // passed marks ordered while their second stripe passes the camera.
    int paint(std::array<float,28>& output, double now, double velocity) const
    {
        return project(output,[=](double at) { return (at-now)*velocity; });
    }

    template<class Distance>
    int project(std::array<float,28>& output, Distance distance) const
    {
        int written=0;
        for (int i=0;i<count_;++i) {
            const float value=float(312.+distance(marks_[i].time));
            // At high speed the distance can pass through zero within the
            // retained tail. Drop it before the sign flag folds it back.
            if (value<120) continue;
            if (value>3100) break;
            output[written++]=marks_[i].paired ? -value : value;
        }
        return written;
    }
};
}

