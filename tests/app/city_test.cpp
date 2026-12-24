#include "city_renderer.hpp"
#include "beat_road.hpp"

#include <QCoreApplication>
#include <algorithm>
#include <cstdio>
#include <cmath>
#include <fcntl.h>
#include <io.h>
using namespace mkaplayer::ui;

static bool cameraTest()
{
    // An extended bore leaves enough time for multiple turns, a quiet
    // passage and a switch to fixed travel at all three base speeds.
    for (int preset=0; preset<3; ++preset) {
        const double base=CityFrame::velocity(preset);
        CityFrame ride{80000};
        auto& camera=ride.camera;
        double degrees=0;
        for (int i=0; i<60*24; ++i) {
            const double previous=camera.offset();
            camera.advance(ride.metres,1./60.,base,true,1.,1.,1.);
            const double change=std::remainder(camera.offset()-previous,2.*std::numbers::pi)*180./std::numbers::pi;
            if (std::abs(change)>.4 || camera.height()>135 || std::abs(camera.turn())>.378) return false;
            degrees+=change;
        }
        if (degrees<360 || camera.rate()<3.99 || camera.lens()>.88 || camera.height()<130) return false;
        for (int i=0; i<360; ++i)
            camera.advance(ride.metres,1./60.,base,true,0.,0.,0.);
        if (camera.rate()>.76 || camera.height()>2 || camera.lens()<1.) return false;
        for (int i=0; i<370; ++i)
            camera.advance(ride.metres,1./60.,base,false,0.,0.,0.);
        if (camera.active() || camera.rate()!=1 || camera.turn()!=0 || camera.height()!=0) return false;
    }
    // Cross the former ramp and several period boundaries. Sustained
    // music should produce a continuous roll with no braking or dip.
    CityFrame ride;
    for (int n=0;n<60*120;++n) {
        const double previous=ride.camera.offset();
        ride.camera.advance(ride.metres,1./60.,CityFrame::cruise,true,1.,1.,1.);
        if (n<60*10) continue;
        double roll=std::remainder(ride.camera.offset()-previous,2.*std::numbers::pi);
        if (std::abs(roll-.002*std::numbers::pi)>.00001 ||
            ride.camera.rate()<3.99 || ride.camera.height()<134.) return false;
    }
    return true;
}

int main(int argc, char** argv)
{
    QCoreApplication app(argc,argv);
    CityRenderer renderer;
    if (!renderer.initialize(nullptr)) return 1;
    if (app.arguments().contains(QStringLiteral("--wave"))) {
        _setmode(_fileno(stdout), _O_BINARY);
        CityFrame ride;
        ride.spacing=CityFrame::cruise*.5;
        TransitionLight accent;
        for (int i=0;i<360;++i) {
            ride.phase=std::fmod(i/30.,4.);
            ride.light=accent.advance(1./60.,3.5-i/60.);
            if (!renderer.draw({1920,1080},ride)) return 8;
            auto image=renderer.readback();
            if (image.isNull() || std::fwrite(image.constBits(),size_t(image.sizeInBytes()),1,stdout)!=1) return 9;
            ride.advance(1./60.);
        }
        return 0;
    }
    // A deterministic, silent ride at the same real-time rate as the player.
    if (app.arguments().contains(QStringLiteral("--video"))) {
        _setmode(_fileno(stdout), _O_BINARY);
        CityFrame ride;
        for (int i=0; i<60*58; ++i) {
            if (!renderer.draw({1920,1080},ride)) return 8;
            auto image = renderer.readback();
            if (image.isNull() || std::fwrite(image.constBits(),size_t(image.sizeInBytes()),1,stdout)!=1) return 9;
            ride.advance(1./60.);
        }
        return 0;
    }
    if (app.arguments().contains(QStringLiteral("--stills"))) {
        for (int m : {400,43580}) {
            if (!renderer.draw({3840,2160},{double(m)})) return 10;
            if (!renderer.readback().save(QStringLiteral("city-%1.png").arg(m))) return 11;
        }
        return 0;
    }
    if (app.arguments().contains(QStringLiteral("--profile"))) {
        const bool withMusic = app.arguments().contains(QStringLiteral("--music"));
        const bool withCamera = app.arguments().contains(QStringLiteral("--camera"));
        for (const auto size : {QSize(1920,1080), QSize(3840,2160)}) {
            for (bool wire : {false,true}) {
                std::vector<CityFrame> frames;
                for (int i=0; i<600; ++i) {
                    const double m=CityFrame::period*i/600.;
                    frames.push_back({m,wire,CityFrame::cruise*.5,std::fmod(i/30.,4.)});
                    if (withMusic) {
                        frames.back().cues = {{{545,1},{927,1},{990,1,22,1},{1450,1},{1080,1}}};
                    }
                    if (withCamera) {
                        auto& frame=frames.back();
                        frame.camera.advance(frame.metres,4.,CityFrame::cruise,true,.8,.8,.65);
                    }
                }
                for (int i=0; i<24; ++i) if (!renderer.draw(size,frames[i*24])) return 12;
                auto times = renderer.gpuMilliseconds(size, frames);
                if (times.size()!=frames.size()) return 13;
                const auto worst = std::max_element(times.begin(),times.end()) - times.begin();
                std::sort(times.begin(),times.end());
                std::printf("%dx%d %s GPU milliseconds median %.3f p95 %.3f p99 %.3f max %.3f at %.0fm, over 16.67ms: %td/%zu\n",
                    size.width(), size.height(), wire ? "wire" : "warp", times[300],times[570],times[594],
                    times.back(),frames[worst].metres, std::count_if(times.begin(),times.end(),[](double t){return t>1000./60.;}),times.size());
            }
        }
        return 0;
    }
    const bool benchmark = app.arguments().contains(QStringLiteral("--benchmark"));
    if (!cameraTest()) return 46;
    const QSize pixels = benchmark ? QSize(1920,1080) : QSize(640,360);
    CityFrame clock;
    const auto startMetres = clock.metres;
    for (int i = 0; i < 3600; ++i) clock.advance(1.0 / 60.0);
    if (std::abs(clock.metres - startMetres - 3500.0 * 1000 / 60) > 1e-5) return 7;
    // A single continuous ride, switching from 120 to 150 BPM. Existing
    // ripples keep their positions as upcoming markings change cadence.
    struct Tempo { double period, offset; };
    BeatRoad road;
    CityFrame timed;
    std::array<float,28> before{};
    for (int i=0;i<900;++i) {
        const double now=i/60.;
        road.update(now,CityFrame::cruise,[](double t) {
            return Tempo{t<6. ? .5 : .4,6.};
        });
        timed.markCount=road.paint(timed.marks,now,CityFrame::cruise);
        if (timed.markCount<3) return 26;
        if (i==0 || i==720) {
            auto interval=(std::abs(timed.marks[2])-std::abs(timed.marks[1]))/CityFrame::cruise;
            if (std::abs(interval-(i==0 ? .5 : .4))>.002) return 27;
        }
        if (i>0 && std::abs(before[0])>150 &&
            std::abs(std::abs(before[0])-std::abs(timed.marks[0])-CityFrame::cruise/60)>.01)
            return 28;
        before=timed.marks;
        timed.advance(1./60.);
    }
    if (std::abs(timed.metres-400.-15.*CityFrame::cruise)>1e-5) return 29;
    TransitionLight light;
    float prior=0;
    int peaks=0;
    for (int i=0;i<60*90;++i) {
        const float level=light.advance(1./60.,i%60==0 ? TransitionLight::lead-.01 : -1.);
        if (!prior && level>0) ++peaks;
        if (prior>0 && level>0 && std::abs(level-prior-1./60.)>.001) return 30;
        prior=level;
    }
    if (peaks!=4) return 31;
    // Check the wave and tunnel for abrupt exposure changes.
    const auto average = [](const QImage& image) {
        double value = 0;
        for (int y=0; y<image.height(); y+=4)
            for (int x=0; x<image.width(); x+=4)
                value += qGray(image.pixel(x,y));
        return value * 16 / (image.width()*image.height());
    };
    for (int i=0; i<256; ++i) {
        CityFrame sample{CityFrame::period*i/256.,false,CityFrame::cruise*.5,0};
        if (!renderer.draw(pixels,sample)) return 19;
        auto image=renderer.readback();
        if (image.isNull() || average(image)<5) return 20;
    }
    if (!renderer.draw(pixels,{400})) return 22;
    const auto first=renderer.readback();
    if (!renderer.draw(pixels,{CityFrame::period+400}) || first!=renderer.readback()) return 23;
    CityFrame orbit;
    orbit.camera.advance(orbit.metres,3.,CityFrame::cruise,true,.8,1.,.8);
    if (!renderer.draw(pixels,orbit)) return 47;
    const auto moving=renderer.readback();
    if (average(moving)<5 || !renderer.draw(pixels,{orbit.metres}) || renderer.readback()==moving) return 48;
    if (!renderer.draw(pixels,{400,false,CityFrame::cruise*.5,0})) return 24;
    const auto painted=renderer.readback();
    if (painted==first || std::abs(average(first)-average(painted))>4.) return 25;
    // Each instrument should be visible on its own without changing the
    // wireframe or leaving stale light in the next frame.
    CityFrame music{400};
    music.cues = {{{545,1},{927,1},{990,1,22,1},{1450,1},{1080,1}}};
    for (size_t i=0; i<music.cues.size(); ++i) {
        CityFrame single{400};
        single.cues[i]=music.cues[i];
        if (!renderer.draw(pixels,single) || renderer.readback()==first) return 41;
    }
    if (!renderer.draw(pixels,music)) return 42;
    const double accentPeak=std::abs(average(renderer.readback())-average(first));
    std::printf("All accents mean delta %.3f\n",accentPeak);
    if (accentPeak>12.) return 42;
    if (!renderer.draw(pixels,{400}) || renderer.readback()!=first) return 43;
    music.wireframe=true;
    if (!renderer.draw(pixels,music)) return 44;
    auto wire=renderer.readback();
    if (!renderer.draw(pixels,{400,true}) || renderer.readback()!=wire) return 45;
    // The incoming front should brighten a visible part of the tube while
    // leaving overall exposure steady.
    CityFrame illuminated{400};
    double lastMean=average(first), peak=0, maxStep=0;
    for (int i=1;i<=195;++i) {
        illuminated.light=float(i/60.);
        if (!renderer.draw(pixels,illuminated)) return 32;
        const auto glow=renderer.readback();
        const double mean=average(glow);
        peak=std::max(peak,mean-average(first));
        maxStep=std::max(maxStep,std::abs(mean-lastMean));
        lastMean=mean;
        if (benchmark && i%15==0) glow.save(QStringLiteral("wave-%1.png").arg(i));
    }
    std::printf("Transition light peak mean delta %.3f, max step %.3f\n",peak,maxStep);
    if (peak<6. || peak>45 || maxStep>4 || std::abs(lastMean-average(first))>.05) return 33;
    if (benchmark) painted.save(QStringLiteral("beat.png"));
    QImage last;
    for (int m : {400, 400, 16500, 24500, 34200, 43580, 45000, 46200, 47100, 47450, 47500, 48000, 49000, 50000, 50400, 51000, 52300, 65100, 74900, 75050}) {
        CityFrame frame{double(m), last.isNull()};
        if (!renderer.draw(pixels,frame)) return 2;
        auto image = renderer.readback();
        if (image.isNull() || image == last) return 3;
        if (benchmark && !image.save(QStringLiteral("tube-%1-%2.png").arg(m).arg(int(frame.wireframe)))) return 4;
        last = image;
    }
    // Moving the local ring origin by one row, even at the longitudinal
    // phase wrap, must leave the same image for a subpixel movement.
    for (double seam : {64., 47488., CityFrame::period, CityFrame::period*302.}) {
        if (!renderer.draw(pixels,{seam-.001})) return 37;
        const auto beforeSeam=renderer.readback();
        if (!renderer.draw(pixels,{seam+.001})) return 38;
        const auto afterSeam=renderer.readback();
        if (beforeSeam.isNull() || afterSeam.isNull()) return 39;
        double error=0;
        for (int y=0;y<pixels.height();y+=4)
            for (int x=0;x<pixels.width();x+=4)
                error+=std::abs(qGray(beforeSeam.pixel(x,y))-qGray(afterSeam.pixel(x,y)));
        if (error*16/(pixels.width()*pixels.height())>.5) return 40;
    }
    double previous = 0;
    for (double m=44500; m<53500; m+=CityFrame::cruise/60) {
        if (!renderer.draw({640,360},{m})) return 14;
        const auto image = renderer.readback();
        if (image.isNull()) return 15;
        const auto current = average(image);
        if (previous && std::abs(current-previous)>10) {
            std::printf("Mean brightness changed by %.2f at %.1f m\n",current-previous,m);
            return 16;
        }
        previous = current;
    }
    return 0;
}
