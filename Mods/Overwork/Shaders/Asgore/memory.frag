#version 330 core

in vec2 fragTexCoord;
in vec4 fragColor;
uniform sampler2D spritePixels;
uniform float dissolve;
out vec4 finalColor;

void main() {
    ivec2 size = textureSize(spritePixels, 0);
    ivec2 p = clamp(ivec2(fragTexCoord * vec2(size)), ivec2(0), size - 1);
    vec4 pixel = texelFetch(spritePixels, p, 0);
    // The memory cels use grey ink (38/255). Some also have an opaque black matte.
    float ink = clamp(max(pixel.r, max(pixel.g, pixel.b)) * (255.0 / 38.0), 0.0, 1.0);
    vec2 cell = floor(vec2(p) * 0.5);
    float grain = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
    float wound = step(0.5, pixel.r - max(pixel.g, pixel.b));
    vec3 tint = mix(vec3(0.36, 0.36, 0.40), vec3(0.66, 0.17, 0.19), wound);
    finalColor = vec4(tint, pixel.a * ink * step(dissolve, grain)) * fragColor;
}
