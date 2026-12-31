// SPDX-License-Identifier: GPL-3.0-or-later
// No Qt, plugins, shell, user configuration or credentials in the elevated process.
#include "plan.hpp"
#include <cstdio>
#include <unistd.h>

int main(int argc, char **argv) {
    if (argc < 2 || argc > 1 + static_cast<int>(std::size(novae::catalog))) return 64;
    std::vector<std::string_view> requested(argv + 1, argv + argc);
    auto command = novae::transaction(requested);
    if (command.empty()) {
        std::fputs("Refusing an unknown or duplicate package.\n", stderr);
        return 64;
    }
    if (geteuid() != 0 || chdir("/") != 0) {
        std::fputs("Start the installation through Novae DevTools.\n", stderr);
        return 77;
    }
    std::vector<char *> args;
    for (auto& s : command) args.push_back(s.data());
    args.push_back(nullptr);
    // Keep prompts deterministic. Do not pass through the invoking user's environment.
    char path[] = "PATH=/usr/bin:/usr/sbin";
    char home[] = "HOME=/root";
    char locale[] = "LC_ALL=C";
    char user[] = "USER=root";
    char *env[] = {path, home, locale, user, nullptr};
    execve(novae::managerPath, args.data(), env);
    std::perror("Cannot start pacman");
    return 71;
}
