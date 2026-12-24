#include "city_view.hpp"

#include <mkaplayer/main_view_model.hpp>
#include <QGuiApplication>
#include <QMouseEvent>

namespace mkaplayer::ui {

CityView::CityView(MainViewModel& player, QWidget* parent) : QWidget(parent), player_(player)
{
    setAccessibleName(tr("Tube City"));
    native_ = QGuiApplication::platformName() == QStringLiteral("windows");
    if (native_) {
        setAttribute(Qt::WA_NativeWindow);
        setAttribute(Qt::WA_PaintOnScreen);
        setAttribute(Qt::WA_NoSystemBackground);
        setAttribute(Qt::WA_OpaquePaintEvent);
    }
    timer_.setTimerType(Qt::PreciseTimer);
    timer_.setInterval(16);
    connect(&timer_, &QTimer::timeout, this, &CityView::advance);
    connect(&player_, &MainViewModel::preferencesChanged, this, [this] {
        if (!player_.preferences().musicLights) frame_.cues = {};
        else if (!motionPaused_) updateMusicLights();
        if (!player_.preferences().transitionLights) {
            frame_.light=0;
            light_.reset();
            preview_=false;
            updateClock();
        }
        update();
    });
    connect(&player_, &MainViewModel::albumChanged, this, [this] { chapter_ = -2; });
    connect(&player_, &MainViewModel::playbackChanged, this, &CityView::updateClock);
}

QPaintEngine* CityView::paintEngine() const
{
    return native_ ? nullptr : QWidget::paintEngine();
}

void CityView::setMotionPaused(bool paused)
{
    motionPaused_ = paused;
    updateClock();
}

void CityView::tapBeat()
{
    if (!timer_.isActive() || motionPaused_ || player_.playback().state!=MKA_PLAYING) return;
    const double now = trackSeconds_ + clock_.nsecsElapsed()*1e-9;
    const double interval = now-lastTap_;
    if (firstTap_<0 || interval>1.5 || interval<.24) {
        firstTap_ = now;
        intervals_ = 0;
    } else if (++intervals_>=2) {
        tappedPeriod_ = (now-firstTap_)/intervals_;
        road_.clear();
    }
    lastTap_ = now;
}

void CityView::setBeatMarks(bool enabled)
{
    beatMarks_ = enabled;
    road_.clear();
    firstTap_ = lastTap_ = -1;
    tappedPeriod_ = 0;
    updateMarks();
    update();
}

void CityView::updateMusicLights()
{
    const double velocity = frame_.speed(player_.preferences().speed);
    // Place each light on a fixed part of the spiral as the camera passes.
    constexpr double target[] = {545,927,990,1450,1080};
    const auto pulses = player_.musicAt(trackSeconds_);
    for (size_t i=0; i<pulses.size(); ++i) {
        const auto& p = pulses[i];
        frame_.cues[i] = {float(target[i]-p.age*velocity),p.strength,
                          float(12+10*p.plate),float(p.plate%2)};
    }
}

void CityView::updateMarks()
{
    frame_.markCount=0;
    if (!beatMarks_) return;
    const double velocity = frame_.speed(player_.preferences().speed);
    // Queue far enough ahead to cover the slowest part of a deceleration.
    const double minimum=CityFrame::velocity(player_.preferences().speed)*.75;
    road_.update(trackSeconds_,frame_.camera.active() ? minimum : velocity,[this](double at) {
        return tappedPeriod_>0 ? MkaTempo{tappedPeriod_,lastTap_,0,0} : player_.tempoAt(at);
    });
    if (!frame_.camera.active()) {
        frame_.markCount=road_.paint(frame_.marks,trackSeconds_,velocity);
        return;
    }
    // Integrate the upcoming pace in order of beat time. Multiplying every
    // timestamp by the current speed would push stripes backwards on a surge.
    auto camera=frame_.camera;
    double distance=frame_.metres, time=trackSeconds_;
    const auto& prefs=player_.preferences();
    frame_.markCount=road_.project(frame_.marks,[&](double at) {
        if (at<=trackSeconds_) return (at-trackSeconds_)*velocity;
        while (time<at && distance-frame_.metres<2800.) {
            const double next=std::min(at,time+.20);
            const auto motion=player_.movementAt((time+next)*.5);
            camera.advance(distance,next-time,CityFrame::velocity(prefs.speed),
                           prefs.musicCamera,motion.drive,0.,0.);
            time=next;
        }
        return distance-frame_.metres;
    });
}

void CityView::previewLight()
{
    if (preview_ || frame_.wireframe || !player_.preferences().transitionLights) return;
    preview_=true;
    light_.preview();
    updateClock();
}

void CityView::setWireframe(bool enabled)
{
    frame_.wireframe = enabled;
    update();
}

void CityView::updateClock()
{
    const bool run = isVisible() && !window()->isMinimized() && !failed_ &&
                     (preview_ || (!motionPaused_ && player_.playback().state == MKA_PLAYING));
    // Interpolate the player's sparse time reports at frame rate. Re-anchor
    // on seeks, restarts and chapter changes, ignoring small poll jitter.
    const double position = player_.trackPosition();
    if (chapter_!=player_.playback().chapter) {
        tappedPeriod_ = 0;
        firstTap_ = lastTap_ = -1;
    }
    if (!timer_.isActive() || !run || chapter_!=player_.playback().chapter ||
        (reported_!=position && std::abs(trackSeconds_-position)>.115)) {
        if (chapter_!=player_.playback().chapter || std::abs(trackSeconds_-position)>.115)
            road_.clear();
        if (!preview_ && chapter_==player_.playback().chapter && std::abs(trackSeconds_-position)>2.) {
            light_.reset();
            frame_.light=0;
        }
        trackSeconds_ = position;
    }
    chapter_ = player_.playback().chapter;
    reported_ = position;
    if (!motionPaused_) {
        updateMusicLights();
        updateMarks();
        if (!run) update();
    }
    if (run && !timer_.isActive()) {
        clock_.start();
        timer_.start();
    } else if (!run) {
        timer_.stop();
    }
}

void CityView::advance()
{
    const double dt = clock_.nsecsElapsed()*1e-9;
    clock_.restart();
    const bool moving=!motionPaused_ && player_.playback().state==MKA_PLAYING;
    if (moving) {
        const auto motion=player_.movementAt(trackSeconds_);
        const auto& prefs=player_.preferences();
        frame_.camera.advance(frame_.metres,dt,CityFrame::velocity(prefs.speed),
                              prefs.musicCamera,motion.drive,motion.rotation,motion.lift);
        trackSeconds_+=dt;
        updateMusicLights();
        updateMarks();
    }
    if (player_.preferences().transitionLights && (moving || preview_)) {
        // Read both sides of the two-second grid boundary. A delayed
        // frame must not drop a hit as it crosses into the next slot.
        double lead=-1.;
        if (!preview_) {
            for (double ahead : {0.,2.,TransitionLight::lead}) {
                const auto t=player_.tempoAt(trackSeconds_+ahead).transition;
                if (t>0 && t>=trackSeconds_ && t<=trackSeconds_+TransitionLight::lead) {
                    lead=t-trackSeconds_;
                    break;
                }
            }
        }
        frame_.light=light_.advance(dt,lead);
        if (preview_ && frame_.light==0) {
            preview_=false;
            if (!moving) timer_.stop();
        }
    }
    update();
}

void CityView::showEvent(QShowEvent*)
{
    updateClock();
    update();
}

void CityView::hideEvent(QHideEvent*)
{
    timer_.stop();
}

void CityView::paintEvent(QPaintEvent*)
{
    if (!native_ || failed_ || size().isEmpty() || window()->isMinimized()) return;
    if (!renderer_) {
        renderer_ = std::make_unique<CityRenderer>();
        failed_ = !renderer_->initialize(reinterpret_cast<void*>(winId()));
    }
    if (failed_ || !renderer_->draw(size()*devicePixelRatioF(),frame_)) {
        failed_ = true;
        timer_.stop();
        emit unavailable();
    }
}

void CityView::mouseDoubleClickEvent(QMouseEvent* e)
{
    if (e->button() == Qt::LeftButton) emit toggleFullScreen();
}
}
