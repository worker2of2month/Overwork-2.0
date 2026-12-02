#version 330 core
uniform float nativeFlipY;
uniform int nativeUseOverride;
uniform sampler2D nativePrimaryOverride;
vec4 nativeSample(sampler2D original,vec2 uv) {
if(nativeUseOverride!=0) return texture(nativePrimaryOverride,vec2(uv.x,1.0-uv.y));
return texture(original,vec2(uv.x,mix(uv.y,1.0-uv.y,nativeFlipY))); }
vec2 nativeUV(vec2 uv,float flip) { return vec2(uv.x,mix(uv.y,1.0-uv.y,flip)); }
uniform 	vec4 _TextureSampleAdd;
uniform  sampler2D texture0;
in  vec4 vs_COLOR0;
in  vec2 vs_TEXCOORD0;
layout(location = 0) out vec4 SV_Target0;
vec4 u_xlat0;
bvec2 u_xlatb0;
float u_xlat1;
vec4 u_xlat10_1;
float u_xlat2;
bvec2 u_xlatb4;
void main()
{
    u_xlatb0.xy = lessThan(vs_TEXCOORD0.xyxx, vec4(0.0, 0.0, 0.0, 0.0)).xy;
    u_xlatb4.xy = lessThan(vec4(1.0, 1.0, 1.0, 1.0), vs_TEXCOORD0.xyxy).xy;
    u_xlatb0.x = u_xlatb4.x || u_xlatb0.x;
    u_xlatb0.y = u_xlatb4.y || u_xlatb0.y;
    u_xlatb0.x = u_xlatb0.y || u_xlatb0.x;
    u_xlat10_1 = nativeSample(texture0, vs_TEXCOORD0.xy);
    u_xlat2 = u_xlat10_1.w + _TextureSampleAdd.w;
    u_xlat2 = u_xlat2 * vs_COLOR0.w;
    u_xlat0 = (u_xlatb0.x) ? vec4(0.0, 0.0, 0.0, 0.0) : vec4(u_xlat2);
    u_xlat1 = u_xlat0.w + -0.00100000005;
    SV_Target0 = u_xlat0;
    u_xlatb0.x = u_xlat1<0.0;
    if((int(u_xlatb0.x) * int(0xffffffffu))!=0){discard;}
    return;
}

