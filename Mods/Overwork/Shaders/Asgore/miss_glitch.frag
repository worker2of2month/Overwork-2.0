#version 330 core

in vec2 fragTexCoord;
in vec4 fragColor;
uniform sampler2D spritePixels;
uniform float rowOffset;
uniform float tick;
uniform float strength;
out vec4 finalColor;

void main() {
    ivec2 size = textureSize(spritePixels, 0);
    ivec2 p = clamp(ivec2(fragTexCoord * vec2(size)), ivec2(0), size - 1);
    // One art pixel spans two texels. Jump whole rows and retain the hard pixel edges.
    float row = floor((float(p.y) + rowOffset) * 0.5);
    float band = mod(row + 7.0 * tick, 23.0);
    int shift = 0;
    if (band < 3.0) {
        float block = floor((row + 7.0 * tick) / 23.0);
        int width = 3 + int(mod(block + tick, 5.0));
        shift = mod(block + tick, 2.0) == 0.0 ? width : -width;
    } else if (mod(row - 5.0 * tick, 13.0) < 1.0) {
        shift = mod(tick, 2.0) == 0.0 ? -3 : 3;
    }
    p.x -= 2 * int(round(float(shift) * strength));
    vec4 pixel = (p.x >= 0 && p.x < size.x) ? texelFetch(spritePixels, p, 0) : vec4(0.0);
    float ink = max(pixel.r, max(pixel.g, pixel.b));
    finalColor = vec4(ink * fragColor.rgb, pixel.a * fragColor.a);
}
