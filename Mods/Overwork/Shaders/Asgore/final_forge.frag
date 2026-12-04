#version 330 core
in vec2 fragTexCoord;
in vec4 fragColor;
out vec4 finalColor;

uniform float beat;
uniform vec4 impact;    // position, time, strength
uniform vec4 gate;      // position, opening centre, half-height, intensity
uniform vec4 route;     // entry x, direction, initial centre, vertical change
uniform vec4 bank;      // leading point, angle in radians, signed trail intensity
uniform vec4 strike;    // locked landing x, charge of the raised trident, ceiling warning
uniform float exposure;
uniform vec4 slabShadow;  // slab position, shadow slope, half-width
uniform vec4 orbitAxis;   // direction from the hub to the middle of the cool arc
uniform vec4 orbitShape;  // track radius, half-width, cap position in local coordinates
uniform vec4 lavaFront;   // converging banks only: depth, span, vertical flag, phase
uniform float warningDepth;

vec2 hash2(vec2 p) {
    vec3 n = fract(vec3(p.xyx) * vec3(.1031, .11369, .13787));
    n += dot(n, n.yzx + 19.19);
    return fract((n.xx + n.yz) * n.zy);
}

// Two nearest fractures define each stone's face and chipped bevel.
vec3 basalt(vec2 p) {
    vec2 grid = vec2(p.x + p.y * .28, p.y) / vec2(30., 19.);
    grid += .075 * sin(p.yx * .17) + .032*sin(p.yx*.51+p*.16);
    vec2 cell = floor(grid), uv = fract(grid);
    float first = 8., second = 8., tone = 0.;
    for (int j=-1; j<=1; ++j) for (int i=-1; i<=1; ++i) {
        vec2 n = vec2(i,j), seed = hash2(cell + n);
        vec2 d = n + .15 + .7 * seed - uv;
        float dist = dot(d,d);
        if (dist < first) { second = first; first = dist; tone = seed.x; }
        else second = min(second, dist);
    }
    return vec3(second-first, tone, first);
}

vec3 moltenBasalt(vec3 tile, float den, float fissure, float lip, float flow) {
    float vein = 1.-smoothstep(.06,.27,tile.x);
    vec3 face = mix(vec3(.24,.041,.045), vec3(.80,.25,.052),den*.59+flow*.30+vein*.22);
    vec3 magma = mix(vec3(.87,.27,.055), vec3(1.,.79,.32),flow);
    return mix(face,magma,fissure) + vec3(.15,.07,.012)*lip;
}

void main() {
    vec2 p = floor(vec2(fragTexCoord.x * 300. - 150., 85. - fragTexCoord.y * 170.)) + .5;
    float frontDistance = 0.;
    if (lavaFront.x > 0.) {
        vec2 uv = lavaFront.z > .5 ? vec2(1.-fragTexCoord.y, fragTexCoord.x) : fragTexCoord;
        p = floor(uv * lavaFront.xy) + .5;
        frontDistance = lavaFront.x - p.x;
        // Measure the surface in arena pixels so its crust drifts in from the rim.
        p += vec2(-beat * 24., lavaFront.w * 37.);
    }
    vec3 tile = basalt(p);
    float fissure = 1. - smoothstep(.015,.095,tile.x);
    float lip = step(.09,tile.x) * (1.-step(.16,tile.x));
    float grain = hash2(floor(p * .5)).x;
    float den = .60*tile.y + .20*step(.86,grain) + .13*lip;
    if (lavaFront.x > 0.) {
        float ripple = .5 + .5*sin(p.y*.13 + beat*3. + .8*sin(p.y*.28));
        if (frontDistance < warningDepth * (.16+.46*ripple)) discard;
        float flow = .5+.5*sin(p.y*.08-p.x*.036-beat*4.5+3.*tile.y);
        vec3 lava = moltenBasalt(tile, den, fissure, lip, flow);
        // Keep a continuous hot meniscus along the actual edge of the safe lane.
        if (frontDistance < 1.+1.2*ripple) lava = max(lava,vec3(.96,.63,.24));
        finalColor = vec4(lava,1.) * fragColor;
        return;
    }
    vec3 stone = mix(vec3(.048,.038,.057),vec3(.17,.13,.16),den) * (1.-.52*fissure);

    // A brass seal in the stone, worn through along its fractures.
    float radius = length(p);
    float circle = min(abs(radius-46.), abs(radius-51.));
    vec2 q = vec2(abs(p.x),p.y);
    float fork = max(q.x-1., abs(q.y+1.)-22.);
    fork = min(fork, max(abs(q.x-11.)-1., abs(q.y-10.)-7.));
    fork = min(fork, max(abs(q.y - q.x*.83 + 6.)-1., abs(q.x-5.5)-5.5));
    float seal = max((1.-step(1.,circle))*step(.20,abs(sin(atan(p.y,p.x)*6.))),1.-step(0.,fork));
    stone += vec3(.13,.085,.044) * seal * (.45 + .55*step(.10,tile.x));
    float rim = min(150.-abs(p.x),85.-abs(p.y));
    stone += vec3(.14,.08,.05)*(1.-step(2.,rim));

    float since = max(0.,beat-impact.z);
    float echo = max(0.,1.-abs(length(p-impact.xy)-since*187.)/22.)
               * max(0.,1.-since/1.1) * impact.w;
    stone += vec3(.83,.30,.055)*echo*(.10+.90*fissure);

    if (strike.z > 0.) {
        float warmth = 1.-smoothstep(0.,15.+4.*tile.y,85.-p.y);
        stone += vec3(1.,.46,.12)*warmth*(.18+.82*fissure)*strike.z;
    }
    if (strike.y > 0.) {
        vec2 foot = vec2(p.x-strike.x, p.y+85.);
        float shaft = 1.-smoothstep(4.,14.,abs(foot.x));
        stone *= 1.-.50*shaft*strike.y;
        float halo = 1.-smoothstep(4.,23.,length(foot*vec2(1.,.72)));
        stone += vec3(.87,.30,.055)*halo*(.18+.82*fissure)*strike.y;
        // Three incandescent notches mark where the prongs will enter the stone.
        float tooth = min(abs(foot.x),abs(abs(foot.x)-8.));
        float tip = abs(foot.x)<4. ? 12. : 8.;
        if (tooth < 1.8 && foot.y < tip-tooth*1.6)
            stone = mix(stone,vec3(1.,.82,.38),strike.y);
    }

    if (abs(bank.w) > .005) {
        vec2 axis = vec2(cos(bank.z),sin(bank.z)), v = p-bank.xy;
        float aft = -dot(v,axis), crossway = dot(v,vec2(-axis.y,axis.x));
        float tail = clamp(1.-aft/99.,0.,1.)*step(0.,aft);
        float wake = min(abs(crossway),abs(abs(crossway)-7.));
        float streak = 1.-smoothstep(.7,1.+2.*tail,wake);
        float haze = max(0.,1.-abs(crossway)/15.);
        vec3 hue = bank.w < 0. ? vec3(1.,.43,.07) : vec3(.12,.77,.96);
        stone += hue*(.60*streak+.14*haze)*tail*abs(bank.w);
    }

    if (gate.w > 0.) {
        float dx = abs(p.x-gate.x);
        float edge = abs(p.y-gate.y)-gate.z;
        float plume = clamp(1.-dx/(13.+4.*sin(p.y*.18+beat*10.)),0.,1.);
        stone += vec3(.95,.29,.035)*plume*plume*smoothstep(-1.,4.,edge)*gate.w;
        float wake = (p.x-gate.x)*route.y;
        vec2 sparkCell = vec2(wake,p.y+beat*28.);
        vec2 seed = hash2(floor(sparkCell/vec2(8.,7.)));
        vec2 glint = mod(sparkCell,vec2(8.,7.))-seed*vec2(6.,5.);
        if (wake>1. && wake<27. && edge>2. && seed.x>.47 && abs(glint.x)<2. && abs(glint.y)<1.)
            stone += vec3(.95,.52,.16)*(1.-wake/29.)*gate.w;
        if (abs(edge)<1.4 && dx<8.) stone += vec3(1.,.80,.42)*gate.w;
        float s = (route.x-p.x)*route.y;
        float bend = route.z + route.w*smoothstep(.15,.83,s/300.);
        float d = abs(abs(p.y-bend)-gate.z);
        if (s >= 0. && dx > 9. && (p.x-gate.x)*route.y < 0. && mod(s,22.) < 5.)
            stone += vec3(.49,.30,.12)*(1.-step(1.3,d))*gate.w;
    }
    if (exposure > 0.) {
        float shadowX = slabShadow.x + slabShadow.z*(slabShadow.y-p.y);
        float edge = max(abs(p.x-shadowX)-slabShadow.w, p.y-slabShadow.y);
        float flow = .5+.5*sin(p.y*.08-p.x*.036-beat*4.5+3.*tile.y);
        vec2 localPos = vec2(dot(p,orbitAxis.xy), dot(p,vec2(-orbitAxis.y,orbitAxis.x)));
        bool circling = orbitShape.x > 0.;
        if (circling) {
            vec2 folded = vec2(localPos.x,abs(localPos.y));
            edge = folded.x*orbitShape.w >= folded.y*orbitShape.z
                 ? abs(radius-orbitShape.x) : length(folded-orbitShape.zw);
            edge -= orbitShape.y;
            flow = .5+.5*sin(atan(p.y,p.x)*4. - radius*.12 - beat*4.5 + 2.2*tile.y);
        }
        vec3 lit = moltenBasalt(tile,den,fissure,lip,flow);
        vec3 shade = stone*vec3(.63,.90,1.3) + vec3(.008,.028,.052);
        vec3 edgeLight = vec3(.96,.63,.24) * (1.-step(2.,edge));
        if (circling) {
            // Ember-bright lip on the trailing end, a cool bevel on the dry basalt.
            float tail = smoothstep(0.,orbitShape.w,-localPos.y);
            edgeLight = mix(vec3(.94,.54,.16),vec3(1.,.86,.52),tail)*(1.-step(2.,edge));
            shade += vec3(.08,.14,.16)*smoothstep(-3.,0.,edge);
            // Three inset chevrons point along the safe route before the lava ignites.
            float along = atan(localPos.y,localPos.x)*orbitShape.x;
            float across = abs(radius-orbitShape.x);
            float ink = abs(mod(along+across+6.,12.)-6.);
            if (abs(along)<18. && across<4.5 && ink<1.15) shade += vec3(.27,.34,.33);
        }
        stone = mix(stone, edge < 0. ? shade : max(lit,edgeLight), exposure);
    }
    finalColor = vec4(stone,1.) * fragColor;
}
