#version 330 core
uniform float nativeFlipY;
uniform int nativeUseOverride;
uniform sampler2D nativePrimaryOverride;
vec4 nativeSample(sampler2D original,vec2 uv) {
if(nativeUseOverride!=0) return texture(nativePrimaryOverride,vec2(uv.x,1.0-uv.y));
return texture(original,vec2(uv.x,mix(uv.y,1.0-uv.y,nativeFlipY))); }
vec2 nativeUV(vec2 uv,float flip) { return vec2(uv.x,mix(uv.y,1.0-uv.y,flip)); }
uniform 	vec4 _TextureSampleAdd;
uniform 	vec4 _ClipRect;
uniform 	vec2 roff;
uniform 	vec2 goff;
uniform 	vec2 boff;
uniform  sampler2D texture0;
in  vec4 vs_COLOR0;
in  vec2 vs_TEXCOORD0;
in  vec4 vs_TEXCOORD1;
layout(location = 0) out vec4 SV_Target0;
vec4 u_xlat0;
vec4 u_xlat10_0;
bvec4 u_xlatb0;
vec4 u_xlat1;
vec4 u_xlat10_1;
vec4 u_xlat10_2;
vec2 u_xlat3;
float u_xlat6;
float u_xlat9;
void main()
{
    u_xlatb0.xy = greaterThanEqual(vs_TEXCOORD1.xyxx, _ClipRect.xyxx).xy;
    u_xlatb0.zw = greaterThanEqual(_ClipRect.zzzw, vs_TEXCOORD1.xxxy).zw;
    u_xlat0 = mix(vec4(0.0, 0.0, 0.0, 0.0), vec4(1.0, 1.0, 1.0, 1.0), vec4(u_xlatb0));
    u_xlat0.xy = u_xlat0.zw * u_xlat0.xy;
    u_xlat0.x = u_xlat0.y * u_xlat0.x;
    u_xlat1 = vs_TEXCOORD0.xyxy + vec4(roff.x, roff.y, goff.x, goff.y);
    u_xlat10_2 = nativeSample(texture0, u_xlat1.xy);
    u_xlat10_1 = nativeSample(texture0, u_xlat1.zw);
    u_xlat3.xy = u_xlat10_1.yw + _TextureSampleAdd.yw;
    u_xlat3.xy = u_xlat3.xy * vs_COLOR0.yw;
    u_xlat1.xy = u_xlat10_2.xw + _TextureSampleAdd.xw;
    u_xlat1.xy = u_xlat1.xy * vs_COLOR0.xw;
    u_xlat9 = u_xlat1.y * 0.333333343;
    SV_Target0.x = u_xlat1.x;
    u_xlat6 = u_xlat3.y * 0.666666687 + u_xlat9;
    SV_Target0.y = u_xlat3.x;
    u_xlat3.x = u_xlat6 * u_xlat0.x + -0.00100000005;
    u_xlat0.x = u_xlat0.x * u_xlat6;
    SV_Target0.w = u_xlat0.x;
    u_xlatb0.x = u_xlat3.x<0.0;
    if((int(u_xlatb0.x) * int(0xffffffffu))!=0){discard;}
    u_xlat0.xy = vs_TEXCOORD0.xy + boff.xy;
    u_xlat10_0 = nativeSample(texture0, u_xlat0.xy);
    u_xlat0.x = u_xlat10_0.z + _TextureSampleAdd.z;
    SV_Target0.z = u_xlat0.x * vs_COLOR0.z;
    return;
}

