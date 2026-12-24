#pragma once

#include <QElapsedTimer>
#include <QMainWindow>


class QAction;
class QLabel;
class QMenu;
class QPlainTextEdit;
class QSlider;
class QTableView;
class QTextEdit;
class QToolButton;
class QCloseEvent;
class QDropEvent;
class QDragEnterEvent;

namespace ads {
class CDockManager;
class CDockWidget;
}

namespace titania {
class SettingsWindow;
}

namespace mkaplayer {
class MainViewModel;

namespace ui {
class CityView;
class PanelSurface;

class MainWindow final : public QMainWindow {
    Q_OBJECT

public:
    MainWindow(MainViewModel& model, bool persistent, QWidget* parent = nullptr);
    void receiveLaunch(const QString& path);
    bool smokeTest();

protected:
    void closeEvent(QCloseEvent* event) override;
    void dragEnterEvent(QDragEnterEvent* event) override;
    void dropEvent(QDropEvent* event) override;
    void changeEvent(QEvent* event) override;

private:
    void buildDocks(QWidget* parent);
    QWidget* buildTransport(QWidget* parent);
    void buildMenus();
    void openFile();
    void refreshRecent();
    void refreshAlbum();
    void refreshPlayback();
    void refreshExtras();
    void refreshLyrics();
    void refreshFeedback();
    void applyPreferences();
    void showNotes();
    void showSettings();
    void toggleFullScreen();
    void updateChrome();
    bool eventFilter(QObject*, QEvent*) override;
    void updatePanels();
    void updatePanelOpacity();
    void restoreSavedLayout();
    void saveLayout();
    void finishClosing();

    MainViewModel& model_;
    bool persistent_, closing_ = false, stopped_ = false, restoreMaximized_ = false, docksRestored_ = false;
    bool layoutReady_ = false, layoutSaving_ = false;
    int selectedRow_ = -1;
    QElapsedTimer seekGrace_;
    ads::CDockManager* docks_ = nullptr;
    ads::CDockWidget* albumDock_ = nullptr;
    ads::CDockWidget* lyricDock_ = nullptr;
    QTableView* tracks_ = nullptr;
    QLabel* albumTitle_ = nullptr;
    QLabel* nowPlaying_ = nullptr;
    QLabel* albumProgress_ = nullptr;
    QLabel* albumTempo_ = nullptr;
    QLabel* albumDetails_ = nullptr;
    QLabel* art_ = nullptr;
    QLabel* emptyLyrics_ = nullptr;
    QLabel* status_ = nullptr;
    QLabel* format_ = nullptr;
    QLabel* notice_ = nullptr;
    QLabel* time_ = nullptr;
    QSlider* seek_ = nullptr;
    QSlider* volume_ = nullptr;
    QTextEdit* timed_ = nullptr;
    QPlainTextEdit* plain_ = nullptr;
    QToolButton* notesButton_ = nullptr;
    PanelSurface* surface_ = nullptr;
    CityView* city_ = nullptr;
    QWidget* stage_ = nullptr;
    ads::CDockWidget* trackDock_ = nullptr;
    QWidget* aperture_ = nullptr;
    QAction* panels_ = nullptr;
    QWidget* transport_ = nullptr;
    QAction* open_ = nullptr;
    QAction* viewTracks_ = nullptr;
    QAction* fullScreen_ = nullptr;
    QMenu* recent_ = nullptr;
    QAction* play_ = nullptr;
    QAction* closeAlbum_ = nullptr;
    QAction* previous_ = nullptr;
    QAction* next_ = nullptr;
    QAction* back_ = nullptr;
    QAction* forward_ = nullptr;
    QAction* mute_ = nullptr;
    QAction* volumeDown_ = nullptr;
    QAction* volumeUp_ = nullptr;
    QAction* notes_ = nullptr;
    titania::SettingsWindow* settings_ = nullptr;
};

}
}
