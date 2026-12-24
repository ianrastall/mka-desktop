#include "process_group.hpp"

#include <vector>

#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>

namespace mkaplayer::services {

struct ProcessGroup::State {
    HANDLE job = nullptr;
    std::vector<std::byte> storage;
    LPPROC_THREAD_ATTRIBUTE_LIST attributes = nullptr;
    STARTUPINFOEXW startup{};
};

ProcessGroup::ProcessGroup(QProcess& process)
    : state_(std::make_unique<State>())
{
    State& s = *state_;
    s.job = CreateJobObjectW(nullptr, nullptr);
    JOBOBJECT_EXTENDED_LIMIT_INFORMATION limits{};
    limits.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
    SIZE_T size = 0;
    InitializeProcThreadAttributeList(nullptr, 1, 0, &size);
    s.storage.resize(size);
    auto* list = reinterpret_cast<LPPROC_THREAD_ATTRIBUTE_LIST>(s.storage.data());
    if (s.job && SetInformationJobObject(s.job, JobObjectExtendedLimitInformation, &limits, sizeof(limits))
        && InitializeProcThreadAttributeList(list, 1, 0, &size)) {
        s.attributes = list;
        if (!UpdateProcThreadAttribute(list, 0, PROC_THREAD_ATTRIBUTE_JOB_LIST, &s.job, sizeof(s.job), nullptr, nullptr)) {
            DeleteProcThreadAttributeList(list);
            s.attributes = nullptr;
        }
    }
    process.setCreateProcessArgumentsModifier([this](QProcess::CreateProcessArguments* args) {
        State& state = *state_;
        args->flags |= CREATE_NO_WINDOW;
        if (state.attributes) {
            state.startup.StartupInfo = *args->startupInfo;
            state.startup.StartupInfo.cb = sizeof(state.startup);
            state.startup.lpAttributeList = state.attributes;
            args->startupInfo = &state.startup.StartupInfo;
            args->flags |= EXTENDED_STARTUPINFO_PRESENT;
        }
    });
}

ProcessGroup::~ProcessGroup()
{
    if (state_->attributes) {
        DeleteProcThreadAttributeList(state_->attributes);
    }
    if (state_->job) {
        CloseHandle(state_->job);
    }
}

void ProcessGroup::stop()
{
    if (state_->job) {
        TerminateJobObject(state_->job, 1);
    }
}

}
