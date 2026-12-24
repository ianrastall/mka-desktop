#include "panel_surface.hpp"

#include <QApplication>
#include <QEvent>
#include <QScopedValueRollback>

#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>

namespace mkaplayer::ui {

struct PanelSurface::Buffer {
    HDC dc = CreateCompatibleDC(nullptr);
    HBITMAP bitmap = nullptr;
    HGDIOBJ previous = nullptr;
    QImage image;

    explicit Buffer(QSize size)
    {
        BITMAPINFO info{};
        info.bmiHeader.biSize = sizeof(BITMAPINFOHEADER);
        info.bmiHeader.biWidth = size.width();
        info.bmiHeader.biHeight = -size.height();
        info.bmiHeader.biPlanes = 1;
        info.bmiHeader.biBitCount = 32;
        info.bmiHeader.biCompression = BI_RGB;
        void* bits = nullptr;
        bitmap = CreateDIBSection(dc,&info,DIB_RGB_COLORS,&bits,nullptr,0);
        if (dc && bitmap && bits) {
            previous = SelectObject(dc,bitmap);
            image = QImage(static_cast<uchar*>(bits),size.width(),size.height(),
                           QImage::Format_ARGB32_Premultiplied);
        }
    }
    ~Buffer()
    {
        image = {};
        if (previous) SelectObject(dc,previous);
        if (bitmap) DeleteObject(bitmap);
        if (dc) DeleteDC(dc);
    }
};

PanelSurface::PanelSurface(QWidget* host) : QObject(host), host_(host)
{
    repaint_.setSingleShot(true);
    connect(&repaint_,&QTimer::timeout,this,&PanelSurface::compose);
    qApp->installEventFilter(this);
}

PanelSurface::~PanelSurface() = default;

void PanelSurface::setOpacity(int percent)
{
    opacity_=percent;
    refresh();
}

void PanelSurface::refresh()
{
    if (!painting_ && !repaint_.isActive()) repaint_.start(0);
}

bool PanelSurface::eventFilter(QObject* obj,QEvent* event)
{
    if (!painting_ && event->type()==QEvent::Paint && obj->isWidgetType()) {
        auto* widget=static_cast<QWidget*>(obj);
        if (widget==host_ || (host_->isAncestorOf(widget) && widget->window()==host_->window()))
            refresh();
    }
    return false;
}

void PanelSurface::compose()
{
    if (!host_->isVisible() || host_->size().isEmpty() || host_->window()->isMinimized()) return;
    const auto hwnd=reinterpret_cast<HWND>(host_->internalWinId());
    if (!hwnd) return;
    QScopedValueRollback guard(painting_,true);
    RECT rect{};
    if (!GetClientRect(hwnd,&rect) || !rect.right || !rect.bottom) return;
    const QSize size(rect.right,rect.bottom);
    if (!buffer_ || buffer_->image.size()!=size) buffer_=std::make_unique<Buffer>(size);
    auto& frame=buffer_->image;
    if (frame.isNull()) return;
    const qreal scale=host_->devicePixelRatioF();
    frame.setDevicePixelRatio(scale);
    frame.fill(Qt::transparent);
    host_->render(&frame);

    // Match only flat theme fills. Glyphs, selection, dividers and controls
    // retain their original coverage. Exclude cover art even if it contains
    // pixels matching the palette.
    const auto palette=host_->palette();
    const auto window=palette.color(QPalette::Window).rgb();
    const auto base=palette.color(QPalette::Base).rgb();
    const auto alternate=palette.color(QPalette::AlternateBase).rgb();
    QRect cover;
    if (auto* art=host_->findChild<QWidget*>(QStringLiteral("cover")); art && art->isVisibleTo(host_)) {
        cover=QRect(art->mapTo(host_,QPoint())*scale,art->size()*scale);
    }
    const int alpha=(opacity_*255+50)/100;
    const auto faded=[alpha](QRgb value) { return qPremultiply(qRgba(qRed(value),qGreen(value),qBlue(value),alpha)); };
    const auto dimWindow=faded(window),dimBase=faded(base),dimAlternate=faded(alternate);
    const auto region=host_->mask().isEmpty() ? QRegion(host_->rect()) : host_->mask();
    for (const QRect& logical : region) {
        const auto bounds=QRect(logical.topLeft()*scale,logical.size()*scale).intersected(frame.rect());
        for (int y=bounds.top();y<=bounds.bottom();++y) {
            auto* row=reinterpret_cast<QRgb*>(frame.scanLine(y));
            for (int x=bounds.left();x<=bounds.right();++x) {
                if (cover.contains(x,y)) continue;
                if (row[x]==window) row[x]=dimWindow;
                else if (row[x]==base) row[x]=dimBase;
                else if (row[x]==alternate) row[x]=dimAlternate;
            }
        }
    }
    const auto style=GetWindowLongPtrW(hwnd,GWL_EXSTYLE);
    if (!(style & WS_EX_LAYERED)) SetWindowLongPtrW(hwnd,GWL_EXSTYLE,style|WS_EX_LAYERED);
    POINT origin{};
    SIZE extent{size.width(),size.height()};
    BLENDFUNCTION blend{AC_SRC_OVER,0,255,AC_SRC_ALPHA};
    if (!UpdateLayeredWindow(hwnd,nullptr,nullptr,&extent,buffer_->dc,&origin,0,&blend,ULW_ALPHA))
        SetWindowLongPtrW(hwnd,GWL_EXSTYLE,style & ~WS_EX_LAYERED);
}
}

