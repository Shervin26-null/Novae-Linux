# SPDX-License-Identifier: GPL-3.0-or-later
VERSION ?= 0.1.0
CXXFLAGS ?= -O2
CPPFLAGS += -DNOVAE_VERSION=\"$(VERSION)\"
COMMON = $(CXXFLAGS) -std=c++26 -fPIC -Wall -Wextra -Wpedantic
QT = Qt6Widgets
QT_CFLAGS := $(shell pkg-config --cflags $(QT))
QT_LIBS := $(shell pkg-config --libs $(QT))

.PHONY: all install check clean
all: novae-welcome

novae-welcome: main.o welcome.o
	$(CXX) $(COMMON) $(LDFLAGS) -o $@ $^ $(QT_LIBS)

%.o: %.cpp welcome.hpp desktop.hpp
	$(CXX) $(CPPFLAGS) $(COMMON) $(QT_CFLAGS) -c $< -o $@

tests: tests.o welcome.o
	$(CXX) $(COMMON) $(LDFLAGS) -o $@ $^ $(QT_LIBS)

check: all tests
	desktop-file-validate novae-welcome.desktop novae-welcome-autostart.desktop
	QT_QPA_PLATFORM=offscreen ./tests
	./novae-welcome --version

install: all
	install -Dm755 novae-welcome "$(DESTDIR)/usr/bin/novae-welcome"
	install -Dm644 novae-welcome.desktop "$(DESTDIR)/usr/share/applications/novae-welcome.desktop"
	install -Dm644 novae-welcome.svg "$(DESTDIR)/usr/share/icons/hicolor/scalable/apps/novae-welcome.svg"
	install -Dm644 novae-welcome-autostart.desktop "$(DESTDIR)/etc/xdg/autostart/novae-welcome.desktop"

clean:
	rm -f *.o novae-welcome tests
