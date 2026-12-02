#version 330 core
uniform float nativeFlipY;
uniform int nativeUseOverride;
uniform sampler2D nativePrimaryOverride;
vec4 nativeSample(sampler2D original,vec2 uv) {
if(nativeUseOverride!=0) return texture(nativePrimaryOverride,vec2(uv.x,1.0-uv.y));
return texture(original,vec2(uv.x,mix(uv.y,1.0-uv.y,nativeFlipY))); }
vec2 nativeUV(vec2 uv,float flip) { return vec2(uv.x,mix(uv.y,1.0-uv.y,flip)); }
uniform 	vec4 _Time;
uniform 	vec4 _TextureSampleAdd;
uniform 	float Intensity;
uniform  sampler2D texture0;
in  vec4 vs_COLOR0;
in  vec2 vs_TEXCOORD0;
layout(location = 0) out vec4 SV_Target0;
vec4 u_xlat0;
vec4 u_xlat10_0;
vec2 u_xlat1;
bool u_xlatb1;
vec2 u_xlat3;
bool u_xlatb3;
void main()
{
    u_xlat10_0 = nativeSample(texture0, vs_TEXCOORD0.xy);
    u_xlat0 = u_xlat10_0 + _TextureSampleAdd;
    u_xlat1.x = u_xlat0.w * vs_COLOR0.w + -0.00100000005;
    u_xlat0 = u_xlat0 * vs_COLOR0;
    u_xlatb1 = u_xlat1.x<0.0;
    if((int(u_xlatb1) * int(0xffffffffu))!=0){discard;}
    u_xlat1.x = _Time.y * 0.150000006;
    u_xlatb1 = u_xlat1.x>=(-u_xlat1.x);
    u_xlat1.xy = (bool(u_xlatb1)) ? vec2(0.150000006, 6.66666651) : vec2(-0.150000006, -6.66666651);
    u_xlat3.x = u_xlat1.y * _Time.y;
    u_xlat3.x = fract(u_xlat3.x);
    u_xlat1.x = u_xlat1.x * u_xlat3.x + 2.75;
    u_xlat3.xy = vs_TEXCOORD0.xy + vec2(0.5, 4.5);
    u_xlat3.x = u_xlat3.y * u_xlat3.x;
    u_xlat1.x = u_xlat3.x * 0.0199999996 + u_xlat1.x;
    u_xlat1.x = sin(u_xlat1.x);
    u_xlat1.xy = u_xlat1.xx * vec2(6500000.0, 13000000.0);
    u_xlatb3 = u_xlat1.y>=(-u_xlat1.y);
    u_xlat3.xy = (bool(u_xlatb3)) ? vec2(2.0, 0.5) : vec2(-2.0, -0.5);
    u_xlat1.x = u_xlat3.y * u_xlat1.x;
    u_xlat1.x = fract(u_xlat1.x);
    u_xlat1.x = u_xlat3.x * u_xlat1.x + -1.0;
    SV_Target0.xyz = u_xlat1.xxx * vec3(Intensity) + u_xlat0.xyz;
    SV_Target0.w = u_xlat0.w;
    return;
}

