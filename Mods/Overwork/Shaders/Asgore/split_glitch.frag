#version 330 core

in vec2 fragTexCoord;
out vec4 finalColor;

uniform sampler2D texture0;
uniform float asgoreSplitPhase;

void main() {
    ivec2 size = textureSize(texture0, 0);
    ivec2 p = clamp(ivec2(fragTexCoord * vec2(size)), ivec2(0), size - 1);
    float scale = min(float(size.x) / 640.0, float(size.y) / 480.0);
    float row = floor((float(p.y) + 0.5) / scale);
    float strength = pow(sin(3.141593 * asgoreSplitPhase), 2.0);
    float travel = row * 0.053 - asgoreSplitPhase * 4.5;
    float tear = mod(row + floor(asgoreSplitPhase * 28.0), 37.0) < 3.0 ? 1.0 : 0.0;
    float shift = strength * (5.0 * sin(travel) + tear * 11.0 * cos(travel * 0.43));
    int offset = int(round(round(shift) * scale));
    int fringe = int(round(round(strength * (2.0 + 2.0 * tear)) * scale));
    int x = p.x - offset;
    vec3 core = texelFetch(texture0, ivec2(clamp(x, 0, size.x - 1), p.y), 0).rgb;
    float red = texelFetch(texture0, ivec2(clamp(x - fringe, 0, size.x - 1), p.y), 0).r;
    vec2 cyan = texelFetch(texture0, ivec2(clamp(x + fringe, 0, size.x - 1), p.y), 0).gb;
    finalColor = vec4(mix(core, vec3(red, cyan), 0.72), 1.0);
}
