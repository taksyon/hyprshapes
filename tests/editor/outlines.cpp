// tests/editor/outlines.cpp
// Specs in, resolved outlines out, by the plugin's own code (src/shape/):
// what tests/editor/compare.mjs holds the editor's JavaScript to. One case a
// line on stdin, tab separated: width, height, flatness, input region ("-"
// for none set, else "x,y,w,h;..."), spec (\n, \r, \t and \\ escaped).
// One line of JSON a case on stdout.
#include "../../src/shape/ShapeSpec.hpp"

#include <cstdio>
#include <iostream>
#include <sstream>

using namespace HyprShapes;

namespace {
    std::string unescape(const std::string& s) {
        std::string out;
        for (size_t i = 0; i < s.size(); ++i) {
            if (s[i] != '\\' || i + 1 == s.size()) {
                out += s[i];
                continue;
            }
            const char C = s[++i];
            out += C == 'n' ? '\n' : C == 'r' ? '\r' : C == 't' ? '\t' : C;
        }
        return out;
    }

    std::string quoted(const std::string& s) {
        std::string out = "\"";
        for (const char C : s) {
            char buf[8];
            if (C == '"' || C == '\\')
                (out += '\\') += C;
            else if (static_cast<unsigned char>(C) < 0x20) {
                std::snprintf(buf, sizeof(buf), "\\u%04x", C);
                out += buf;
            } else
                out += C;
        }
        return out + "\"";
    }

    SInputRegion region(const std::string& s) {
        SInputRegion r;
        r.infinite = s == "-";
        if (r.infinite)
            return r;
        std::istringstream in(s);
        std::string        box;
        while (std::getline(in, box, ';')) {
            RectI x;
            if (std::sscanf(box.c_str(), "%d,%d,%d,%d", &x.x, &x.y, &x.w, &x.h) == 4)
                r.rects.push_back(x);
        }
        return r;
    }
}

int main() {
    std::string line;
    while (std::getline(std::cin, line)) {
        std::vector<std::string> f;
        std::istringstream       in(line);
        std::string              part;
        while (f.size() < 4 && std::getline(in, part, '\t'))
            f.push_back(part);
        std::getline(in, part);
        const auto PARSED = parseSpec(unescape(part));
        if (!PARSED.error.empty()) {
            std::printf("{\"parse\":%s}\n", quoted(PARSED.error).c_str());
            continue;
        }
        const auto R = resolve(PARSED.spec, std::stod(f[0]), std::stod(f[1]), region(f[3]), std::stod(f[2]));
        std::printf("{\"parse\":\"\",\"error\":%s,\"none\":%s,\"pending\":%s,\"nodraw\":%s,\"debug\":%s,\"contours\":[", quoted(R.error).c_str(), R.none ? "true" : "false",
                    R.pending ? "true" : "false", PARSED.spec.nodraw ? "true" : "false", PARSED.spec.debug ? "true" : "false");
        for (size_t i = 0; i < R.geom.contours.size(); ++i) {
            std::printf("%s[", i ? "," : "");
            const auto& V = R.geom.contours[i].v;
            for (size_t k = 0; k < V.size(); ++k)
                std::printf("%s%.17g,%.17g", k ? "," : "", V[k].x, V[k].y);
            std::printf("]");
        }
        std::printf("]}\n");
    }
    return 0;
}
