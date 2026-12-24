#include "album_notes_dialog.hpp"

#include <QDialogButtonBox>
#include <QFontDatabase>
#include <QPlainTextEdit>
#include <QShowEvent>
#include <QTabWidget>
#include <QTextCursor>
#include <QTimer>
#include <QVBoxLayout>

#include <algorithm>
#include <utility>

namespace mkaplayer::ui {
namespace {

class NoteText final : public QPlainTextEdit {
public:
    NoteText(QString text, QWidget* parent) : QPlainTextEdit(parent), text_(std::move(text))
    {
        setReadOnly(true);
        setUndoRedoEnabled(false);
        setFont(QFontDatabase::systemFont(QFontDatabase::FixedFont));
        loading_.setSingleShot(true);
        connect(&loading_, &QTimer::timeout, this, &NoteText::showNextPart);
    }

protected:
    void showEvent(QShowEvent* event) override
    {
        QPlainTextEdit::showEvent(event);
        if (offset_ < text_.size()) loading_.start(0);
    }

private:
    void showNextPart()
    {
        if (!isVisible() || offset_ >= text_.size()) return;

        constexpr qsizetype chunkSize = 8192;
        auto end = std::min(offset_ + chunkSize, text_.size());
        if (end < text_.size() && (text_[end - 1].isHighSurrogate()
            || (text_[end - 1] == QLatin1Char('\r') && text_[end] == QLatin1Char('\n')))) {
            --end;
        }
        QTextCursor cursor(document());
        cursor.movePosition(QTextCursor::End);
        cursor.insertText(text_.mid(offset_, end - offset_));
        offset_ = end;
        if (offset_ < text_.size()) loading_.start(0);
        else text_.clear();
    }

    QString text_;
    qsizetype offset_ = 0;
    QTimer loading_;
};

}

AlbumNotesDialog::AlbumNotesDialog(const QList<QPair<QString, QString>>& notes, QWidget* parent)
    : QDialog(parent)
{
    setWindowTitle(tr("Album notes"));
    resize(760, 560);
    auto* layout = new QVBoxLayout(this);
    layout->setContentsMargins(24, 24, 24, 24);
    auto* tabs = new QTabWidget(this);
    for (const auto& [name, text] : notes) {
        tabs->addTab(new NoteText(text, tabs), name);
    }
    layout->addWidget(tabs, 1);
    auto* buttons = new QDialogButtonBox(QDialogButtonBox::Close, this);
    connect(buttons, &QDialogButtonBox::rejected, this, &QDialog::reject);
    layout->addWidget(buttons);
}

}
