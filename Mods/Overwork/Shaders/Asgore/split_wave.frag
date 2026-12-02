#version 330 core

in vec2 fragTexCoord;
in vec4 fragColor;
out vec4 finalColor;

uniform sampler2D spritePixels;
uniform float phase;
uniform float amplitude;
uniform float rowOffset;

vec4 pixelAt(ivec2 p, ivec2 size) {
    if (p.x < 0 || p.x >= size.x) return vec4(0.0);
    return texelFetch(spritePixels, p, 0);
}

void main() {
    ivec2 size = textureSize(spritePixels, 0);
    ivec2 p = clamp(ivec2(fragTexCoord * vec2(size)), ivec2(0), size - 1);
    // All drawing layers use the body's scanline, including the raised hands and tilted shaft.
    float row = float(p.y) + rowOffset;
    float wave = sin(row * 0.069 - phase) + 0.23 * sin(row * 0.134 + phase * 0.65);
    float line = mod(floor(row) + floor(phase * 2.0), 19.0);
    float tear = (line < 1.0 || (line >= 9.0 && line < 11.0))
        ? sin(floor((row + floor(phase * 2.0)) / 7.0) * 2.17 + floor(phase * 2.0)) : 0.0;

    float margin = float(min(p.x, size.x - 1 - p.x));
    float shift = amplitude * (0.72 * wave + 0.70 * tear) * smoothstep(0.0, 16.0, margin);
    ivec2 samplePos = p - ivec2(int(round(shift)), 0);
    int spread = int(round(1.0 + amplitude * (0.14 + 0.42 * abs(tear))));
    vec4 core = pixelAt(samplePos, size);
    vec4 warm = pixelAt(samplePos - ivec2(spread, 0), size);
    vec4 cool = pixelAt(samplePos + ivec2(spread, 0), size);

    float ink = core.r * core.a;
    // Keep the strongest colour separation on the silhouette, with a faint echo inside the armour.
    float redEdge = max(0.32 * max(warm.r * warm.a - ink, 0.0), 0.80 * (warm.a - core.a));
    float blueEdge = max(0.32 * max(cool.r * cool.a - ink, 0.0), 0.80 * (cool.a - core.a));
    bool tinted = max(fragColor.r, max(fragColor.g, fragColor.b))
                - min(fragColor.r, min(fragColor.g, fragColor.b)) > 0.05;
    vec3 fringes = tinted ? vec3(0.58 * max(redEdge, blueEdge))
                          : max(redEdge * vec3(0.94, 0.18, 0.19), blueEdge * vec3(0.10, 0.79, 0.96));
    vec3 color = max(core.rgb * core.a * (tinted ? 1.0 : 0.69), fringes);
    float alpha = max(core.a, max(redEdge, blueEdge));
    finalColor = vec4(color, alpha) * fragColor;
}
