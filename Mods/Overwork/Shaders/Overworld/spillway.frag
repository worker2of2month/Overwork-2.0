#version 330 core
in vec2 fragTexCoord;
in vec4 fragColor;
out vec4 finalColor;

uniform sampler2D texture0;
uniform float clock;
uniform float archLayer;

float impact(vec2 p, vec2 origin, float age) {
    float r = age * 10.;
    vec2 d = p - origin;
    float ellipse = length(vec2(d.x, d.y * 3.));
    return (1. - smoothstep(.5, 1.65, abs(ellipse - r))) * (1. - age)
        * smoothstep(.0, .13, age);
}

void main() {
    ivec2 size = textureSize(texture0, 0);
    ivec2 cell = clamp(ivec2(fragTexCoord * vec2(size)), ivec2(0), size - 1);
    vec4 ink = texelFetch(texture0, cell, 0);
    vec2 p = vec2(cell);
    // Both layers use the same coordinates on the original 320 x 240 canvas.
    if (archLayer > .5) p += vec2(23., 30.);
    float splash = 0.;
    float drop = 0.;
    for (int i = 0; i < 6; ++i) {
        int bay = i / 2;
        float stream = float(i - 2*bay);
        vec2 origin = vec2((bay == 0 ? 57. : bay == 1 ? 128. : 204.) + 14.*stream,
                            bay == 0 ? 126. : bay == 1 ? 116. : 130.);
        float t = fract(clock * (.51 + .035 * float(i)) + float(i) * .367);
        splash = max(splash, impact(p, origin, t));
        float head = origin.y - 35. * (1. - t*t);
        if (p.x == origin.x && p.y <= head && p.y > head - (1. + 2. * t))
            drop = max(drop, .62 + .28 * t);
    }
    if (archLayer > .5) {
        // Only the void and two painted water streaks per arch receive drops.
        bool recess = all(equal(ivec3(round(ink.rgb*255.)), ivec3(21,28,35)));
        bool streak = all(equal(ivec3(round(ink.rgb*255.)), ivec3(66,81,86)));
        if (streak) ink.rgb = vec3(.10,.14,.16);
        if (recess || streak) ink.rgb = mix(ink.rgb,vec3(.46,.57,.60),drop);
    } else if (ink.b > .15) {
        // Widely spaced, broken crests drift around the bridge. The pool's
        // original silhouette masks all motion, including the entrance edges.
        float row = floor(p.y / 5.);
        float offset = 13.*sin(row*2.35) + 4.*cos(row*.76);
        float lane = mod(p.y + floor(1.35 * sin(p.x*.081 - clock + row)),5.);
        float drift = mod(p.x + offset - clock*(4. + mod(row,3.)),39.);
        float crest = (1.-step(1.,lane)) * (1.-smoothstep(3.,9.,abs(drift-10.)));
        float shade = .5+.5*sin(p.x*.033+p.y*.47-clock*.84);
        vec3 base = vec3(.137,.180,.205) + shade * .008;
        ink.rgb = base + vec3(.065,.092,.10) * crest * (.25+.75*shade)
            + vec3(.24,.30,.31) * splash;
    }
    finalColor = ink * fragColor;
}
