// Talks to the player as the canvas program does, without drawing. Everything it is told goes to a log.
//   fake_canvas --wid WINDOW ... -- --log FILE
// The folder in "song FOLDER" decides what it does: one ending in bad, crash or hang does that,
// slow takes over a second and says that it is at work, and silent takes as long and says nothing.

#include <condition_variable>
#include <cstdio>
#include <deque>
#include <fstream>
#include <iostream>
#include <mutex>
#include <string>
#include <thread>

#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>

int main(int argc, char* argv[])
{
    std::ofstream log;
    for (int i = 1; i + 1 < argc; ++i) {
        if (std::string(argv[i]) == "--log") {
            log.open(argv[i + 1], std::ios::app);
        }
    }
    std::setvbuf(stdout, nullptr, _IONBF, 0);
    const HWND window = CreateWindowExW(0, L"STATIC", L"", WS_POPUP, 0, 0, 64, 64, nullptr, nullptr, nullptr, nullptr);
    std::printf("open %lld\n", reinterpret_cast<long long>(window));
    std::mutex lock;
    std::deque<std::string> waiting;
    std::jthread reader([&] {
        for (std::string command; std::getline(std::cin, command, '|');) {
            const std::scoped_lock guard(lock);
            waiting.push_back(command);
        }
        const std::scoped_lock guard(lock);
        waiting.emplace_back("quit");
    });
    reader.detach();
    ULONGLONG hang = 0;
    for (;;) {
        if (hang && GetTickCount64() > hang) {
            Sleep(60000);
        }
        for (MSG message; PeekMessageW(&message, nullptr, 0, 0, PM_REMOVE);) {
            DispatchMessageW(&message);
        }
        std::string command;
        {
            const std::scoped_lock guard(lock);
            if (!waiting.empty()) {
                command = waiting.front();
                waiting.pop_front();
            }
        }
        if (command.empty()) {
            Sleep(5);
            continue;
        }
        log << command << std::endl;
        if (command == "quit") {
            log.flush();
            ExitProcess(0);
        }
        if (command == "next crash") {
            ExitProcess(3);
        }
        if (command.starts_with("song ")) {
            if (command.ends_with("crash")) {
                ExitProcess(3);
            }
            if (command.ends_with("bad")) {
                std::puts("error Not a map");
                continue;
            }
            for (int i = 0; i < 12 && (command.ends_with("slow") || command.ends_with("silent")); ++i) {
                Sleep(100);
                if (command.ends_with("slow")) {
                    std::puts("working");
                }
            }
            std::puts("ready 1\nshown");
            if (command.ends_with("hang")) {
                hang = GetTickCount64() + 500; // Once the player has taken in the window.
            }
        }
    }
}
