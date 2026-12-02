#version 330 core
in vec2 fragTexCoord;
in vec4 fragColor;
uniform sampler2D texture0;
uniform float temper;
out vec4 finalColor;

void main() {
    vec2 uv = fragTexCoord;
    float ink = texture(texture0,uv).a;
    if (ink < .01) discard;
    vec2 texel = max(1./vec2(textureSize(texture0,0)),fwidth(uv));
    float top = 1.-texture(texture0,uv-vec2(0.,texel.y)).a;
    float bottom = 1.-texture(texture0,uv+vec2(0.,texel.y)).a;
    float forward = 1.-texture(texture0,uv+vec2(texel.x,0.)).a;
    vec3 deep = vec3(.38,.062,.105), steel = vec3(.90,.20,.15), edge = vec3(1.,.72,.38);
    if (temper > .5) {
        deep=vec3(.02,.31,.48); steel=vec3(.10,.82,.96); edge=vec3(.82,1.,1.);
    } else if (temper < -.5) {
        deep=vec3(.61,.15,.035); steel=vec3(1.,.52,.045); edge=vec3(1.,.93,.55);
    }
    float bevel = clamp(.58+(.5-uv.y)*.9,0.,1.);
    vec3 metal = mix(deep,steel,bevel);
    if (abs(temper)<.5 && uv.x>.07 && uv.x<.68) {
        float binding = step(.73,fract(uv.x*33. + uv.y*.9));
        metal = mix(vec3(.51,.095,.105),vec3(.88,.43,.19),binding);
    }
    metal = mix(metal,deep,.53*bottom);
    metal = mix(metal,edge,.88*max(top,forward));
    if (uv.x>.91) metal = mix(metal,edge,.50);
    finalColor=vec4(metal,ink*fragColor.a);
}
