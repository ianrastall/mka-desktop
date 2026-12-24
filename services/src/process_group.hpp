#pragma once

#include <QProcess>

#include <memory>

namespace mkaplayer::services {

// Puts a process and everything it starts in one Windows job without a console window.
// All of them end together, also when this app ends.
class ProcessGroup {
public:
    explicit ProcessGroup(QProcess& process);
    ~ProcessGroup();
    ProcessGroup(const ProcessGroup&) = delete;
    ProcessGroup& operator=(const ProcessGroup&) = delete;

    void stop();

private:
    struct State;
    std::unique_ptr<State> state_;
};

}
