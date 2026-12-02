#version 330 core
in vec2 fragTexCoord;
in vec4 fragColor;
uniform sampler2D texture0;
out vec4 finalColor;

void main() {
    ivec2 size = textureSize(texture0, 0);
    ivec2 p = clamp(ivec2(fragTexCoord * vec2(size)), ivec2(0), size - 1);
    vec4 ink = texelFetch(texture0, p, 0);
    vec3 color = vec3(.055, .025, .060);
    if (ink.r > .5) {
        // Widen the dark lower edge by one art pixel against the bright lava cracks.
        float below = texelFetch(texture0, min(p + ivec2(0, 1), size - 1), 0).r;
        if (below > .5) {
            vec2 core = (vec2(p) - vec2(7.5, 9.)) / vec2(5.5, 6.);
            color = dot(core, core) < 1. ? vec3(1., 1., .96) : vec3(1., .84, .40);
        }
    }
    finalColor = vec4(color, ink.a) * fragColor;
}
