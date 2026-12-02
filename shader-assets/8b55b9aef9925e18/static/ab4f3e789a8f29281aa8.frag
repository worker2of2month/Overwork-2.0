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
uniform 	float Intensity;
uniform  sampler2D texture0;
in  vec4 vs_COLOR0;
in  vec2 vs_TEXCOORD0;
in  vec4 vs_TEXCOORD1;
layout(location = 0) out vec4 SV_Target0;
vec4 u_xlat0;
bvec4 u_xlatb0;
vec4 u_xlat1;
vec4 u_xlat10_1;
vec4 u_xlat2;
vec4 u_xlat3;
bvec4 u_xlatb3;
vec2 u_xlat4;
bool u_xlatb4;
vec2 u_xlat8;
void main()
{
    u_xlatb0.xy = greaterThanEqual(vs_TEXCOORD1.xyxx, _ClipRect.xyxx).xy;
    u_xlatb0.zw = greaterThanEqual(_ClipRect.zzzw, vs_TEXCOORD1.xxxy).zw;
    u_xlat0 = mix(vec4(0.0, 0.0, 0.0, 0.0), vec4(1.0, 1.0, 1.0, 1.0), vec4(u_xlatb0));
    u_xlat0.xy = u_xlat0.zw * u_xlat0.xy;
    u_xlat0.x = u_xlat0.y * u_xlat0.x;
    u_xlat10_1 = nativeSample(texture0, vs_TEXCOORD0.xy);
    u_xlat1 = u_xlat10_1 + _TextureSampleAdd;
    u_xlat1 = u_xlat1 * vs_COLOR0;
    u_xlat4.x = u_xlat1.w * u_xlat0.x + -0.00100000005;
    u_xlat0.x = u_xlat0.x * u_xlat1.w;
    SV_Target0.w = u_xlat0.x;
    u_xlatb0.x = u_xlat4.x<0.0;
    if((int(u_xlatb0.x) * int(0xffffffffu))!=0){discard;}
    u_xlat0.x = _Time.y * 0.150000006;
    u_xlatb0.x = u_xlat0.x>=(-u_xlat0.x);
    u_xlat0.xy = (u_xlatb0.x) ? vec2(0.150000006, 6.66666651) : vec2(-0.150000006, -6.66666651);
    u_xlat4.x = u_xlat0.y * _Time.y;
    u_xlat4.x = fract(u_xlat4.x);
    u_xlat0.x = u_xlat0.x * u_xlat4.x + 2.75;
    u_xlat4.xy = vs_TEXCOORD0.xy + vec2(0.5, 4.5);
    u_xlat4.x = u_xlat4.y * u_xlat4.x;
    u_xlat0.x = u_xlat4.x * 0.0199999996 + u_xlat0.x;
    u_xlat0.x = sin(u_xlat0.x);
    u_xlat2 = u_xlat0.xxxx * vec4(6490000.0, 12980000.0, 6500000.0, 13000000.0);
    u_xlat0.xy = u_xlat0.xx * vec2(6510000.0, 13020000.0);
    u_xlatb3 = greaterThanEqual(u_xlat2.yyww, (-u_xlat2.yyww));
    u_xlat3.x = (u_xlatb3.x) ? float(2.0) : float(-2.0);
    u_xlat3.y = (u_xlatb3.y) ? float(0.5) : float(-0.5);
    u_xlat3.z = (u_xlatb3.z) ? float(2.0) : float(-2.0);
    u_xlat3.w = (u_xlatb3.w) ? float(0.5) : float(-0.5);
    u_xlat8.xy = u_xlat2.xz * u_xlat3.yw;
    u_xlat8.xy = fract(u_xlat8.xy);
    u_xlat8.xy = u_xlat3.xz * u_xlat8.xy + vec2(-1.0, -1.0);
    SV_Target0.xy = u_xlat8.xy * vec2(Intensity) + u_xlat1.xy;
    u_xlatb4 = u_xlat0.y>=(-u_xlat0.y);
    u_xlat4.xy = (bool(u_xlatb4)) ? vec2(2.0, 0.5) : vec2(-2.0, -0.5);
    u_xlat0.x = u_xlat4.y * u_xlat0.x;
    u_xlat0.x = fract(u_xlat0.x);
    u_xlat0.x = u_xlat4.x * u_xlat0.x + -1.0;
    SV_Target0.z = u_xlat0.x * Intensity + u_xlat1.z;
    return;
}

