# SPDX-License-Identifier: GPL-3.0-or-later
VERSION ?= 1.0.0
CXXFLAGS ?= -O2
CPPFLAGS += -DNOVAE_VERSION=\"$(VERSION)\"
COMMON = $(CXXFLAGS) -std=c++26 -fPIC -Wall -Wextra -Wpedantic
QT = Qt6Widgets Qt6Svg Qt6Concurrent
QT_CFLAGS := $(shell pkg-config --cflags $(QT))
QT_LIBS := $(shell pkg-config --libs $(QT))
STORE = window.o review.o scan.o

.PHONY: all install check clean
all: novae-drivers install-helper

%.o: %.cpp window.hpp review.hpp scan.hpp hardware.hpp plan.hpp catalog.hpp desktop.hpp
	$(CXX) $(CPPFLAGS) $(COMMON) $(QT_CFLAGS) -c $< -o $@

novae-drivers: main.o $(STORE)
	$(CXX) $(COMMON) $(LDFLAGS) -o $@ $^ $(QT_LIBS)

install-helper: install.cpp plan.hpp catalog.hpp
	$(CXX) $(CPPFLAGS) $(COMMON) $(LDFLAGS) -o $@ $<

tests: tests.o $(STORE)
	$(CXX) $(COMMON) $(LDFLAGS) -o $@ $^ $(QT_LIBS)

check: all tests
	desktop-file-validate novae-drivers.desktop
	QT_QPA_PLATFORM=offscreen ./tests
	./novae-drivers --version

install: all
	install -Dm755 novae-drivers "$(DESTDIR)/usr/bin/novae-drivers"
	install -Dm755 install-helper "$(DESTDIR)/usr/lib/novae-drivers/install"
	install -Dm644 novae-drivers.desktop "$(DESTDIR)/usr/share/applications/novae-drivers.desktop"
	install -Dm644 novae-drivers.svg "$(DESTDIR)/usr/share/icons/hicolor/scalable/apps/novae-drivers.svg"
	install -Dm644 org.novae.drivers.policy "$(DESTDIR)/usr/share/polkit-1/actions/org.novae.drivers.policy"

clean:
	rm -f *.o novae-drivers install-helper tests
