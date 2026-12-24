// How far the player's picture is from its sound, both as they leave the computer.
//
//   live_sync PROCESS_ID SECONDS
//
// The player must be playing a click every half second, with a canvas started with --patch, whose corner
// turns white and black every half second. The clicks are taken from what Windows sends to the speakers
// for this one program, however quiet it is, and the corner from the screen.

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <thread>
#include <vector>

#define NOMINMAX
#include <windows.h>

#include <audioclient.h>
#include <audioclientactivationparams.h>
#include <mmdeviceapi.h>
#include <wrl/client.h>
#include <wrl/implements.h>

using namespace Microsoft::WRL;

namespace {

double now()
{
    LARGE_INTEGER c;
    LARGE_INTEGER f;
    QueryPerformanceCounter(&c);
    QueryPerformanceFrequency(&f);
    return double(c.QuadPart) / double(f.QuadPart);
}

struct Look {
    DWORD process;
    HWND canvas = nullptr;
};

BOOL CALLBACK inside(HWND window, LPARAM at)
{
    auto& look = *reinterpret_cast<Look*>(at);
    DWORD process = 0;
    GetWindowThreadProcessId(window, &process);
    if (process != look.process && IsWindowVisible(window)) {
        look.canvas = window;
    }
    return !look.canvas;
}

BOOL CALLBACK tops(HWND window, LPARAM at)
{
    DWORD process = 0;
    GetWindowThreadProcessId(window, &process);
    if (process == reinterpret_cast<Look*>(at)->process) {
        EnumChildWindows(window, inside, at);
    }
    return !reinterpret_cast<Look*>(at)->canvas;
}

class Activated final : public RuntimeClass<RuntimeClassFlags<ClassicCom>, FtmBase, IActivateAudioInterfaceCompletionHandler> {
public:
    HANDLE done = CreateEventW(nullptr, FALSE, FALSE, nullptr);
    STDMETHOD(ActivateCompleted)(IActivateAudioInterfaceAsyncOperation*) override
    {
        SetEvent(done);
        return S_OK;
    }
};

// The sound of one program alone.
ComPtr<IAudioClient> listenTo(DWORD process)
{
    AUDIOCLIENT_ACTIVATION_PARAMS what {};
    what.ActivationType = AUDIOCLIENT_ACTIVATION_TYPE_PROCESS_LOOPBACK;
    what.ProcessLoopbackParams.TargetProcessId = process;
    what.ProcessLoopbackParams.ProcessLoopbackMode = PROCESS_LOOPBACK_MODE_INCLUDE_TARGET_PROCESS_TREE;
    PROPVARIANT with {};
    with.vt = VT_BLOB;
    with.blob.cbSize = sizeof(what);
    with.blob.pBlobData = reinterpret_cast<BYTE*>(&what);
    const auto handler = Make<Activated>();
    ComPtr<IActivateAudioInterfaceAsyncOperation> operation;
    ComPtr<IUnknown> found;
    ComPtr<IAudioClient> client;
    HRESULT result = E_FAIL;
    if (SUCCEEDED(ActivateAudioInterfaceAsync(VIRTUAL_AUDIO_DEVICE_PROCESS_LOOPBACK, __uuidof(IAudioClient), &with, handler.Get(), &operation))
        && WaitForSingleObject(handler->done, 5000) == WAIT_OBJECT_0 && SUCCEEDED(operation->GetActivateResult(&result, &found)) && SUCCEEDED(result)) {
        found.As(&client);
    }
    return client;
}

std::vector<double> clicks(DWORD process, double until)
{
    std::vector<double> heard;
    CoInitializeEx(nullptr, COINIT_MULTITHREADED);
    WAVEFORMATEX format { WAVE_FORMAT_IEEE_FLOAT, 2, 48000, 48000 * 8, 8, 32, 0 };
    const auto client = listenTo(process);
    ComPtr<IAudioCaptureClient> capture;
    if (!client || FAILED(client->Initialize(AUDCLNT_SHAREMODE_SHARED, AUDCLNT_STREAMFLAGS_LOOPBACK, 2000000, 0, &format, nullptr))
        || FAILED(client->GetService(IID_PPV_ARGS(&capture))) || FAILED(client->Start())) {
        std::puts("The sound could not be recorded.");
        return heard;
    }
    double last = 0;
    while (now() < until) {
        Sleep(5);
        BYTE* data = nullptr;
        UINT32 frames = 0;
        DWORD flags = 0;
        UINT64 when = 0;
        while (capture->GetBuffer(&data, &frames, &flags, nullptr, &when) == S_OK) {
            const auto* samples = reinterpret_cast<const float*>(data);
            for (UINT32 i = 0; !(flags & AUDCLNT_BUFFERFLAGS_SILENT) && i < frames; ++i) {
                const double at = double(when) / 1e7 + double(i) / format.nSamplesPerSec;
                if (std::abs(samples[size_t(i) * format.nChannels]) > 2e-4F && at > last + 0.3) {
                    heard.push_back(at);
                    last = at;
                }
            }
            capture->ReleaseBuffer(frames);
        }
    }
    client->Stop();
    return heard;
}

}

int main(int argc, char* argv[])
{
    SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2);
    if (argc < 3) {
        return 2;
    }
    Look look { DWORD(std::atoi(argv[1])) };
    EnumWindows(tops, reinterpret_cast<LPARAM>(&look));
    if (!look.canvas) {
        std::puts("No canvas in that player.");
        return 1;
    }
    // Over the other windows, to be seen, but without taking the keyboard from anyone.
    const HWND player = GetAncestor(look.canvas, GA_ROOT);
    SetWindowPos(player, HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
    Sleep(300);
    const double until = now() + std::atof(argv[2]);
    std::vector<double> heard;
    std::jthread ear([&] { heard = clicks(look.process, until); });
    std::vector<double> seen;
    int covered = 0;
    POINT p { 20, 20 };
    ClientToScreen(look.canvas, &p);
    const HDC screen = GetDC(nullptr);
    int before = -1;
    while (now() < until) {
        covered += GetAncestor(WindowFromPoint(p), GA_ROOT) != GetAncestor(look.canvas, GA_ROOT);
        const int white = GetGValue(GetPixel(screen, p.x, p.y)) > 128;
        if (before >= 0 && white != before) {
            seen.push_back(now());
        }
        before = white;
    }
    ReleaseDC(nullptr, screen);
    SetWindowPos(player, HWND_NOTOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
    ear.join();
    std::vector<double> late;
    for (const double s : seen) {
        const auto closest = std::ranges::min_element(heard, {}, [&](double h) { return std::abs(h - s); });
        if (closest != heard.end() && std::abs(*closest - s) < 0.25) {
            late.push_back((s - *closest) * 1000);
        }
    }
    std::printf("%zu clicks heard, %zu changes seen%s\n", heard.size(), seen.size(), covered ? ", and something lay over the canvas" : "");
    if (late.size() < 5) {
        return 1;
    }
    std::ranges::sort(late);
    std::printf("Picture after sound: middle %.1f ms, least %.1f, most %.1f (%zu)\n", late[late.size() / 2], late.front(), late.back(), late.size());
    return 0;
}
