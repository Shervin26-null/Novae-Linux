CXXFLAGS ?= -O2
QT_CFLAGS := $(shell pkg-config --cflags Qt6Widgets)
QT_LIBS := $(shell pkg-config --libs Qt6Widgets)

flamewall-manager: main.cpp
	$(CXX) $(CPPFLAGS) $(CXXFLAGS) -std=c++26 -fPIC -Wall -Wextra -Wpedantic $(QT_CFLAGS) $< $(LDFLAGS) -o $@ $(QT_LIBS)

.PHONY: check
check: flamewall-manager
	desktop-file-validate flamewall-manager.desktop
	QT_QPA_PLATFORM=offscreen ./flamewall-manager --smoke-test
	python3 -B tests.py
