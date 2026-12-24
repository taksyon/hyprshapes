// src/globals.hpp
#pragma once

#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/config/values/types/IntValue.hpp>

inline HANDLE PHANDLE = nullptr;

// plugin:hyprshapes:<name>, made in main.cpp (which documents each)
inline SP<Config::Values::CIntValue> g_shapeEnabled, g_shapeDraw, g_shapeInput, g_shapeShadow, g_shapeOnTiled, g_shapeOnMaximized, g_shapeDebug;
