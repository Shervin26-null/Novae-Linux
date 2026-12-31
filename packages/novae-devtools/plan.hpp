// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include "catalog.hpp"
#include <algorithm>
#include <span>
#include <string>
#include <vector>

#if __cplusplus <= 202302L
#error Novae DevTools requires the C++26 language mode.
#endif

namespace novae {
inline constexpr char helperPath[] = "/usr/lib/novae-devtools/install";
inline constexpr char managerPath[] = "/usr/bin/pacman";
using Arguments = std::vector<std::string>;

// Never interpret text from the UI as a pacman option, a path or a group.
// Both executables are built against this immutable catalog.
inline Arguments transaction(std::span<const string_view> requested) {
    if (requested.empty() || requested.size() > std::size(catalog)) return {};
    Arguments argv{managerPath, "-Syu", "--needed", "--color", "never", "--noprogressbar", "--"};
    for (auto id : requested) {
        const auto *tool = findTool(id);
        if (!tool || std::ranges::find(argv, id) != argv.end()) return {};
        argv.emplace_back(tool->id);
    }
    return argv;
}
}
