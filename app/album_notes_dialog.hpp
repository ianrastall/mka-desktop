#pragma once

#include <QDialog>
#include <QList>
#include <QPair>
#include <QString>

namespace sophia::ui {

class AlbumNotesDialog final : public QDialog {
    Q_OBJECT

public:
    AlbumNotesDialog(const QList<QPair<QString, QString>>& notes, QWidget* parent = nullptr);
};

}
