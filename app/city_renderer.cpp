#include "city_renderer.hpp"

#define NOMINMAX
#define WIN32_LEAN_AND_MEAN
#include <d3d11.h>
#include <wrl/client.h>

#include <cmath>

#include "city_vs.h"
#include "city_ps.h"

using Microsoft::WRL::ComPtr;

namespace mkaplayer::ui {

namespace {
struct Scene {
    float travel, aspect, wireframe, bearing;
    float height, turn, lens, wash;
    float markCount, columns, stepSize, phase;
    std::array<float,28> marks;
    std::array<std::array<float,4>,5> cues;
};
static_assert(sizeof(Scene) == 240);
}

struct CityRenderer::Backend {
    ComPtr<ID3D11Device> device;
    ComPtr<ID3D11DeviceContext> ctx;
    ComPtr<IDXGISwapChain> chain;
    ComPtr<ID3D11VertexShader> vertex;
    ComPtr<ID3D11PixelShader> pixel;
    ComPtr<ID3D11Buffer> constants;
    ComPtr<ID3D11RasterizerState> raster;
    ComPtr<ID3D11Texture2D> output;
    ComPtr<ID3D11RenderTargetView> color;
    ComPtr<ID3D11DepthStencilView> depth;
    QSize size;
    Scene scene{};

    bool resize(QSize pixels)
    {
        if (size == pixels) return true;
        size = {};
        ctx->OMSetRenderTargets(0, nullptr, nullptr);
        color.Reset();
        output.Reset();
        depth.Reset();
        D3D11_TEXTURE2D_DESC desc{};
        desc.Width = pixels.width();
        desc.Height = pixels.height();
        desc.ArraySize = desc.MipLevels = desc.SampleDesc.Count = 1;
        desc.Format = DXGI_FORMAT_B8G8R8A8_UNORM;
        desc.BindFlags = D3D11_BIND_RENDER_TARGET;
        if (chain) {
            if (FAILED(chain->ResizeBuffers(0, desc.Width, desc.Height, desc.Format, 0))
                || FAILED(chain->GetBuffer(0, IID_PPV_ARGS(&output)))) return false;
        } else if (FAILED(device->CreateTexture2D(&desc, nullptr, &output))) return false;
        if (FAILED(device->CreateRenderTargetView(output.Get(), nullptr, &color))) return false;
        desc.Format = DXGI_FORMAT_D32_FLOAT;
        desc.BindFlags = D3D11_BIND_DEPTH_STENCIL;
        ComPtr<ID3D11Texture2D> buffer;
        if (FAILED(device->CreateTexture2D(&desc, nullptr, &buffer))
            || FAILED(device->CreateDepthStencilView(buffer.Get(), nullptr, &depth))) return false;
        D3D11_VIEWPORT viewport{0, 0, float(desc.Width), float(desc.Height), 0, 1};
        ctx->RSSetViewports(1, &viewport);
        size = pixels;
        return true;
    }

    void tunnel(double metres)
    {
        // Anchor rings in world space. Only the fraction of one ring moves
        // each frame. Wrap the shared phase before converting to float.
        constexpr int columns=128, rings=192, step=64;
        const double z=std::fmod(metres,CityFrame::period);
        scene.travel=float(std::fmod(z,step));
        scene.columns=columns;
        scene.stepSize=step;
        scene.phase=float((z-scene.travel)/CityFrame::period);
        ctx->UpdateSubresource(constants.Get(),0,nullptr,&scene,0,0);
        ctx->Draw(columns*rings*6,0);
    }
};

CityRenderer::CityRenderer() : gpu_(std::make_unique<Backend>()) {}
CityRenderer::~CityRenderer() = default;

bool CityRenderer::initialize(void* window)
{
    auto& g = *gpu_;
    DXGI_SWAP_CHAIN_DESC swap{};
    swap.BufferDesc.Format = DXGI_FORMAT_B8G8R8A8_UNORM;
    swap.SampleDesc.Count = 1;
    swap.BufferUsage = DXGI_USAGE_RENDER_TARGET_OUTPUT;
    swap.BufferCount = 2;
    swap.OutputWindow = static_cast<HWND>(window);
    swap.Windowed = TRUE;
    swap.SwapEffect = DXGI_SWAP_EFFECT_FLIP_SEQUENTIAL;
    const D3D_FEATURE_LEVEL level = D3D_FEATURE_LEVEL_11_0;
    for (auto type : {D3D_DRIVER_TYPE_HARDWARE, D3D_DRIVER_TYPE_WARP}) {
        if (SUCCEEDED(D3D11CreateDeviceAndSwapChain(nullptr, type, nullptr, 0, &level, 1,
                D3D11_SDK_VERSION, window ? &swap : nullptr, window ? g.chain.GetAddressOf() : nullptr,
                &g.device, nullptr, &g.ctx))) break;
    }
    if (!g.device) return false;
    if (g.chain) {
        ComPtr<IDXGIFactory> factory;
        if (SUCCEEDED(g.chain->GetParent(IID_PPV_ARGS(&factory))))
            factory->MakeWindowAssociation(swap.OutputWindow, DXGI_MWA_NO_ALT_ENTER);
    }
    D3D11_BUFFER_DESC buffer{};
    buffer.ByteWidth = sizeof(Scene);
    buffer.BindFlags = D3D11_BIND_CONSTANT_BUFFER;
    D3D11_RASTERIZER_DESC raster{};
    raster.FillMode = D3D11_FILL_SOLID;
    raster.CullMode = D3D11_CULL_NONE;
    raster.DepthClipEnable = TRUE;
    if (FAILED(g.device->CreateVertexShader(city_vs, sizeof(city_vs), nullptr, &g.vertex))
        || FAILED(g.device->CreatePixelShader(city_ps, sizeof(city_ps), nullptr, &g.pixel))
        || FAILED(g.device->CreateBuffer(&buffer, nullptr, &g.constants))
        || FAILED(g.device->CreateRasterizerState(&raster, &g.raster))) return false;
    g.ctx->RSSetState(g.raster.Get());
    g.ctx->IASetPrimitiveTopology(D3D11_PRIMITIVE_TOPOLOGY_TRIANGLELIST);
    g.ctx->VSSetShader(g.vertex.Get(), nullptr, 0);
    g.ctx->PSSetShader(g.pixel.Get(), nullptr, 0);
    g.ctx->VSSetConstantBuffers(0, 1, g.constants.GetAddressOf());
    g.ctx->PSSetConstantBuffers(0, 1, g.constants.GetAddressOf());
    return true;
}

bool CityRenderer::draw(QSize pixels, const CityFrame& frame)
{
    auto& g = *gpu_;
    if (pixels.isEmpty() || !g.resize(pixels)) return false;
    g.ctx->OMSetRenderTargets(1, g.color.GetAddressOf(), g.depth.Get());
    const float dark[]{.012f, .018f, .056f, 1};
    g.ctx->ClearRenderTargetView(g.color.Get(), dark);
    g.ctx->ClearDepthStencilView(g.depth.Get(), D3D11_CLEAR_DEPTH, 1, 0);
    g.scene.aspect = float(pixels.width())/pixels.height();
    g.scene.wireframe = frame.wireframe ? 1.f : 0.f;
    g.scene.wash = frame.light;
    g.scene.bearing = frame.camera.offset();
    g.scene.height = frame.camera.height();
    g.scene.turn = frame.camera.turn();
    g.scene.lens = frame.camera.lens();
    g.scene.cues = frame.cues;
    g.scene.marks = frame.marks;
    g.scene.markCount = float(frame.markCount);
    if (frame.spacing>0) {
        // Constant-tempo reference grid for deterministic offscreen renders.
        int n=0;
        for (int i=0;i<28;++i) {
            float value=float(312.+(i-frame.phase)*frame.spacing);
            if (value<120) continue;
            if (value>3100) break;
            g.scene.marks[n++]=i%4==0 ? -value : value;
        }
        g.scene.markCount=float(n);
    }
    g.tunnel(frame.metres);
    if (!g.chain) return true;
    const HRESULT result = g.chain->Present(0, DXGI_PRESENT_DO_NOT_WAIT);
    return SUCCEEDED(result) || result == DXGI_ERROR_WAS_STILL_DRAWING;
}

QImage CityRenderer::readback() const
{
    auto& g = *gpu_;
    D3D11_TEXTURE2D_DESC desc{};
    g.output->GetDesc(&desc);
    desc.Usage = D3D11_USAGE_STAGING;
    desc.BindFlags = 0;
    desc.CPUAccessFlags = D3D11_CPU_ACCESS_READ;
    ComPtr<ID3D11Texture2D> copy;
    if (FAILED(g.device->CreateTexture2D(&desc, nullptr, &copy))) return {};
    g.ctx->CopyResource(copy.Get(), g.output.Get());
    D3D11_MAPPED_SUBRESOURCE map{};
    if (FAILED(g.ctx->Map(copy.Get(), 0, D3D11_MAP_READ, 0, &map))) return {};
    QImage image(static_cast<uchar*>(map.pData), g.size.width(), g.size.height(),
                 map.RowPitch, QImage::Format_RGB32);
    auto result = image.copy();
    g.ctx->Unmap(copy.Get(), 0);
    return result;
}

// Only used by the offscreen benchmark. Timestamp a continuous batch on the
// GPU itself, keeping presentation and readback outside the timed interval.
std::vector<double> CityRenderer::gpuMilliseconds(QSize size, std::span<const CityFrame> frames)
{
    auto& g = *gpu_;
    ComPtr<ID3D11Query> interval;
    D3D11_QUERY_DESC desc{D3D11_QUERY_TIMESTAMP_DISJOINT, 0};
    if (FAILED(g.device->CreateQuery(&desc, &interval))) return {};
    desc.Query = D3D11_QUERY_TIMESTAMP;
    std::vector<ComPtr<ID3D11Query>> marks(frames.size()+1);
    for (auto& mark : marks)
        if (FAILED(g.device->CreateQuery(&desc, &mark))) return {};

    g.ctx->Begin(interval.Get());
    g.ctx->End(marks.front().Get());
    for (size_t i=0; i<frames.size(); ++i) {
        if (!draw(size, frames[i])) return {};
        g.ctx->End(marks[i+1].Get());
    }
    g.ctx->End(interval.Get());
    if (readback().isNull()) return {};
    D3D11_QUERY_DATA_TIMESTAMP_DISJOINT clock{};
    if (g.ctx->GetData(interval.Get(), &clock, sizeof(clock), 0) != S_OK || clock.Disjoint || !clock.Frequency)
        return {};
    std::vector<double> times;
    UINT64 previous = 0;
    for (auto& mark : marks) {
        UINT64 tick = 0;
        if (g.ctx->GetData(mark.Get(), &tick, sizeof(tick), 0) != S_OK) return {};
        if (previous) times.push_back(1000.0*double(tick-previous)/double(clock.Frequency));
        previous = tick;
    }
    return times;
}
}
