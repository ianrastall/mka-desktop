#pragma once

#include "music_camera.hpp"
#include <memory>
#include <array>
#include <vector>
#include <span>
#include <QImage>

namespace mkaplayer::ui {

struct CityFrame {
    static constexpr double cruise = 3500.0 / 3.6;
    double metres = 400;
    static double velocity(int preset)
    {
        constexpr double speeds[] = {1750.0 / 3.6, cruise, 3600.0 / 3.6};
        return speeds[preset];
    }
    void advance(double seconds, int preset = 1)
    {
        metres += seconds * velocity(preset);
    }
    bool wireframe = false;
    double spacing = 0, phase = 0;
    std::array<float,28> marks{};
    int markCount = 0;
    float light = 0;
    static constexpr double period = 131072.;
    MusicCamera camera{};
    double speed(int preset) const { return velocity(preset)*camera.rate(); }
    // Distance ahead, brightness, offset around the wall, palette index.
    std::array<std::array<float,4>,5> cues{};
};

class CityRenderer {
public:
    CityRenderer();
    ~CityRenderer();
    bool initialize(void* window);
    bool draw(QSize pixels, const CityFrame& frame);
    QImage readback() const;
    std::vector<double> gpuMilliseconds(QSize size, std::span<const CityFrame> frames);

private:
    struct Backend;
    std::unique_ptr<Backend> gpu_;
};

}
