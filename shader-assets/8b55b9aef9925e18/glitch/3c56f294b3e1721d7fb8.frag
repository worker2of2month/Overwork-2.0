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
uniform 	vec4 _ClipRect;
uniform  sampler2D texture0;
in  vec4 vs_COLOR0;
in  vec2 vs_TEXCOORD0;
in  vec4 vs_TEXCOORD1;
layout(location = 0) out vec4 SV_Target0;
vec3 u_xlat0;
bvec2 u_xlatb0;
vec2 u_xlat1;
bvec2 u_xlatb1;
vec4 u_xlat2;
vec4 u_xlat10_2;
vec2 u_xlat3;
bvec2 u_xlatb3;
float u_xlat6;
bvec2 u_xlatb6;
float u_xlat9;
bool u_xlatb9;
void main()
{
    u_xlat0.x = _Time.y * 5.0;
    u_xlatb0.x = u_xlat0.x>=(-u_xlat0.x);
    u_xlat0.xy = (u_xlatb0.x) ? vec2(5.0, 0.200000003) : vec2(-5.0, -0.200000003);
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
    u_xlatb0.x = u_xlat0.x<vs_TEXCOORD0.y;
    u_xlat3.x = fract(u_xlat3.x);
    u_xlat3.x = u_xlat3.x * u_xlat9;
    u_xlatb3.x = vs_TEXCOORD0.y<u_xlat3.x;
    u_xlat3.x = (u_xlatb3.x) ? u_xlat6 : vs_TEXCOORD0.x;
    u_xlat0.x = (u_xlatb0.x) ? u_xlat3.x : vs_TEXCOORD0.x;
    u_xlat0.x = u_xlat0.x * _MainTex_TexelSize.z;
    u_xlat0.x = floor(u_xlat0.x);
    u_xlat0.x = u_xlat0.x + 0.5;
    u_xlat6 = vs_TEXCOORD0.y * _MainTex_TexelSize.w;
    u_xlat6 = floor(u_xlat6);
    u_xlat0.z = u_xlat6 + 0.5;
    u_xlat0.xy = u_xlat0.xz / _MainTex_TexelSize.zw;
    u_xlatb6.xy = lessThan(u_xlat0.xyxy, vec4(0.0, 0.0, 0.0, 0.0)).xy;
    u_xlatb1.xy = lessThan(vec4(1.0, 1.0, 0.0, 0.0), u_xlat0.xyxx).xy;
    u_xlat10_2 = nativeSample(texture0, u_xlat0.xy);
    u_xlat2 = u_xlat10_2 + _TextureSampleAdd;
    u_xlat2 = u_xlat2 * vs_COLOR0;
    u_xlatb0.x = u_xlatb6.x || u_xlatb1.x;
    u_xlatb0.y = u_xlatb6.y || u_xlatb1.y;
    u_xlatb0.x = u_xlatb0.y || u_xlatb0.x;
    u_xlatb3.xy = greaterThanEqual(vs_TEXCOORD1.xyxx, _ClipRect.xyxx).xy;
    u_xlat3.xy = mix(vec2(0.0, 0.0), vec2(1.0, 1.0), vec2(u_xlatb3.xy));
    u_xlatb1.xy = greaterThanEqual(_ClipRect.zwzz, vs_TEXCOORD1.xyxx).xy;
    u_xlat1.xy = mix(vec2(0.0, 0.0), vec2(1.0, 1.0), vec2(u_xlatb1.xy));
    u_xlat3.xy = u_xlat3.xy * u_xlat1.xy;
    u_xlat3.x = u_xlat3.y * u_xlat3.x;
    u_xlat3.x = u_xlat3.x * u_xlat2.w;
    SV_Target0.xyz = u_xlat2.xyz;
    SV_Target0.w = (u_xlatb0.x) ? 0.0 : u_xlat3.x;
    return;
}

