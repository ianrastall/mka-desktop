#pragma once

#include "city_renderer.hpp"
#include "beat_road.hpp"
#include <QElapsedTimer>
#include <QTimer>
#include <QWidget>

namespace mkaplayer {
class MainViewModel;

namespace ui {
class CityView final : public QWidget {
    Q_OBJECT
public:
    CityView(MainViewModel& player, QWidget* parent);
    void setMotionPaused(bool paused);
    void tapBeat();
    void setBeatMarks(bool enabled);
    void previewLight();
    void setWireframe(bool enabled);
    QPaintEngine* paintEngine() const override;

signals:
    void toggleFullScreen();
    void unavailable();

protected:
    void paintEvent(QPaintEvent*) override;
    void showEvent(QShowEvent*) override;
    void hideEvent(QHideEvent*) override;
    void mouseDoubleClickEvent(QMouseEvent*) override;

private:
    void updateClock();
    void updateMusicLights();
    void updateMarks();
    void advance();

    MainViewModel& player_;
    std::unique_ptr<CityRenderer> renderer_;
    CityFrame frame_;
    BeatRoad road_;
    TransitionLight light_;
    QTimer timer_;
    QElapsedTimer clock_;
    double firstTap_ = -1, lastTap_ = -1, tappedPeriod_ = 0;
    int intervals_ = 0;
    double trackSeconds_ = 0;
    double reported_ = -1;
    int chapter_ = -1;
    bool preview_ = false;
    bool beatMarks_ = true;
    bool motionPaused_ = false;
    bool failed_ = false;
    bool native_ = false;
};
}
}
