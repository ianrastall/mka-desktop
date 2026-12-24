#include "album_notes_dialog.hpp"

#include <catch2/catch_session.hpp>
#include <catch2/catch_test_macros.hpp>

#include <QApplication>
#include <QElapsedTimer>
#include <QEventLoop>
#include <QPlainTextEdit>
#include <QTabWidget>
#include <QTimer>

using mkaplayer::ui::AlbumNotesDialog;

namespace {

bool waitForText(QPlainTextEdit& editor, qsizetype length)
{
    const auto complete = [&] { return editor.document()->characterCount() == length + 1; };
    if (complete()) return true;

    QEventLoop wait;
    QObject::connect(editor.document(), &QTextDocument::contentsChanged, &wait, [&] {
        if (complete()) wait.quit();
    });
    QTimer::singleShot(15000, &wait, &QEventLoop::quit);
    wait.exec();
    return complete();
}

}

TEST_CASE("Album notes load the visible page in batches")
{
    const QString first = QString(8191, QLatin1Char('x')) + QStringLiteral("\U0001F3B5\r\nLast line");
    const QString second = QStringLiteral("Recorded at the Palladium. Test note.\n").repeated(56000);

    QElapsedTimer elapsed;
    elapsed.start();
    QPlainTextEdit eagerFirst;
    QPlainTextEdit eagerSecond;
    eagerFirst.setPlainText(first);
    eagerSecond.setPlainText(second);
    INFO("Eager document construction took " << elapsed.elapsed() << " ms");

    elapsed.restart();
    AlbumNotesDialog dialog({
        {QStringLiteral("First"), first},
        {QStringLiteral("Second"), second},
    });
    dialog.show();
    INFO("Lazy dialog open took " << elapsed.elapsed() << " ms");

    auto* tabs = dialog.findChild<QTabWidget*>();
    REQUIRE(tabs);
    REQUIRE(tabs->count() == 2);
    auto* firstPage = qobject_cast<QPlainTextEdit*>(tabs->widget(0));
    auto* secondPage = qobject_cast<QPlainTextEdit*>(tabs->widget(1));
    REQUIRE(firstPage);
    REQUIRE(secondPage);
    CHECK(firstPage->document()->isEmpty());
    CHECK(secondPage->document()->isEmpty());

    const auto normalizedFirst = eagerFirst.toPlainText();
    REQUIRE(waitForText(*firstPage, normalizedFirst.size()));
    CHECK(firstPage->toPlainText() == normalizedFirst);
    CHECK(secondPage->document()->isEmpty());

    tabs->setCurrentIndex(1);
    CHECK(secondPage->document()->isEmpty());
    REQUIRE(waitForText(*secondPage, second.size()));
    CHECK(secondPage->toPlainText() == second);
}

int main(int argc, char* argv[])
{
    QApplication app(argc, argv);
    return Catch::Session().run(argc, argv);
}
