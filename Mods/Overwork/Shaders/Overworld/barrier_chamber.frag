#version 330 core
in vec2 fragTexCoord;
in vec4 fragColor;
out vec4 finalColor;

uniform float phase;
uniform float eyeOffset;

// Chamfered masonry ribs frame a passage. The same ashlar courses become
// progressively closer together in screen space towards the vanishing point.
vec3 portalRib(vec3 light, vec2 ray, float scale, float pulse) {
    vec2 q = vec2(abs(ray.x - eyeOffset * (1.-scale)), ray.y) / scale;
    float outline = max(q.x - 287., max(-q.y - 337., (q.x - q.y - 521.)*.7071));
    if (outline < -11. || outline >= 27. || q.y > 156.) return light;

    float course = mod(q.y + (ray.x > 0. ? 19. : 3.), 37.);
    bool joint = course < 2. && outline > -2. && outline < 19.;
    float face = joint ? .26 : .41 + .045*step(1.,mod(floor(q.y/37.),3.));
    if (outline < -2.) face = ray.x < 0. ? .57 : .49;
    if (outline >= 17.) face = .26;
    if (abs(outline-3.) < 1.5 || abs(outline+8.) < 1.5) face = .73;
    if (q.y > 133.) face += .08 * step(1.,mod(q.y-133.,7.));
    vec3 stone = vec3(.092,.087,.11) + vec3(.70,.685,.69)*face*(.76+.31*pulse);
    // Distant arches lose contrast in the light. The foremost pier has a
    // strong silhouette even during the brightest phase of the wave.
    return mix(light,stone,(.32+.63*scale));
}

void main() {
    // Work in the room's native two-world-pixel cells even on a large monitor.
    vec2 p = (floor(fragTexCoord * vec2(1120., 640.)) + .5) * 2.;
    vec2 cameraRay = p - vec2(1040., 468.);
    vec2 ray = cameraRay - vec2(eyeOffset, 0.);
    float halfWidth = 42. + 2. * cos(phase);
    vec2 section = vec2(abs(ray.x) / halfWidth, max(-ray.y / 76., ray.y / 38.));
    float radius = max(section.x, section.y);
    float depth = log2(max(1., radius));
    float side = smoothstep(-.09, .09, (section.x - section.y) / max(1., radius));

    // Light runs along the four faces. The narrow opening changes polarity
    // after the wave has crossed it, as in the barrier seen from the front.
    float pulse = .5 + .5 * cos(phase - depth * .95);
    float falloff = exp(-.36 * depth);
    float face = mix(ray.y < 0. ? .76 : .94, ray.x < 0. ? .84 : .88, side);
    float value = (.12 + .72 * pulse) * face;
    value += .13 * falloff + .09 * exp(-2.2 * abs(radius - 1.));
    float reflection = .5 + .5 * cos(phase - depth * .95 + .65);
    value += .043 * reflection * exp(-.72 * abs(section.x - section.y));
    float mouth = smoothstep(.96, 1.06, radius);
    value = mix(.065 + .92 * (.5 - .5 * cos(phase)), value, mouth);

    // The light thins across the actual floor. The stone and the king's
    // side passage remain visible through the reflected part of the field.
    float floorBlend = smoothstep(620., 774., p.y);
    float acrossFloor = clamp(1. - (p.y - 650.) / 552., 0., 1.);
    float reflected = (.14 + .26 * pulse) * acrossFloor * acrossFloor;
    float opacity = mix(1., reflected, floorBlend);
    value = mix(value, .88 + .10 * pulse, floorBlend);
    float sideFade = smoothstep(0., 270., min(p.x, 2240. - p.x));
    float cap = smoothstep(0., 92., p.y);
    vec3 graphite = vec3(.060, .058, .076);
    vec3 chalk = vec3(1., .995, .976);
    vec3 light = mix(graphite, chalk, clamp(value, 0., 1.));
    // The treads converge to the foot of the opening. The edges of each
    // flight align with the feet of the corresponding arch.
    float treadDepth = ray.y / 156.;
    if (treadDepth > .23 && treadDepth < 1.01 && abs(ray.x) < 280.*treadDepth) {
        float tread = 3.8 / treadDepth;
        float riser = 1. - smoothstep(.10,.29,fract(tread));
        float lip = smoothstep(.81,.98,fract(tread));
        float strength = smoothstep(.23,.75,treadDepth);
        light *= 1. - strength*(.10 + .17*riser);
        light += strength*.11*lip;
    }
    light = portalRib(light,cameraRay,.25,pulse);
    light = portalRib(light,cameraRay,.40,pulse);
    light = portalRib(light,cameraRay,.64,pulse);
    light = portalRib(light,cameraRay,1.,pulse);
    finalColor = vec4(light, opacity * sideFade * cap * fragColor.a);
}
