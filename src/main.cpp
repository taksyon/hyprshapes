// src/main.cpp
// hyprshapes: windows of other shapes than a rectangle, for Hyprland 0.57+
// (Lua config, GL renderer). See README.md.
#include "Shape.hpp"
#include "globals.hpp"

#include <stdexcept>
#include <string>

#include <hyprland/src/version.h>

APICALL EXPORT std::string PLUGIN_API_VERSION() {
    return HYPRLAND_API_VERSION;
}

template <typename T, typename... A>
static SP<T> option(SP<T>& slot, A&&... args) {
    slot = makeShared<T>(std::forward<A>(args)...);
    HyprlandAPI::addConfigValueV2(PHANDLE, slot);
    return slot;
}

APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE handle) {
    PHANDLE = handle;

    if (std::string{__hyprland_api_get_hash()} != __hyprland_api_get_client_hash()) {
        HyprlandAPI::addNotification(PHANDLE, "[hyprshapes] built for another Hyprland: rebuild it against this one (hyprpm update)", CHyprColor{1.F, 0.3F, 0.3F, 1.F}, 6000);
        throw std::runtime_error("[hyprshapes] version mismatch");
    }

    using namespace Config::Values;
    // inert until a window is given a shape; pointer pass-through is off by
    // default (and after every reload, until the config sets it again)
    const auto flag = [] { return SIntValueOptions{.min = 0, .max = 1}; };
    option(g_shapeEnabled, "plugin:hyprshapes:enabled", "1 = windows with a hyprshapes rule or hl.plugin.hyprshapes.set() have that shape; 0 = all rectangles", 1, flag());
    option(g_shapeDraw, "plugin:hyprshapes:draw", "1 = a border (and shadow) is drawn along the outline", 1, flag());
    option(g_shapeInput, "plugin:hyprshapes:input", "1 = the pointer goes through the empty parts of a shape to what is underneath", 0, flag());
    option(g_shapeShadow, "plugin:hyprshapes:shadow", "1 = the outline casts a shadow (while decoration:shadow:enabled is on)", 1, flag());
    option(g_shapeOnTiled, "plugin:hyprshapes:on_tiled", "1 = tiled windows keep their shape too", 0, flag());
    option(g_shapeOnMaximized, "plugin:hyprshapes:on_maximized", "1 = maximised windows keep their shape too", 0, flag());
    option(g_shapeDebug, "plugin:hyprshapes:debug", "1 = every shape is outlined by a thin magenta line instead of its border", 0, flag());

    g_shape.init();

    return {"hyprshapes", "Shaped windows: borders, shadows and pointer pass-through along any outline", "taksyon", "1.0.0"};
}

APICALL EXPORT void PLUGIN_EXIT() {
    g_shape.shutdown();
    for (auto* v : {&g_shapeEnabled, &g_shapeDraw, &g_shapeInput, &g_shapeShadow, &g_shapeOnTiled, &g_shapeOnMaximized, &g_shapeDebug})
        v->reset();
}
