#version 330 core

in vec2 fragTexCoord;
in vec4 fragColor;
uniform sampler2D texture0;
out vec4 finalColor;

void main() {
    vec4 ink = texture(texture0, fragTexCoord);
    // Keep the red lettering legible against the dark button.
    float gray = dot(ink.rgb, vec3(0.58, 0.32, 0.10));
    finalColor = vec4(vec3(gray), ink.a) * fragColor;
}
