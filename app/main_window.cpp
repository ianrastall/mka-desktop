#include "main_window.hpp"
#include "album_notes_dialog.hpp"

#include <sophia/main_view_model.hpp>

#include <titania/application.hpp>
#include <titania/docking.hpp>
#include <titania/icons.hpp>
#include <titania/settings.hpp>
#include <titania/settings_window.hpp>
#include <titania/theme.hpp>

#include <DockAreaWidget.h>
#include <DockManager.h>
#include <DockWidget.h>
#include <IconProvider.h>

#include <QAction>
#include <QApplication>
#include <QCheckBox>
#include <QCloseEvent>
#include <QComboBox>
#include <QDialog>
#include <QDialogButtonBox>
#include <QDragEnterEvent>
#include <QFileDialog>
#include <QFileInfo>
#include <QFormLayout>
#include <QFutureWatcher>
#include <QGuiApplication>
#include <QHeaderView>
#include <QLabel>
#include <QMenuBar>
#include <QMessageBox>
#include <QMimeData>
#include <QMouseEvent>
#include <QPlainTextEdit>
#include <QScreen>
#include <QSignalBlocker>
#include <QSlider>
#include <QStatusBar>
#include <QShortcut>
#include <QStyleOptionSlider>
#include <QTableView>
#include <QTextEdit>
#include <QTimer>
#include <QToolButton>
#include <QVBoxLayout>

#include <algorithm>
#include <utility>

namespace sophia::ui {
namespace {

constexpr int seekUnits = 10000;
constexpr int pointerRestTime = 2500;
constexpr auto actionPause = char16_t(0xe769);
constexpr auto actionPrevious = char16_t(0xe892);
constexpr auto actionNext = char16_t(0xe893);
constexpr auto actionVolume = char16_t(0xe767);
constexpr auto actionMute = char16_t(0xe74f);

QLabel* label(QWidget* parent, const QString& text = {})
{
    auto* widget = new QLabel(text, parent);
    widget->setTextFormat(Qt::PlainText);
    return widget;
}

void heading(QWidget* widget)
{
    auto font = widget->font();
    font.setWeight(QFont::DemiBold);
    font.setPointSizeF(font.pointSizeF() * 1.25);
    widget->setFont(font);
}

ads::CDockWidget* pane(ads::CDockManager& manager, const QString& name, const QString& title, QWidget* contents)
{
    auto* result = new ads::CDockWidget(&manager, title);
    result->setObjectName(name);
    contents->setBackgroundRole(QPalette::Window);
    contents->setAutoFillBackground(true);
    result->setWidget(contents, ads::CDockWidget::ForceNoScrollArea);
    return result;
}

QToolButton* commandButton(QWidget* parent, QAction* action, Qt::ToolButtonStyle style = Qt::ToolButtonIconOnly)
{
    auto* button = new QToolButton(parent);
    button->setToolButtonStyle(style);
    button->setDefaultAction(action);
    return button;
}

class SeekSlider final : public QSlider {
public:
    explicit SeekSlider(QWidget* parent) : QSlider(Qt::Horizontal, parent)
    {
        setRange(0, seekUnits);
        setSingleStep(50);
        setPageStep(500);
    }

protected:
    void mousePressEvent(QMouseEvent* event) override
    {
        if (event->button() != Qt::LeftButton) {
            QSlider::mousePressEvent(event);
            return;
        }
        QStyleOptionSlider options;
        initStyleOption(&options);
        const auto handle = style()->subControlRect(QStyle::CC_Slider, &options, QStyle::SC_SliderHandle, this);
        if (handle.contains(event->position().toPoint())) {
            QSlider::mousePressEvent(event);
            return;
        }
        const auto groove = style()->subControlRect(QStyle::CC_Slider, &options, QStyle::SC_SliderGroove, this);
        setValue(QStyle::sliderValueFromPosition(minimum(), maximum(),
            int(event->position().x()) - groove.left() - handle.width() / 2,
            std::max(1, groove.width() - handle.width()), options.upsideDown));
        event->accept();
    }
};

}

// The native window the canvas draws in, with a message over it while there is no picture. The canvas
// belongs to another program, so what lies over it has to be a native window too.
class Stage final : public QWidget {
public:
    Stage(MainViewModel& model, QWidget* parent)
        : QWidget(parent)
        , model_(model)
        , place_(new QWidget(this))
        , message_(label(this))
    {
        setMinimumSize(220, 160);
        for (QWidget* widget : {place_, static_cast<QWidget*>(message_)}) {
            widget->setAttribute(Qt::WA_DontCreateNativeAncestors);
            widget->setAttribute(Qt::WA_NativeWindow);
            widget->setMouseTracking(true);
            widget->setAutoFillBackground(true);
        }
        place_->installEventFilter(this);
        message_->setAlignment(Qt::AlignCenter);
        message_->setWordWrap(true);
        message_->setMargin(24);
        message_->raise();
        if (QGuiApplication::platformName() == QStringLiteral("windows")) model_.setPicturePlace(place_->winId());
    }

    void show(Picture picture)
    {
        switch (picture) {
        case Picture::NoAlbum: message_->setText(tr("Open a Sophia album or drop a .sofi file here")); break;
        case Picture::NoCues: message_->setText(tr("No picture for this track. It has no cue data.")); break;
        case Picture::Preparing: message_->setText(tr("Preparing the picture…")); return;
        case Picture::Failed: message_->setText(tr("The picture could not be drawn. The music goes on.")); break;
        case Picture::Shown: break;
        }
        message_->setVisible(picture != Picture::Shown);
    }
    [[nodiscard]] bool showsPicture() const { return message_->isHidden(); }
    [[nodiscard]] QString message() const { return message_->text(); }

protected:
    void resizeEvent(QResizeEvent*) override
    {
        place_->setGeometry(rect());
        message_->setGeometry(rect());
        model_.fitPicture();
    }
    bool eventFilter(QObject* object, QEvent* event) override
    {
        if (event->type() == QEvent::WinIdChange && place_->internalWinId()) model_.setPicturePlace(place_->internalWinId());
        return QWidget::eventFilter(object, event);
    }

private:
    MainViewModel& model_;
    QWidget* place_;
    QLabel* message_;
};

MainWindow::MainWindow(MainViewModel& model, bool persistent, QWidget* parent)
    : QMainWindow(parent)
    , model_(model)
    , persistent_(persistent)
{
    setWindowTitle(titania::identity().name);
    setMinimumSize(800, 500);
    setAcceptDrops(true);

    auto* central = new QWidget(this);
    auto* layout = new QVBoxLayout(central);
    layout->setContentsMargins(0, 0, 0, 0);
    layout->setSpacing(0);
    notice_ = label(central);
    notice_->setWordWrap(true);
    notice_->setTextInteractionFlags(Qt::TextSelectableByMouse);
    notice_->setMargin(12);
    notice_->hide();
    layout->addWidget(notice_);
    buildDocks(central);
    layout->addWidget(docks_, 1);
    buildMenus();
    transport_ = buildTransport(central);
    layout->addWidget(transport_);
    pointerRest_.setSingleShot(true);
    pointerRest_.setInterval(pointerRestTime);
    connect(&pointerRest_, &QTimer::timeout, this, [this] {
        if (!isFullScreen()) return;
        if (transport_->isVisible() && (transport_->underMouse() || seek_->isSliderDown() || volume_->isSliderDown())) {
            pointerRest_.start();
            return;
        }
        transport_->hide();
        stage_->setCursor(Qt::BlankCursor);
    });
    qApp->installEventFilter(this);
    auto* escape = new QShortcut(QKeySequence(Qt::Key_Escape), this);
    connect(escape, &QShortcut::activated, this, [this] {
        if (isFullScreen()) toggleFullScreen();
    });
    setCentralWidget(central);

    status_ = label(this);
    status_->setSizePolicy(QSizePolicy::Ignored, QSizePolicy::Preferred);
    format_ = label(this);
    statusBar()->addWidget(status_, 1);
    statusBar()->addPermanentWidget(format_);

    connect(&model_, &MainViewModel::albumChanged, this, &MainWindow::refreshAlbum);
    connect(&model_, &MainViewModel::playbackChanged, this, &MainWindow::refreshPlayback);
    connect(&model_, &MainViewModel::extrasChanged, this, &MainWindow::refreshExtras);
    connect(&model_, &MainViewModel::lyricChanged, this, &MainWindow::refreshLyrics);
    connect(&model_, &MainViewModel::feedbackChanged, this, &MainWindow::refreshFeedback);
    connect(&model_, &MainViewModel::recentChanged, this, &MainWindow::refreshRecent);
    connect(&model_, &MainViewModel::preferencesChanged, this, &MainWindow::applyPreferences);
    connect(&model_, &MainViewModel::pictureChanged, this, &MainWindow::refreshPicture);
    connect(&model_, &MainViewModel::stopped, this, [this] {
        stopped_ = true;
        finishClosing();
    });

    resize(1280, 800);
    if (const auto* screen = QGuiApplication::primaryScreen()) {
        move(screen->availableGeometry().center() - rect().center());
    }
    docks_->setSplitterSizes(docks_->centralWidget()->dockAreaWidget(), {940, 340});
    docks_->setSplitterSizes(trackDock_->dockAreaWidget(), {340, 300});
    restoreSavedLayout();
    refreshAlbum();
    refreshPlayback();
    refreshExtras();
    refreshFeedback();
    refreshPicture();
}

void MainWindow::buildDocks(QWidget* parent)
{
    ads::CDockManager::setConfigFlag(ads::CDockManager::DockAreaHasCloseButton, false);
    auto& dockIcons = ads::CDockManager::iconProvider();
    dockIcons.registerCustomIcon(ads::TabCloseIcon, titania::fluentIcon(titania::glyph::cancel));
    dockIcons.registerCustomIcon(ads::DockAreaMenuIcon, titania::fluentIcon(0xe70d));
    dockIcons.registerCustomIcon(ads::DockAreaUndockIcon, titania::fluentIcon(0xe8a7));
    docks_ = new ads::CDockManager(parent);
    auto* trackPane = new QWidget(docks_);
    auto* trackLayout = new QVBoxLayout(trackPane);
    trackLayout->setContentsMargins(12, 12, 12, 12);
    tracks_ = new QTableView(trackPane);
    tracks_->setObjectName(QStringLiteral("tracks"));
    tracks_->setAccessibleName(tr("Tracks"));
    tracks_->setModel(model_.tracks());
    tracks_->setSelectionBehavior(QAbstractItemView::SelectRows);
    tracks_->setSelectionMode(QAbstractItemView::SingleSelection);
    tracks_->setEditTriggers(QAbstractItemView::NoEditTriggers);
    tracks_->setAlternatingRowColors(true);
    tracks_->setShowGrid(false);
    tracks_->verticalHeader()->hide();
    tracks_->verticalHeader()->setDefaultSectionSize(32);
    auto* columns = tracks_->horizontalHeader();
    columns->setSectionResizeMode(0, QHeaderView::Fixed);
    columns->setSectionResizeMode(1, QHeaderView::Stretch);
    columns->setSectionResizeMode(2, QHeaderView::Fixed);
    columns->resizeSection(0, 44);
    columns->resizeSection(2, 76);
    trackLayout->addWidget(tracks_);
    for (auto signal : {&QTableView::clicked, &QTableView::activated}) {
        connect(tracks_, signal, this, [this](const QModelIndex& index) { model_.selectTrack(index.row()); });
    }
    stage_ = new Stage(model_, docks_);
    auto* central = docks_->setCentralWidget(pane(*docks_, QStringLiteral("picture"), tr("Picture"), stage_));
    central->setAllowedAreas(ads::OuterDockAreas);
    trackDock_ = pane(*docks_,QStringLiteral("tracks"),tr("Tracks"),trackPane);
    docks_->addDockWidget(ads::RightDockWidgetArea,trackDock_,central);

    auto* albumPane = new QWidget(docks_);
    albumPane->setMinimumWidth(160);
    auto* albumLayout = new QVBoxLayout(albumPane);
    albumLayout->setContentsMargins(12, 12, 12, 12);
    albumLayout->setSpacing(12);
    art_ = label(albumPane);
    art_->setObjectName(QStringLiteral("cover"));
    art_->setAccessibleName(tr("Album cover"));
    art_->setAlignment(Qt::AlignCenter);
    albumTitle_ = label(albumPane);
    albumTitle_->setWordWrap(true);
    albumTitle_->setTextInteractionFlags(Qt::TextSelectableByMouse);
    heading(albumTitle_);
    albumDetails_ = label(albumPane);
    albumDetails_->setWordWrap(true);
    albumDetails_->setTextInteractionFlags(Qt::TextSelectableByMouse);
    notesButton_ = new QToolButton(albumPane);
    notesButton_->setToolButtonStyle(Qt::ToolButtonTextBesideIcon);
    albumLayout->addWidget(art_);
    albumLayout->addWidget(albumTitle_);
    albumLayout->addWidget(albumDetails_);
    nowPlaying_ = label(albumPane);
    nowPlaying_->setWordWrap(true);
    albumProgress_ = label(albumPane);
    albumLayout->addWidget(nowPlaying_);
    albumLayout->addWidget(albumProgress_);
    albumLayout->addWidget(notesButton_, 0, Qt::AlignLeft);
    albumLayout->addStretch();
    albumDock_ = pane(*docks_, QStringLiteral("album"), tr("Album"), albumPane);
    docks_->addDockWidgetTabToArea(albumDock_, trackDock_->dockAreaWidget());
    trackDock_->setAsCurrentTab();

    auto* lyricPane = new QWidget(docks_);
    lyricPane->setMinimumWidth(192);
    auto* lyricLayout = new QVBoxLayout(lyricPane);
    lyricLayout->setContentsMargins(12, 12, 12, 12);
    emptyLyrics_ = label(lyricPane, tr("No lyrics for this album"));
    emptyLyrics_->setWordWrap(true);
    emptyLyrics_->setAlignment(Qt::AlignTop | Qt::AlignLeft);
    timed_ = new QTextEdit(lyricPane);
    timed_->setObjectName(QStringLiteral("timedLyrics"));
    timed_->setAccessibleName(tr("Current lyric"));
    timed_->setFrameShape(QFrame::NoFrame);
    timed_->setReadOnly(true);
    heading(timed_);
    plain_ = new QPlainTextEdit(lyricPane);
    plain_->setAccessibleName(tr("Lyrics"));
    plain_->setReadOnly(true);
    plain_->setLineWrapMode(QPlainTextEdit::WidgetWidth);
    lyricLayout->addWidget(emptyLyrics_);
    lyricLayout->addWidget(timed_, 1);
    lyricLayout->addWidget(plain_, 1);
    lyricDock_ = pane(*docks_, QStringLiteral("lyrics"), tr("Lyrics"), lyricPane);
    docks_->addDockWidget(ads::BottomDockWidgetArea, lyricDock_, trackDock_->dockAreaWidget());
    titania::styleDockManager(*docks_);
    central->setDockAreaFlag(ads::CDockAreaWidget::HideSingleWidgetTitleBar, true);
    connect(lyricDock_, &ads::CDockWidget::viewToggled, this, [this](bool open) {
        if (isVisible() && layoutReady_ && !closing_ && !movingPanels_) model_.setLyricsVisible(open);
    });
}

QWidget* MainWindow::buildTransport(QWidget* parent)
{
    auto* bar = new QWidget(parent);
    auto* layout = new QHBoxLayout(bar);
    layout->setContentsMargins(12, 12, 12, 12);
    layout->setSpacing(8);
    layout->addWidget(commandButton(bar, open_, Qt::ToolButtonTextBesideIcon));
    layout->addWidget(commandButton(bar, viewTracks_, Qt::ToolButtonTextBesideIcon));
    layout->addSpacing(8);
    layout->addWidget(commandButton(bar, previous_));
    layout->addWidget(commandButton(bar, play_, Qt::ToolButtonTextBesideIcon));
    layout->addWidget(commandButton(bar, next_));
    layout->addSpacing(8);
    seek_ = new SeekSlider(bar);
    seek_->setObjectName(QStringLiteral("seek"));
    seek_->setAccessibleName(tr("Track position"));
    seek_->setTracking(false);
    time_ = label(bar);
    layout->addWidget(seek_, 1);
    layout->addWidget(time_);
    layout->addSpacing(8);
    layout->addWidget(commandButton(bar, mute_));
    volume_ = new QSlider(Qt::Horizontal, bar);
    volume_->setAccessibleName(tr("Volume"));
    volume_->setRange(0, 100);
    volume_->setSingleStep(5);
    volume_->setMaximumWidth(104);
    layout->addWidget(volume_);
    layout->addWidget(commandButton(bar, fullScreen_));

    connect(seek_, &QSlider::valueChanged, this, [this](int value) {
        seekGrace_.start();
        model_.seekWithinTrack(double(value) / seekUnits);
        QTimer::singleShot(300, this, &MainWindow::refreshPlayback);
    });
    connect(seek_, &QSlider::sliderMoved, this, [this](int value) {
        time_->setText(tr("%1 / %2").arg(clockText(model_.trackDuration() * value / seekUnits), clockText(model_.trackDuration())));
    });
    connect(volume_, &QSlider::valueChanged, this, [this](int value) { model_.setVolume(value); });
    return bar;
}

void MainWindow::buildMenus()
{
    auto* file = menuBar()->addMenu(tr("&File"));
    open_ = file->addAction(titania::fluentIcon(titania::glyph::open), tr("&Open…"));
    open_->setShortcut(QKeySequence::Open);
    connect(open_, &QAction::triggered, this, &MainWindow::openFile);
    recent_ = file->addMenu(tr("Open &recent"));
    connect(recent_, &QMenu::aboutToShow, this, [this] {
        model_.refreshRecent();
        refreshRecent();
    });
    closeAlbum_ = file->addAction(tr("&Close album"));
    closeAlbum_->setShortcut(QKeySequence::Close);
    connect(closeAlbum_, &QAction::triggered, &model_, &MainViewModel::closeAlbum);
    file->addSeparator();
    auto* settings = file->addAction(titania::fluentIcon(titania::glyph::settings), tr("&Settings"));
    settings->setShortcut(QKeySequence(Qt::CTRL | Qt::Key_Comma));
    connect(settings, &QAction::triggered, this, &MainWindow::showSettings);
    file->addSeparator();
    auto* exit = file->addAction(tr("E&xit"));
    exit->setShortcut(QKeySequence::Quit);
    connect(exit, &QAction::triggered, this, &QWidget::close);

    auto* view = menuBar()->addMenu(tr("&View"));
    viewTracks_ = trackDock_->toggleViewAction();
    viewTracks_->setIcon(titania::fluentIcon(0xe8fd));
    viewTracks_->setShortcut(QKeySequence(Qt::CTRL | Qt::Key_T));
    viewTracks_->setToolTip(tr("Show or hide tracks (Ctrl+T)"));
    view->addAction(viewTracks_);
    auto* panels = view->addAction(tr("Show or hide &panels"));
    panels->setShortcut(QKeySequence(Qt::CTRL | Qt::Key_1));
    connect(panels, &QAction::triggered, this, &MainWindow::togglePanels);
    view->addAction(albumDock_->toggleViewAction());
    view->addAction(lyricDock_->toggleViewAction());
    notes_ = view->addAction(titania::fluentIcon(titania::glyph::info), tr("Album &notes…"));
    notes_->setShortcut(QKeySequence(Qt::CTRL | Qt::Key_I));
    connect(notes_, &QAction::triggered, this, &MainWindow::showNotes);
    notesButton_->setDefaultAction(notes_);
    view->addSeparator();
    fullScreen_ = view->addAction(titania::fluentIcon(0xe740), tr("&Full screen"));
    fullScreen_->setToolTip(tr("Full screen (F11)"));
    fullScreen_->setShortcut(QKeySequence(Qt::Key_F11));
    connect(fullScreen_, &QAction::triggered, this, &MainWindow::toggleFullScreen);

    auto* playback = menuBar()->addMenu(tr("&Playback"));
    play_ = playback->addAction(tr("Play"));
    play_->setShortcut(QKeySequence(Qt::Key_Space));
    connect(play_, &QAction::triggered, &model_, &MainViewModel::togglePlay);
    previous_ = playback->addAction(titania::fluentIcon(actionPrevious), tr("Previous track"));
    previous_->setShortcut(QKeySequence(Qt::CTRL | Qt::Key_Left));
    previous_->setToolTip(tr("Previous track (Ctrl+Left)"));
    connect(previous_, &QAction::triggered, &model_, &MainViewModel::previous);
    next_ = playback->addAction(titania::fluentIcon(actionNext), tr("Next track"));
    next_->setShortcut(QKeySequence(Qt::CTRL | Qt::Key_Right));
    next_->setToolTip(tr("Next track (Ctrl+Right)"));
    connect(next_, &QAction::triggered, &model_, &MainViewModel::next);
    playback->addSeparator();
    back_ = playback->addAction(QString());
    back_->setShortcut(QKeySequence(Qt::CTRL | Qt::SHIFT | Qt::Key_Left));
    connect(back_, &QAction::triggered, this, [this] { model_.skip(-1); });
    forward_ = playback->addAction(QString());
    forward_->setShortcut(QKeySequence(Qt::CTRL | Qt::SHIFT | Qt::Key_Right));
    connect(forward_, &QAction::triggered, this, [this] { model_.skip(1); });
    playback->addSeparator();
    mute_ = playback->addAction(tr("Mute"));
    mute_->setCheckable(true);
    mute_->setShortcut(QKeySequence(Qt::CTRL | Qt::Key_M));
    connect(mute_, &QAction::triggered, &model_, &MainViewModel::toggleMute);
    volumeDown_ = playback->addAction(tr("Volume down"));
    volumeDown_->setShortcut(QKeySequence(Qt::CTRL | Qt::Key_Down));
    connect(volumeDown_, &QAction::triggered, this, [this] { model_.adjustVolume(-5); });
    volumeUp_ = playback->addAction(tr("Volume up"));
    volumeUp_->setShortcut(QKeySequence(Qt::CTRL | Qt::Key_Up));
    connect(volumeUp_, &QAction::triggered, this, [this] { model_.adjustVolume(5); });

    auto* help = menuBar()->addMenu(tr("&Help"));
    auto* shortcuts = help->addAction(tr("Keyboard shortcuts…"));
    shortcuts->setShortcut(QKeySequence(Qt::Key_F1));
    connect(shortcuts, &QAction::triggered, this, [this] {
        QDialog dialog(this);
        dialog.setWindowTitle(tr("Keyboard shortcuts"));
        auto* layout = new QVBoxLayout(&dialog);
        layout->setContentsMargins(24, 24, 24, 24);
        auto* list = new QFormLayout;
        for (const auto* menu : menuBar()->findChildren<QMenu*>(Qt::FindDirectChildrenOnly)) {
            for (const auto* action : menu->actions()) {
                if (!action->shortcut().isEmpty()) {
                    QString command = action->text();
                    command.remove(QLatin1Char('&'));
                    list->addRow(command, label(&dialog, action->shortcut().toString(QKeySequence::NativeText)));
                }
            }
        }
        layout->addLayout(list);
        auto* buttons = new QDialogButtonBox(QDialogButtonBox::Close, &dialog);
        connect(buttons, &QDialogButtonBox::rejected, &dialog, &QDialog::reject);
        layout->addWidget(buttons);
        dialog.exec();
    });
    help->addSeparator();
    auto* about = help->addAction(tr("&About Sophia"));
    connect(about, &QAction::triggered, this, [this] { titania::showAbout(this); });
    // Keep menu shortcuts reachable from the dock widgets.
    for (auto* menu : menuBar()->findChildren<QMenu*>(Qt::FindDirectChildrenOnly))
        addActions(menu->actions());
    applyPreferences();
}

void MainWindow::receiveLaunch(const QString& path)
{
    if (closing_) return;
    if (isMinimized()) setWindowState(windowState() & ~Qt::WindowMinimized);
    show();
    raise();
    activateWindow();
    model_.open(path);
}

void MainWindow::openFile()
{
    const auto path = QFileDialog::getOpenFileName(this, tr("Open Sophia album"), model_.preferences().lastFolder,
        tr("Sophia albums (*.sofi)"));
    if (!path.isEmpty()) model_.open(path);
}

void MainWindow::refreshRecent()
{
    recent_->clear();
    if (model_.recent().isEmpty()) {
        auto* empty = recent_->addAction(model_.recentLoading() ? tr("Loading…") : tr("No recent albums"));
        empty->setEnabled(false);
        return;
    }
    for (const auto& album : model_.recent()) {
        auto title = album.title;
        title.replace(QLatin1Char('&'), QStringLiteral("&&"));
        auto* action = recent_->addAction(title);
        action->setToolTip(album.path);
        action->setEnabled(album.exists);
        connect(action, &QAction::triggered, this, [this, path = album.path] { model_.open(path); });
    }
}

void MainWindow::refreshAlbum()
{
    const auto& album = model_.album();
    const auto title = album.title.isEmpty() ? QFileInfo(album.path).completeBaseName() : album.title;
    setWindowTitle(model_.playable() && !title.isEmpty() ? tr("%1 - Sophia").arg(title) : titania::identity().name);
    const QFileInfo file(album.path);
    albumTitle_->setText(title.isEmpty() ? tr("No album open") :
                         (title==file.fileName() ? file.completeBaseName() : title));
    nowPlaying_->clear();
    QStringList details;
    if (!album.artist.isEmpty()) details << album.artist;
    if (!album.date.isEmpty()) details << album.date;
    if (!album.genre.isEmpty()) details << album.genre;
    albumDetails_->setText(details.join(QLatin1Char('\n')));
    albumDetails_->setVisible(!details.isEmpty());
    emptyLyrics_->setText(album.path.isEmpty() ? tr("Open an album to see its lyrics") : tr("No lyrics for this album"));
    closeAlbum_->setEnabled(!album.path.isEmpty());
    seekGrace_.invalidate();
    selectedRow_ = -1;
    refreshFeedback();
}

void MainWindow::refreshPlayback()
{
    const auto& state = model_.playback();
    const bool active = model_.playable();
    const bool playing = state.state == MKA_PLAYING;
    const auto playText = playing ? tr("Pause") : tr("Play");
    if (play_->text() != playText || play_->icon().isNull()) {
        play_->setText(playText);
        play_->setIcon(titania::fluentIcon(playing ? actionPause : titania::glyph::play));
        play_->setToolTip(tr("%1 (Space)").arg(playText));
    }
    play_->setEnabled(active);
    previous_->setEnabled(active);
    next_->setEnabled(active);
    back_->setEnabled(active);
    forward_->setEnabled(active);
    seek_->setEnabled(active && model_.trackDuration() > 0);
    volume_->setEnabled(model_.ready());
    mute_->setEnabled(model_.ready());
    volumeUp_->setEnabled(model_.ready());
    volumeDown_->setEnabled(model_.ready());
    if (mute_->isChecked() != state.muted || mute_->icon().isNull()) {
        mute_->setChecked(state.muted);
        mute_->setText(state.muted ? tr("Unmute") : tr("Mute"));
        mute_->setIcon(titania::fluentIcon(state.muted ? actionMute : actionVolume));
        mute_->setToolTip(tr("%1 (Ctrl+M)").arg(mute_->text()));
    }
    const QSignalBlocker volumeSignal(volume_);
    if (!volume_->isSliderDown()) volume_->setValue(qRound(state.volume));

    if (selectedRow_ != state.chapter) {
        selectedRow_ = state.chapter;
        if (selectedRow_ >= 0 && selectedRow_ < model_.tracks()->rowCount()) {
            const auto index = model_.tracks()->index(selectedRow_, 1);
            nowPlaying_->setText(index.data().toString());
            tracks_->selectRow(selectedRow_);
            tracks_->scrollTo(index, QAbstractItemView::EnsureVisible);
        }
        refreshFeedback();
    }
    nowPlaying_->setVisible(active && model_.tracks()->rowCount()>1);
    const QString progress = active ? tr("Album   %1 / %2").arg(clockText(state.position),clockText(state.duration)) : QString();
    if (progress!=albumProgress_->text()) albumProgress_->setText(progress);
    albumProgress_->setVisible(active);
    if (!seek_->isSliderDown() && (!seekGrace_.isValid() || seekGrace_.elapsed() >= 250)) {
        const auto duration = model_.trackDuration();
        const auto position = model_.trackPosition();
        const QSignalBlocker positionSignal(seek_);
        seek_->setValue(duration > 0 ? qRound(seekUnits * position / duration) : 0);
        time_->setText(tr("%1 / %2").arg(clockText(position), clockText(duration)));
    }
}

void MainWindow::refreshExtras()
{
    const auto& cover = model_.cover();
    if (cover.isNull()) {
        art_->clear();
        art_->hide();
    } else {
        const auto pixels = qRound(224 * devicePixelRatioF());
        auto pixmap = QPixmap::fromImage(cover.scaled(pixels, pixels, Qt::KeepAspectRatio, Qt::SmoothTransformation));
        pixmap.setDevicePixelRatio(devicePixelRatioF());
        art_->setPixmap(pixmap);
        art_->setMinimumWidth(0);
        art_->setSizePolicy(QSizePolicy::Ignored, QSizePolicy::Fixed);
        art_->show();
    }
    const bool hasNotes = model_.playable() && !model_.notes().isEmpty();
    notes_->setEnabled(hasNotes);
    notesButton_->setVisible(hasNotes);
    refreshLyrics();
}

void MainWindow::refreshLyrics()
{
    const auto& lyric = model_.lyric();
    emptyLyrics_->setVisible(!lyric.available);
    timed_->setVisible(lyric.available && lyric.timed);
    plain_->setVisible(lyric.available && !lyric.timed);
    if (lyric.timed) {
        timed_->clear();
        auto cursor = timed_->textCursor();
        QTextBlockFormat line;
        line.setAlignment(Qt::AlignHCenter);
        cursor.setBlockFormat(line);
        for (const auto& run : lyric.runs) {
            QTextCharFormat format;
            if (run.highlighted) format.setForeground(timed_->palette().brush(QPalette::Link));
            cursor.insertText(run.text, format);
        }
    } else if (plain_->property("sourceLyrics").toString() != lyric.plain) {
        plain_->setProperty("sourceLyrics", lyric.plain);
        plain_->setPlainText(lyric.plain);
    }
}

void MainWindow::refreshFeedback()
{
    auto status = model_.status();
    if (model_.playable() && selectedRow_ >= 0) {
        const auto title = model_.tracks()->index(selectedRow_, 1).data().toString();
        status += tr("   ·   %1   %2").arg(selectedRow_+1).arg(title);
    } else if (model_.ready() && model_.album().path.isEmpty()) {
        status = tr("Ready");
    }
    if (status_->text() != status) status_->setText(status);
    format_->setText(model_.format());
    notice_->setText(model_.notice());
    notice_->setVisible(!model_.notice().isEmpty());
}

void MainWindow::applyPreferences()
{
    const auto seconds = model_.preferences().skipSeconds;
    back_->setText(tr("Back %n second(s)", nullptr, seconds));
    forward_->setText(tr("Forward %n second(s)", nullptr, seconds));
    if (layoutReady_ && model_.ready() && !docksRestored_) {
        lyricDock_->toggleView(model_.preferences().lyricsVisible);
        docksRestored_ = true;
    }
}

void MainWindow::showNotes()
{
    AlbumNotesDialog dialog(model_.notes(), this);
    dialog.exec();
}

void MainWindow::showSettings()
{
    if (!settings_) {
        settings_ = new titania::SettingsWindow(this);
        auto* form = new QFormLayout;
        form->setSpacing(8);
        auto* skip = new QComboBox(settings_);
        for (const auto seconds : MainViewModel::skipChoices) {
            skip->addItem(tr("%n second(s)", nullptr, seconds), seconds);
        }
        auto* skipLabel = label(settings_, tr("&Skip interval"));
        skipLabel->setBuddy(skip);
        form->addRow(skipLabel, skip);
        auto* exclusive = new QCheckBox(tr("WASAPI exclusive mode"), settings_);
        exclusive->setToolTip(tr("Bypass the Windows audio mixer on a supported audio device."));
        form->addRow(exclusive);
        settings_->addSection(tr("Playback"))->addLayout(form);
        const auto refresh = [this, skip, exclusive] {
            const QSignalBlocker skipSignal(skip);
            const QSignalBlocker exclusiveSignal(exclusive);
            skip->setCurrentIndex(skip->findData(model_.preferences().skipSeconds));
            exclusive->setChecked(model_.preferences().exclusive);
            skip->setEnabled(model_.ready());
            exclusive->setEnabled(model_.ready());
        };
        refresh();
        connect(&model_, &MainViewModel::preferencesChanged, settings_, refresh);
        connect(skip, &QComboBox::currentIndexChanged, settings_, [this, skip](int) {
            model_.setSkipSeconds(skip->currentData().toInt());
        });
        connect(exclusive, &QCheckBox::toggled, &model_, &MainViewModel::setExclusive);
    }
    settings_->present();
}

void MainWindow::refreshPicture()
{
    stage_->show(model_.picture());
}

void MainWindow::closePanels()
{
    movingPanels_ = true;
    closedPanels_.clear();
    for (auto* dock : {trackDock_, albumDock_, lyricDock_}) {
        if (!dock->isClosed() && !dock->isInFloatingContainer()) {
            closedPanels_ << dock;
            dock->toggleView(false);
        }
    }
    movingPanels_ = false;
}

void MainWindow::openPanels()
{
    movingPanels_ = true;
    for (auto* dock : std::exchange(closedPanels_, {})) dock->toggleView(true);
    movingPanels_ = false;
}

void MainWindow::togglePanels()
{
    if (trackDock_->isClosed() && albumDock_->isClosed() && lyricDock_->isClosed()) {
        if (closedPanels_.isEmpty()) closedPanels_ = {trackDock_, albumDock_, lyricDock_};
        openPanels();
    } else {
        closePanels();
    }
}

// Full screen, the picture has the whole screen and the controls lie over it while the pointer moves.
void MainWindow::toggleFullScreen()
{
    const bool enter = !isFullScreen();
    if (enter) {
        restoreMaximized_ = isMaximized();
        closePanels();
    }
    menuBar()->setVisible(!enter);
    statusBar()->setVisible(!enter);
    auto* layout = static_cast<QVBoxLayout*>(centralWidget()->layout());
    if (enter) {
        layout->removeWidget(transport_);
        transport_->setAttribute(Qt::WA_DontCreateNativeAncestors);
        transport_->setAttribute(Qt::WA_NativeWindow);
        showFullScreen();
        showTransport();
    } else {
        pointerRest_.stop();
        stage_->unsetCursor();
        layout->addWidget(transport_);
        transport_->show();
        if (restoreMaximized_) showMaximized();
        else showNormal();
        openPanels();
    }
    fullScreen_->setText(enter ? tr("Exit full screen") : tr("&Full screen"));
    fullScreen_->setToolTip(enter ? tr("Exit full screen (F11)") : tr("Full screen (F11)"));
}

void MainWindow::placeTransport()
{
    if (!transport_ || !isFullScreen()) return;
    const auto area = centralWidget()->rect();
    const int height = transport_->sizeHint().height();
    transport_->setGeometry(0, area.height() - height, area.width(), height);
}

void MainWindow::showTransport()
{
    placeTransport();
    stage_->unsetCursor();
    transport_->show();
    transport_->raise();
    pointerRest_.start();
}

bool MainWindow::eventFilter(QObject* object, QEvent* event)
{
    if (event->type() == QEvent::MouseMove && isFullScreen() && object->isWidgetType()
        && static_cast<QWidget*>(object)->window() == this) {
        // Windows also reports a move when something appears under a pointer at rest.
        const auto at = static_cast<QMouseEvent*>(event)->globalPosition().toPoint();
        if (at != pointer_) {
            pointer_ = at;
            showTransport();
        }
    } else if (event->type() == QEvent::MouseButtonDblClick && (object == stage_ || object->parent() == stage_)) {
        toggleFullScreen();
        return true;
    }
    return QMainWindow::eventFilter(object, event);
}

void MainWindow::resizeEvent(QResizeEvent* event)
{
    QMainWindow::resizeEvent(event);
    placeTransport();
}

void MainWindow::restoreSavedLayout()
{
    if (!persistent_) {
        layoutReady_ = true;
        return;
    }
    auto* load = new QFutureWatcher<QVariantMap>(this);
    connect(load, &QFutureWatcher<QVariantMap>::finished, this, [this, load] {
        load->deleteLater();
        if (closing_) return;
        const auto saved = load->future().takeResult();
        const auto geometry = saved.value(QStringLiteral("window/geometry")).toByteArray();
        if (!geometry.isEmpty()) restoreGeometry(geometry);
        const auto docks = saved.value(QStringLiteral("window/panels")).toByteArray();
        docksRestored_ = !docks.isEmpty() && docks_->restoreState(docks);
        layoutReady_ = true;
        docks_->centralWidget()->dockAreaWidget()->setDockAreaFlag(ads::CDockAreaWidget::HideSingleWidgetTitleBar, true);
        applyPreferences();
    });
    load->setFuture(titania::readSettings({
        {QStringLiteral("window/geometry"), QByteArray()},
        {QStringLiteral("window/panels"), QByteArray()},
    }));
}

void MainWindow::saveLayout()
{
    if (!persistent_) return;
    auto values = model_.settingsValues();
    if (layoutReady_) {
        if (isFullScreen()) toggleFullScreen();
        values.insert(QStringLiteral("window/geometry"), saveGeometry());
        values.insert(QStringLiteral("window/panels"), docks_->saveState());
    }
    layoutSaving_ = true;
    auto* save = new QFutureWatcher<QSettings::Status>(this);
    connect(save, &QFutureWatcher<QSettings::Status>::finished, this, [this, save] {
        const auto result = save->future().takeResult();
        save->deleteLater();
        if (result != QSettings::NoError) {
            QMessageBox::warning(this, tr("Settings could not be saved"),
                tr("Sophia could not save its settings."));
        }
        layoutSaving_ = false;
        finishClosing();
    });
    save->setFuture(titania::writeSettings(std::move(values)));
}

void MainWindow::finishClosing()
{
    if (stopped_ && !layoutSaving_) {
        QMetaObject::invokeMethod(this, &QWidget::close, Qt::QueuedConnection);
    }
}

void MainWindow::closeEvent(QCloseEvent* event)
{
    if (stopped_ && !layoutSaving_) {
        QMainWindow::closeEvent(event);
        return;
    }
    event->ignore();
    if (closing_) return;
    closing_ = true;
    saveLayout();
    if (settings_) settings_->close();
    menuBar()->setEnabled(false);
    centralWidget()->setEnabled(false);
    status_->setText(tr("Saving playback position…"));
    model_.stop();
}


void MainWindow::dragEnterEvent(QDragEnterEvent* event)
{
    const auto urls = event->mimeData()->urls();
    if (urls.size() == 1 && urls.front().isLocalFile() && MainViewModel::acceptsAlbum(urls.front().toLocalFile())) event->acceptProposedAction();
}

void MainWindow::dropEvent(QDropEvent* event)
{
    const auto urls = event->mimeData()->urls();
    if (urls.size() == 1 && urls.front().isLocalFile() && MainViewModel::acceptsAlbum(urls.front().toLocalFile())) {
        model_.open(urls.front().toLocalFile());
        event->acceptProposedAction();
    }
}

void MainWindow::changeEvent(QEvent* event)
{
    QMainWindow::changeEvent(event);
    if (event->type() == QEvent::PaletteChange && timed_) refreshLyrics();
    if (event->type() == QEvent::WindowStateChange) model_.setPictureHidden(isMinimized());
}

bool MainWindow::smokeTest()
{
    viewTracks_->trigger();
    const bool tracksClosed = trackDock_->isClosed();
    viewTracks_->trigger();
    toggleFullScreen();
    const bool alone = menuBar()->isHidden() && statusBar()->isHidden() && trackDock_->isClosed() && !transport_->isHidden();
    toggleFullScreen();
    const bool back = !menuBar()->isHidden() && !statusBar()->isHidden() && !transport_->isHidden();
    togglePanels();
    const bool panelsClosed = trackDock_->isClosed() && albumDock_->isClosed();
    togglePanels();
    showSettings();
    const bool settingsShown = settings_ && settings_->isVisible() && settings_->windowTitle() == tr("Settings - Sophia");
    settings_->close();
    return tracksClosed && alone && back && panelsClosed && !trackDock_->isClosed() && !albumDock_->isClosed()
        && settingsShown && model_.ready() && model_.picture() == Picture::NoAlbum && !stage_->showsPicture()
        && !stage_->message().isEmpty() && tracks_->model() == model_.tracks()
        && play_->shortcut() == QKeySequence(Qt::Key_Space);
}

}
