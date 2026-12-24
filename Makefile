# Makefile: builds hyprshapes.so against the installed Hyprland's headers
# (pkg-config hyprland). Rebuild after every Hyprland update.
#   make            the plugin
#   make test       the Hyprland-free unit tests (shape language, geometry)
#   make install    to $(DESTDIR)$(PREFIX)/lib/hyprland/plugins (hyprpm loads its own copy)
NAME     = hyprshapes
SOURCES  = src/main.cpp src/Shape.cpp src/ShapeDecoration.cpp src/ShapeInput.cpp src/shape/ShapeGeom.cpp src/shape/ShapeSpec.cpp
HEADERS  = $(wildcard src/*.hpp src/shape/*.hpp)
CXX     ?= g++
CXXFLAGS ?= -O2
CXXFLAGS += -shared -fPIC -fno-gnu-unique -std=c++26 \
            $(shell pkg-config --cflags pixman-1 libdrm hyprland)
PREFIX  ?= /usr
LIBDIR  ?= $(PREFIX)/lib/hyprland/plugins

all: $(NAME).so

$(NAME).so: $(SOURCES) $(HEADERS)
	$(CXX) $(CXXFLAGS) $(SOURCES) -o $@ $(LDFLAGS)

TESTS = tests/shape_spec_test.cpp tests/shape_geom_test.cpp tests/hit_logic_test.cpp tests/draw_logic_test.cpp

test:
	$(CXX) -std=c++26 -g -fsanitize=address,undefined $(TESTS) src/shape/ShapeGeom.cpp src/shape/ShapeSpec.cpp tests/check_main.cpp -o hyprshapes-tests
	./hyprshapes-tests

install: $(NAME).so
	install -Dm755 $(NAME).so $(DESTDIR)$(LIBDIR)/$(NAME).so
	install -Dm644 lua/hyprshapes.lua $(DESTDIR)$(PREFIX)/share/hyprshapes/hyprshapes.lua

clean:
	rm -f $(NAME).so hyprshapes-tests

.PHONY: all test install clean
