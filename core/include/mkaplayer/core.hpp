#pragma once

#include <mkaplayer/core.h>

#include <memory>

namespace mkaplayer::native {

using Player = std::shared_ptr<MkaPlayer>;
using Snapshot = std::shared_ptr<const MkaSnapshot>;
using Recent = std::unique_ptr<MkaRecent, decltype(&mka_recent_free)>;
using Maps = std::unique_ptr<MkaMaps, decltype(&mka_maps_free)>;
using Extras = std::unique_ptr<MkaExtras, decltype(&mka_extras_free)>;

}
