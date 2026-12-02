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
vec4 u_xlat0;
vec4 u_xlat10_0;
vec2 u_xlat2;
void main()
{
    u_xlat0.xy = vs_TEXCOORD0.yx + (-vec2(XPivot, YPivot));
    u_xlat0.xy = u_xlat0.xy * (-vec2(XSkew, YSkew));
    u_xlat2.xy = _MainTex_TexelSize.wz / _MainTex_TexelSize.zw;
    u_xlat0.xy = u_xlat0.xy * u_xlat2.xy + vs_TEXCOORD0.xy;
    u_xlat0.xy = u_xlat0.xy * _MainTex_TexelSize.zw;
    u_xlat0.xy = floor(u_xlat0.xy);
    u_xlat0.xy = u_xlat0.xy + vec2(0.5, 0.5);
    u_xlat0.xy = u_xlat0.xy / _MainTex_TexelSize.zw;
    u_xlat10_0 = nativeSample(texture0, u_xlat0.xy);
    u_xlat0 = u_xlat10_0 + _TextureSampleAdd;
    SV_Target0 = u_xlat0 * vs_COLOR0;
    return;
}

