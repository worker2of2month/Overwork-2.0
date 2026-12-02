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
uniform 	vec4 _ClipRect;
uniform  sampler2D texture0;
in  vec4 vs_COLOR0;
in  vec2 vs_TEXCOORD0;
in  vec4 vs_TEXCOORD1;
layout(location = 0) out vec4 SV_Target0;
vec3 u_xlat0;
bool u_xlatb0;
vec4 u_xlat1;
vec4 u_xlat10_1;
vec2 u_xlat2;
bvec2 u_xlatb2;
vec2 u_xlat3;
bvec2 u_xlatb3;
float u_xlat6;
bool u_xlatb6;
float u_xlat9;
bool u_xlatb9;
void main()
{
    u_xlat0.x = _Time.y * 5.0;
    u_xlatb0 = u_xlat0.x>=(-u_xlat0.x);
    u_xlat0.xy = (bool(u_xlatb0)) ? vec2(5.0, 0.200000003) : vec2(-5.0, -0.200000003);
    u_xlat3.x = u_xlat0.y * _Time.y;
    u_xlat3.x = fract(u_xlat3.x);
    u_xlat0.xyz = u_xlat0.xxx * u_xlat3.xxx + vec3(5.0, 4.0, 3.0);
    u_xlat0.xy = u_xlat0.xx * u_xlat0.xy;
    u_xlat6 = u_xlat0.z * u_xlat0.y;
    u_xlat9 = u_xlat6 + u_xlat6;
    u_xlatb9 = u_xlat9>=(-u_xlat9);
    u_xlat1.xy = (bool(u_xlatb9)) ? vec2(2.0, 0.5) : vec2(-2.0, -0.5);
    u_xlat0.z = u_xlat6 * u_xlat1.y;
    u_xlat0.xz = fract(u_xlat0.xz);
    u_xlat6 = u_xlat1.x * u_xlat0.z + vs_TEXCOORD0.x;
    u_xlat6 = u_xlat6 + -1.0;
    u_xlatb9 = u_xlat0.y>=(-u_xlat0.y);
    u_xlat9 = (u_xlatb9) ? 1.0 : -1.0;
    u_xlat3.x = u_xlat9 * u_xlat0.y;
    u_xlatb0 = u_xlat0.x<vs_TEXCOORD0.y;
    u_xlat3.x = fract(u_xlat3.x);
    u_xlat3.x = u_xlat3.x * u_xlat9;
    u_xlatb3.x = vs_TEXCOORD0.y<u_xlat3.x;
    u_xlat3.x = (u_xlatb3.x) ? u_xlat6 : vs_TEXCOORD0.x;
    u_xlat0.x = (u_xlatb0) ? u_xlat3.x : vs_TEXCOORD0.x;
    u_xlat0.y = vs_TEXCOORD0.y;
    u_xlat10_1 = nativeSample(texture0, u_xlat0.xy);
    u_xlat1 = u_xlat10_1 + _TextureSampleAdd;
    u_xlat1 = u_xlat1 * vs_COLOR0;
    u_xlatb3.xy = greaterThanEqual(vs_TEXCOORD1.xyxx, _ClipRect.xyxx).xy;
    u_xlat3.xy = mix(vec2(0.0, 0.0), vec2(1.0, 1.0), vec2(u_xlatb3.xy));
    u_xlatb2.xy = greaterThanEqual(_ClipRect.zwzz, vs_TEXCOORD1.xyxx).xy;
    u_xlat2.xy = mix(vec2(0.0, 0.0), vec2(1.0, 1.0), vec2(u_xlatb2.xy));
    u_xlat3.xy = u_xlat3.xy * u_xlat2.xy;
    u_xlat3.x = u_xlat3.y * u_xlat3.x;
    u_xlat6 = u_xlat1.w * u_xlat3.x + -0.00100000005;
    u_xlat3.x = u_xlat3.x * u_xlat1.w;
    SV_Target0.xyz = u_xlat1.xyz;
    u_xlatb6 = u_xlat6<0.0;
    if((int(u_xlatb6) * int(0xffffffffu))!=0){discard;}
    u_xlatb6 = u_xlat0.x<0.0;
    u_xlatb0 = 1.0<u_xlat0.x;
    u_xlatb0 = u_xlatb0 || u_xlatb6;
    u_xlatb6 = vs_TEXCOORD0.y<0.0;
    u_xlatb9 = 1.0<vs_TEXCOORD0.y;
    u_xlatb6 = u_xlatb9 || u_xlatb6;
    u_xlatb0 = u_xlatb6 || u_xlatb0;
    SV_Target0.w = (u_xlatb0) ? 0.0 : u_xlat3.x;
    return;
}

