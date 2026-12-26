# Makefile: builds hyprshapes.so against the installed Hyprland's headers
# (pkg-config hyprland). Rebuild after every Hyprland update.
#   make            the plugin
#   make test       the Hyprland-free unit tests (shape language, geometry),
#                   and the editor's shape code against them (needs node;
#                   left out with a note where there is none)
#   make install    to $(DESTDIR)$(PREFIX)/lib/hyprland/plugins (hyprpm loads
#                   its own copy), and the editor
#   make install-editor   the shape editor alone (nothing to build)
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

test: test-unit test-editor

test-unit:
	$(CXX) -std=c++26 -g -fsanitize=address,undefined $(TESTS) src/shape/ShapeGeom.cpp src/shape/ShapeSpec.cpp tests/check_main.cpp -o hyprshapes-tests
	./hyprshapes-tests

# the editor's own copy of the shape language (editor/js/spec.mjs) against
# src/shape/, over thousands of specs and sizes
NODE ?= node

hyprshapes-outlines: tests/editor/outlines.cpp $(wildcard src/shape/*)
	$(CXX) -std=c++26 -O1 tests/editor/outlines.cpp src/shape/ShapeGeom.cpp src/shape/ShapeSpec.cpp -o $@

test-editor: hyprshapes-outlines
	@if command -v $(NODE) >/dev/null; then \
		$(NODE) tests/editor/compare.mjs ./hyprshapes-outlines && $(NODE) tests/editor/model_test.mjs; \
	else echo "no $(NODE): the editor's shape code is NOT checked against the plugin's"; fi

# the same comparison inside Qt's JavaScript engine (needs qml and node)
test-engine: hyprshapes-outlines
	mkdir -p build/engine
	$(NODE) tests/editor/compare.mjs --write $(CURDIR)/build/engine ./hyprshapes-outlines
	QT_FORCE_STDERR_LOGGING=1 QML_XHR_ALLOW_FILE_READ=1 qml -platform offscreen tests/editor/engine.qml -- $(CURDIR)/build/engine

install: $(NAME).so install-editor
	install -Dm755 $(NAME).so $(DESTDIR)$(LIBDIR)/$(NAME).so
	install -Dm644 lua/hyprshapes.lua $(DESTDIR)$(PREFIX)/share/hyprshapes/hyprshapes.lua

install-editor:
	install -d $(DESTDIR)$(PREFIX)/share/hyprshapes $(DESTDIR)$(PREFIX)/bin
	rm -rf $(DESTDIR)$(PREFIX)/share/hyprshapes/editor
	cp -r editor $(DESTDIR)$(PREFIX)/share/hyprshapes/editor
	rm $(DESTDIR)$(PREFIX)/share/hyprshapes/editor/hyprshapes-editor $(DESTDIR)$(PREFIX)/share/hyprshapes/editor/hyprshapes-editor.desktop
	install -Dm755 editor/hyprshapes-editor $(DESTDIR)$(PREFIX)/bin/hyprshapes-editor
	install -Dm644 editor/hyprshapes-editor.desktop $(DESTDIR)$(PREFIX)/share/applications/hyprshapes-editor.desktop

clean:
	rm -f $(NAME).so hyprshapes-tests hyprshapes-outlines
	rm -rf build

.PHONY: all test test-unit test-editor test-engine install install-editor clean
