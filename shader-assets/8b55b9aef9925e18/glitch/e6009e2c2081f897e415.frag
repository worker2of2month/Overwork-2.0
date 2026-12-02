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
uniform  sampler2D texture0;
in  vec4 vs_COLOR0;
in  vec2 vs_TEXCOORD0;
layout(location = 0) out vec4 SV_Target0;
vec3 u_xlat0;
bvec2 u_xlatb0;
vec4 u_xlat1;
vec4 u_xlat10_1;
float u_xlat2;
bool u_xlatb2;
float u_xlat4;
bvec2 u_xlatb4;
float u_xlat6;
bool u_xlatb6;
void main()
{
    u_xlat0.x = _Time.y * 5.0;
    u_xlatb0.x = u_xlat0.x>=(-u_xlat0.x);
    u_xlat0.xy = (u_xlatb0.x) ? vec2(5.0, 0.200000003) : vec2(-5.0, -0.200000003);
    u_xlat2 = u_xlat0.y * _Time.y;
    u_xlat2 = fract(u_xlat2);
    u_xlat0.xyz = u_xlat0.xxx * vec3(u_xlat2) + vec3(5.0, 4.0, 3.0);
    u_xlat0.xy = u_xlat0.xx * u_xlat0.xy;
    u_xlat4 = u_xlat0.z * u_xlat0.y;
    u_xlat6 = u_xlat4 + u_xlat4;
    u_xlatb6 = u_xlat6>=(-u_xlat6);
    u_xlat1.xy = (bool(u_xlatb6)) ? vec2(2.0, 0.5) : vec2(-2.0, -0.5);
    u_xlat0.z = u_xlat4 * u_xlat1.y;
    u_xlat0.xz = fract(u_xlat0.xz);
    u_xlat4 = u_xlat1.x * u_xlat0.z + vs_TEXCOORD0.x;
    u_xlat4 = u_xlat4 + -1.0;
    u_xlatb6 = u_xlat0.y>=(-u_xlat0.y);
    u_xlat6 = (u_xlatb6) ? 1.0 : -1.0;
    u_xlat2 = u_xlat6 * u_xlat0.y;
    u_xlatb0.x = u_xlat0.x<vs_TEXCOORD0.y;
    u_xlat2 = fract(u_xlat2);
    u_xlat2 = u_xlat2 * u_xlat6;
    u_xlatb2 = vs_TEXCOORD0.y<u_xlat2;
    u_xlat2 = (u_xlatb2) ? u_xlat4 : vs_TEXCOORD0.x;
    u_xlat0.x = (u_xlatb0.x) ? u_xlat2 : vs_TEXCOORD0.x;
    u_xlat0.x = u_xlat0.x * _MainTex_TexelSize.z;
    u_xlat0.x = floor(u_xlat0.x);
    u_xlat0.x = u_xlat0.x + 0.5;
    u_xlat4 = vs_TEXCOORD0.y * _MainTex_TexelSize.w;
    u_xlat4 = floor(u_xlat4);
    u_xlat0.z = u_xlat4 + 0.5;
    u_xlat0.xy = u_xlat0.xz / _MainTex_TexelSize.zw;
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

