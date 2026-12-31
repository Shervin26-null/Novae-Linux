# SPDX-License-Identifier: GPL-3.0-or-later
VERSION ?= 1.0.0
CXXFLAGS ?= -O2
CPPFLAGS += -DNOVAE_VERSION=\"$(VERSION)\"
COMMON = $(CXXFLAGS) -std=c++26 -fPIC -Wall -Wextra -Wpedantic
QT = Qt6Widgets Qt6Svg
QT_CFLAGS := $(shell pkg-config --cflags $(QT))
QT_LIBS := $(shell pkg-config --libs $(QT))
STORE = store.o review.o style.o

.PHONY: all install check clean
all: novae-devtools install-helper

%.o: %.cpp store.hpp plan.hpp catalog.hpp desktop.hpp
	$(CXX) $(CPPFLAGS) $(COMMON) $(QT_CFLAGS) -c $< -o $@

novae-devtools: main.o $(STORE)
	$(CXX) $(COMMON) $(LDFLAGS) -o $@ $^ $(QT_LIBS)

install-helper: install.cpp plan.hpp catalog.hpp
	$(CXX) $(CPPFLAGS) $(COMMON) $(LDFLAGS) -o $@ $<

tests: tests.o $(STORE)
	$(CXX) $(COMMON) $(LDFLAGS) -o $@ $^ $(QT_LIBS)

check: all tests
	desktop-file-validate novae-devtools.desktop
	QT_QPA_PLATFORM=offscreen ./tests
	./novae-devtools --version

install: all
	install -Dm755 novae-devtools "$(DESTDIR)/usr/bin/novae-devtools"
	install -Dm755 install-helper "$(DESTDIR)/usr/lib/novae-devtools/install"
	install -Dm644 novae-devtools.desktop "$(DESTDIR)/usr/share/applications/novae-devtools.desktop"
	install -Dm644 novae-devtools.svg "$(DESTDIR)/usr/share/icons/hicolor/scalable/apps/novae-devtools.svg"
	install -Dm644 org.novae.devtools.policy "$(DESTDIR)/usr/share/polkit-1/actions/org.novae.devtools.policy"

clean:
	rm -f *.o novae-devtools install-helper tests
