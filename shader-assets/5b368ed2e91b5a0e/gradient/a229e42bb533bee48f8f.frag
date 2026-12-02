#version 330 core
uniform float nativeFlipY;
uniform int nativeUseOverride;
uniform sampler2D nativePrimaryOverride;
vec4 nativeSample(sampler2D original,vec2 uv) {
if(nativeUseOverride!=0) return texture(nativePrimaryOverride,vec2(uv.x,1.0-uv.y));
return texture(original,vec2(uv.x,mix(uv.y,1.0-uv.y,nativeFlipY))); }
vec2 nativeUV(vec2 uv,float flip) { return vec2(uv.x,mix(uv.y,1.0-uv.y,flip)); }
uniform 	vec4 _TextureSampleAdd;
uniform 	vec4 TopLeft;
uniform 	vec4 TopRight;
uniform 	vec4 BottomLeft;
uniform 	vec4 BottomRight;
uniform  sampler2D texture0;
in  vec4 vs_COLOR0;
in  vec2 vs_TEXCOORD0;
layout(location = 0) out vec4 SV_Target0;
vec4 u_xlat0;
vec4 u_xlat10_0;
vec4 u_xlat1;
bool u_xlatb1;
vec4 u_xlat2;
void main()
{
    u_xlat10_0 = nativeSample(texture0, vs_TEXCOORD0.xy);
    u_xlat0 = u_xlat10_0 + _TextureSampleAdd;
    u_xlat1.x = u_xlat0.w * vs_COLOR0.w + -0.00100000005;
    u_xlat0 = u_xlat0 * vs_COLOR0;
    u_xlatb1 = u_xlat1.x<0.0;
    if((int(u_xlatb1) * int(0xffffffffu))!=0){discard;}
    u_xlat1 = (-TopLeft) + TopRight;
    u_xlat1 = vs_TEXCOORD0.xxxx * u_xlat1 + TopLeft;
    u_xlat2 = (-BottomLeft) + BottomRight;
    u_xlat2 = vs_TEXCOORD0.xxxx * u_xlat2 + BottomLeft;
    u_xlat1 = u_xlat1 + (-u_xlat2);
    u_xlat1 = vs_TEXCOORD0.yyyy * u_xlat1 + u_xlat2;
    SV_Target0 = u_xlat0 * u_xlat1;
    return;
}

