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
uniform 	float XSkew;
uniform 	float YSkew;
uniform 	float XPivot;
uniform 	float YPivot;
uniform  sampler2D texture0;
in  vec4 vs_COLOR0;
in  vec2 vs_TEXCOORD0;
layout(location = 0) out vec4 SV_Target0;
vec2 u_xlat0;
bvec2 u_xlatb0;
vec4 u_xlat1;
vec4 u_xlat10_1;
vec2 u_xlat4;
bvec2 u_xlatb4;
void main()
{
    u_xlat0.xy = vs_TEXCOORD0.yx + (-vec2(XPivot, YPivot));
    u_xlat0.xy = u_xlat0.xy * (-vec2(XSkew, YSkew));
    u_xlat4.xy = _MainTex_TexelSize.wz / _MainTex_TexelSize.zw;
    u_xlat0.xy = u_xlat0.xy * u_xlat4.xy + vs_TEXCOORD0.xy;
    u_xlat0.xy = u_xlat0.xy * _MainTex_TexelSize.zw;
    u_xlat0.xy = floor(u_xlat0.xy);
    u_xlat0.xy = u_xlat0.xy + vec2(0.5, 0.5);
    u_xlat0.xy = u_xlat0.xy / _MainTex_TexelSize.zw;
    u_xlat10_1 = nativeSample(texture0, u_xlat0.xy);
    u_xlat1 = u_xlat10_1 + _TextureSampleAdd;
    u_xlat4.x = u_xlat1.w * vs_COLOR0.w + -0.00100000005;
    u_xlat1 = u_xlat1 * vs_COLOR0;
    u_xlatb4.x = u_xlat4.x<0.0;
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

