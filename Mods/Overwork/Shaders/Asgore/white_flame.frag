#version 330 core

in vec2 fragTexCoord;
in vec4 fragColor;
uniform sampler2D spritePixels;
out vec4 finalColor;

void main() {
    vec4 ink = texture(spritePixels, fragTexCoord);
    float light = dot(ink.rgb, vec3(0.52, 0.40, 0.08));
    finalColor = vec4(vec3(light), ink.a) * fragColor;
}
