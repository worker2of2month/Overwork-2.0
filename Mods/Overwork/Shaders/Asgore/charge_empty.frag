#version 330 core

in vec2 fragTexCoord;
in vec4 fragColor;
uniform sampler2D texture0;
out vec4 finalColor;

void main() {
    vec4 ink = texture(texture0, fragTexCoord);
    // Darken the red bevel in the uncharged area, preserving the ink around it.
    if (ink.r > 0.1) ink.rgb *= 0.30;
    finalColor = ink * fragColor;
}
