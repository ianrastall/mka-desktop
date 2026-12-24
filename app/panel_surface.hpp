#pragma once

#include <QWidget>
#include <QTimer>
#include <QImage>
#include <memory>

namespace mkaplayer::ui {

// Native child surface. Only widget changes need a new bitmap. Windows
// composites the resulting premultiplied pixels over every tunnel frame.
class PanelSurface final : public QObject {
public:
    explicit PanelSurface(QWidget* host);
    ~PanelSurface() override;
    void setOpacity(int percent);
    void refresh();

private:
    bool eventFilter(QObject*, QEvent*) override;
    void compose();
    struct Buffer;
    std::unique_ptr<Buffer> buffer_;
    QWidget* host_;
    QTimer repaint_;
    int opacity_ = 100;
    bool painting_ = false;
};
}

