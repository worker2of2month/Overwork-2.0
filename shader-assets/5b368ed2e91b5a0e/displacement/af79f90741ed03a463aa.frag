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
uniform 	float Intensity;
uniform  sampler2D DispMap;
uniform  sampler2D texture0;
in  vec4 vs_COLOR0;
in  vec2 vs_TEXCOORD0;
layout(location = 0) out vec4 SV_Target0;
vec2 u_xlat0;
vec4 u_xlat10_0;
bvec2 u_xlatb0;
vec4 u_xlat1;
vec4 u_xlat10_1;
float u_xlat4;
bvec2 u_xlatb4;
void main()
{
    u_xlat10_0 = texture(DispMap, nativeUV(vs_TEXCOORD0.xy, 1.0));
    u_xlat0.xy = u_xlat10_0.xy + _TextureSampleAdd.xy;
    u_xlat0.xy = u_xlat0.xy * vs_COLOR0.xy;
    u_xlat0.xy = u_xlat0.xy * vec2(255.0, 255.0) + vec2(-128.0, -128.0);
    u_xlat4 = Intensity * -0.00156250002;
    u_xlat0.x = dot(u_xlat0.xy, vec2(u_xlat4));
    u_xlat0.xy = u_xlat0.xx + vs_TEXCOORD0.xy;
    u_xlat0.xy = u_xlat0.xy * _MainTex_TexelSize.zw;
    u_xlat0.xy = floor(u_xlat0.xy);
    u_xlat0.xy = u_xlat0.xy + vec2(0.5, 0.5);
    u_xlat0.xy = u_xlat0.xy / _MainTex_TexelSize.zw;
    u_xlat10_1 = nativeSample(texture0, u_xlat0.xy);
    u_xlat1 = u_xlat10_1 + _TextureSampleAdd;
    u_xlat4 = u_xlat1.w * vs_COLOR0.w + -0.00100000005;
    u_xlat1 = u_xlat1 * vs_COLOR0;
    u_xlatb4.x = u_xlat4<0.0;
    if((int(u_xlatb4.x) * int(0xffffffffu))!=0){discard;}
    u_xlatb4.xy = lessThan(u_xlat0.xyxy, vec4(0.0, 0.0, 0.0, 0.0)).xy;
    u_xlatb0.xy = lessThan(vec4(1.0, 1.0, 0.0, 0.0), u_xlat0.xyxx).xy;
    u_xlatb0.x = u_xlatb0.x || u_xlatb4.x;
    u_xlatb0.y = u_xlatb0.y || u_xlatb4.y;
    u_xlatb0.x = u_xlatb0.y || u_xlatb0.x;
    SV_Target0.w = (u_xlatb0.x) ? 0.0 : u_xlat1.w;
    SV_Target0.xyz = u_xlat1.xyz;
    return;
}

