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
uniform 	float RxOffset;
uniform 	float RyOffset;
uniform 	float GxOffset;
uniform 	float GyOffset;
uniform 	float BxOffset;
uniform 	float ByOffset;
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
float u_xlat3;
vec2 u_xlat6;
void main()
{
    u_xlatb0.xy = greaterThanEqual(vs_TEXCOORD1.xyxx, _ClipRect.xyxx).xy;
    u_xlatb0.zw = greaterThanEqual(_ClipRect.zzzw, vs_TEXCOORD1.xxxy).zw;
    u_xlat0 = mix(vec4(0.0, 0.0, 0.0, 0.0), vec4(1.0, 1.0, 1.0, 1.0), vec4(u_xlatb0));
    u_xlat0.xy = u_xlat0.zw * u_xlat0.xy;
    u_xlat0.x = u_xlat0.y * u_xlat0.x;
    u_xlat10_1 = nativeSample(texture0, vs_TEXCOORD0.xy);
    u_xlat3 = u_xlat10_1.w + _TextureSampleAdd.w;
    u_xlat3 = u_xlat3 * vs_COLOR0.w;
    u_xlat6.x = u_xlat3 * u_xlat0.x + -0.00100000005;
    u_xlat0.x = u_xlat0.x * u_xlat3;
    SV_Target0.w = u_xlat0.x;
    u_xlatb0.x = u_xlat6.x<0.0;
    if((int(u_xlatb0.x) * int(0xffffffffu))!=0){discard;}
    u_xlat0.xy = vec2(BxOffset, ByOffset) / _MainTex_TexelSize.zw;
    u_xlat1 = vec4(RxOffset, RyOffset, GxOffset, GyOffset) / _MainTex_TexelSize.zwzw;
    u_xlat6.xy = (-u_xlat1.xy) + vs_TEXCOORD0.xy;
    u_xlat1.xy = (-u_xlat1.zw) + u_xlat6.xy;
    u_xlat10_2 = nativeSample(texture0, u_xlat6.xy);
    u_xlat6.x = u_xlat10_2.x + _TextureSampleAdd.x;
    SV_Target0.x = u_xlat6.x * vs_COLOR0.x;
    u_xlat0.xy = (-u_xlat0.xy) + u_xlat1.xy;
    u_xlat10_1 = nativeSample(texture0, u_xlat1.xy);
    u_xlat6.x = u_xlat10_1.y + _TextureSampleAdd.y;
    SV_Target0.y = u_xlat6.x * vs_COLOR0.y;
    u_xlat10_0 = nativeSample(texture0, u_xlat0.xy);
    u_xlat0.x = u_xlat10_0.z + _TextureSampleAdd.z;
    SV_Target0.z = u_xlat0.x * vs_COLOR0.z;
    return;
}

