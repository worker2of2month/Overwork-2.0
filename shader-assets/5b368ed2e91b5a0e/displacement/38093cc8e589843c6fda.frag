#version 330 core
uniform float nativeFlipY;
uniform int nativeUseOverride;
uniform sampler2D nativePrimaryOverride;
vec4 nativeSample(sampler2D original,vec2 uv) {
if(nativeUseOverride!=0) return texture(nativePrimaryOverride,vec2(uv.x,1.0-uv.y));
return texture(original,vec2(uv.x,mix(uv.y,1.0-uv.y,nativeFlipY))); }
vec2 nativeUV(vec2 uv,float flip) { return vec2(uv.x,mix(uv.y,1.0-uv.y,flip)); }
uniform 	vec4 _MainTex_TexelSize;
uniform 	vec4 _TextureSampleAdd;
uniform 	vec4 _ClipRect;
uniform 	float Intensity;
uniform  sampler2D DispMap;
uniform  sampler2D texture0;
in  vec4 vs_COLOR0;
in  vec2 vs_TEXCOORD0;
in  vec4 vs_TEXCOORD1;
layout(location = 0) out vec4 SV_Target0;
vec4 u_xlat0;
bvec4 u_xlatb0;
vec4 u_xlat1;
vec4 u_xlat10_1;
bvec2 u_xlatb1;
vec2 u_xlat2;
bvec2 u_xlatb2;
float u_xlat6;
bool u_xlatb6;
void main()
{
    u_xlatb0.xy = greaterThanEqual(vs_TEXCOORD1.xyxx, _ClipRect.xyxx).xy;
    u_xlatb0.zw = greaterThanEqual(_ClipRect.zzzw, vs_TEXCOORD1.xxxy).zw;
    u_xlat0 = mix(vec4(0.0, 0.0, 0.0, 0.0), vec4(1.0, 1.0, 1.0, 1.0), vec4(u_xlatb0));
    u_xlat0.xy = u_xlat0.zw * u_xlat0.xy;
    u_xlat0.x = u_xlat0.y * u_xlat0.x;
    u_xlat10_1 = texture(DispMap, nativeUV(vs_TEXCOORD0.xy, 1.0));
    u_xlat2.xy = u_xlat10_1.xy + _TextureSampleAdd.xy;
    u_xlat2.xy = u_xlat2.xy * vs_COLOR0.xy;
    u_xlat2.xy = u_xlat2.xy * vec2(255.0, 255.0) + vec2(-128.0, -128.0);
    u_xlat6 = Intensity * -0.00156250002;
    u_xlat2.x = dot(u_xlat2.xy, vec2(u_xlat6));
    u_xlat2.xy = u_xlat2.xx + vs_TEXCOORD0.xy;
    u_xlat2.xy = u_xlat2.xy * _MainTex_TexelSize.zw;
    u_xlat2.xy = floor(u_xlat2.xy);
    u_xlat2.xy = u_xlat2.xy + vec2(0.5, 0.5);
    u_xlat2.xy = u_xlat2.xy / _MainTex_TexelSize.zw;
    u_xlat10_1 = nativeSample(texture0, u_xlat2.xy);
    u_xlat1 = u_xlat10_1 + _TextureSampleAdd;
    u_xlat1 = u_xlat1 * vs_COLOR0;
    u_xlat6 = u_xlat1.w * u_xlat0.x + -0.00100000005;
    u_xlat0.x = u_xlat0.x * u_xlat1.w;
    SV_Target0.xyz = u_xlat1.xyz;
    u_xlatb6 = u_xlat6<0.0;
    if((int(u_xlatb6) * int(0xffffffffu))!=0){discard;}
    u_xlatb1.xy = lessThan(u_xlat2.xyxx, vec4(0.0, 0.0, 0.0, 0.0)).xy;
    u_xlatb2.xy = lessThan(vec4(1.0, 1.0, 0.0, 0.0), u_xlat2.xyxx).xy;
    u_xlatb2.x = u_xlatb2.x || u_xlatb1.x;
    u_xlatb2.y = u_xlatb2.y || u_xlatb1.y;
    u_xlatb2.x = u_xlatb2.y || u_xlatb2.x;
    SV_Target0.w = (u_xlatb2.x) ? 0.0 : u_xlat0.x;
    return;
}

