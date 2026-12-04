#version 330 core
in vec2 fragTexCoord;
in vec4 fragColor;
out vec4 finalColor;

uniform sampler2D attackInk;
// Tile counts in art space, quarter-turn for upright rows, fixed spearhead flag.
uniform vec4 layoutInk;

void main() {
    vec2 uv = layoutInk.z > 0.5 ? vec2(1.0-fragTexCoord.y, fragTexCoord.x) : fragTexCoord;
    vec2 art = uv * layoutInk.xy;
    if (layoutInk.w > 0.5) {
        // Extend the engraved shaft and keep a single full-size head at the far end.
        float width = float(textureSize(attackInk, 0).x);
        float column = art.x * width;
        float fromTip = (1.0-uv.x)*layoutInk.x*width;
        art.x = (fromTip <= 18.0 ? width-fromTip : 3.0+mod(column,9.0))/width;
    }
    vec2 pixel = floor(fract(art) * vec2(textureSize(attackInk, 0)));
    finalColor = texelFetch(attackInk, ivec2(pixel), 0) * fragColor;
}
