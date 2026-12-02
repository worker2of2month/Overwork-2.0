#version 330 core
uniform float nativeFlipY;
uniform int nativeUseOverride;
uniform sampler2D nativePrimaryOverride;
vec4 nativeSample(sampler2D original,vec2 uv) {
if(nativeUseOverride!=0) return texture(nativePrimaryOverride,vec2(uv.x,1.0-uv.y));
return texture(original,vec2(uv.x,mix(uv.y,1.0-uv.y,nativeFlipY))); }
vec2 nativeUV(vec2 uv,float flip) { return vec2(uv.x,mix(uv.y,1.0-uv.y,flip)); }
uniform 	vec4 _Time;
uniform 	vec4 _MainTex_TexelSize;
uniform 	vec4 _TextureSampleAdd;
uniform 	float Width;
uniform 	float Rate;
uniform 	float Height1;
uniform 	float Height2;
uniform  sampler2D texture0;
in  vec4 vs_COLOR0;
in  vec2 vs_TEXCOORD0;
layout(location = 0) out vec4 SV_Target0;
vec4 u_xlat0;
vec4 u_xlat10_0;
bool u_xlatb0;
float u_xlat1;
bool u_xlatb1;
float u_xlat2;
bool u_xlatb2;
void main()
{
    u_xlat0.x = Height1 + 0.300000012;
    u_xlat1 = (-vs_TEXCOORD0.y) + Height2;
    u_xlatb0 = u_xlat1>=u_xlat0.x;
    u_xlat2 = u_xlat1 * 3.29999995;
    u_xlatb1 = u_xlat1>=Height1;
    u_xlat0.x = (u_xlatb0) ? 1.0 : u_xlat2;
    u_xlatb2 = vs_TEXCOORD0.y>=Height1;
    u_xlatb1 = u_xlatb1 && u_xlatb2;
    u_xlat0.x = u_xlatb1 ? u_xlat0.x : float(0.0);
    u_xlat1 = vs_TEXCOORD0.y * Rate + _Time.y;
    u_xlat1 = sin(u_xlat1);
    u_xlat0.x = u_xlat1 * u_xlat0.x;
    u_xlat0.x = u_xlat0.x * Width;
    u_xlat0.x = u_xlat0.x * 0.200000003 + vs_TEXCOORD0.x;
    u_xlat0.x = u_xlat0.x * _MainTex_TexelSize.z;
    u_xlat0.x = floor(u_xlat0.x);
    u_xlat0.x = u_xlat0.x + 0.5;
    u_xlat2 = vs_TEXCOORD0.y * _MainTex_TexelSize.w;
    u_xlat2 = floor(u_xlat2);
    u_xlat0.z = u_xlat2 + 0.5;
    u_xlat0.xy = u_xlat0.xz / _MainTex_TexelSize.zw;
    u_xlat10_0 = nativeSample(texture0, u_xlat0.xy);
    u_xlat0 = u_xlat10_0 + _TextureSampleAdd;
    SV_Target0 = u_xlat0 * vs_COLOR0;
    return;
}

