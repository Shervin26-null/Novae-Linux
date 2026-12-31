// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <array>
#include <string_view>

namespace novae {
using std::string_view;
struct Tool { string_view id; };
// The only package names accepted by the privileged helper.
inline constexpr Tool catalog[] = {
    {"mesa"}, {"vulkan-intel"}, {"vulkan-radeon"},
    {"nvidia-open-dkms"}, {"nvidia-utils"}, {"linux-firmware-nvidia"},
    {"linux-firmware-amdgpu"}, {"linux-firmware-radeon"}, {"linux-firmware-intel"},
    {"linux-firmware-broadcom"}, {"linux-firmware-realtek"}, {"linux-firmware-atheros"},
    {"linux-firmware-mediatek"}, {"linux-firmware-marvell"}, {"linux-firmware-qlogic"},
    {"linux-firmware-mellanox"}, {"linux-firmware-nfp"},
    {"linux-firmware-cirrus"}, {"sof-firmware"},
    {"intel-ucode"}, {"amd-ucode"}, {"openrgb"}, {"brightnessctl"},
    {"bluez"}, {"bluez-utils"}, {"bluedevil"},
    {"spice-vdagent"}, {"open-vm-tools"}, {"virtualbox-guest-utils"}
};
constexpr const Tool *findTool(string_view id) {
    for (auto &t : catalog) if (t.id == id) return &t;
    return nullptr;
}
}
