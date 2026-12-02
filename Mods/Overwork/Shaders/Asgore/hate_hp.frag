#version 330 core

in vec2 fragTexCoord;
in vec4 fragColor;
uniform sampler2D spritePixels;
out vec4 finalColor;

void main() {
    vec4 ink = texture(spritePixels, fragTexCoord);
    // Keep the empty HP skin's outline, bevel bands and transparent corners.
    vec3 charcoal = mix(vec3(0.055, 0.045, 0.067), vec3(0.26, 0.23, 0.30), ink.g);
    vec3 rim = vec3(0.48, 0.45, 0.52);
    finalColor = vec4(ink.r < 0.1 ? rim : charcoal, ink.a) * fragColor;
}
