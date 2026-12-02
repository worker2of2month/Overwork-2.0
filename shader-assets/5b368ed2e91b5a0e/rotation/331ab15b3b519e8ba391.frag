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
uniform 	float Rotation;
uniform 	float xPivot;
uniform 	float yPivot;
uniform  sampler2D texture0;
in  vec4 vs_COLOR0;
in  vec2 vs_TEXCOORD0;
in  vec4 vs_TEXCOORD1;
layout(location = 0) out vec4 SV_Target0;
vec4 u_xlat0;
bvec4 u_xlatb0;
vec4 u_xlat1;
vec4 u_xlat10_1;
bvec2 u_xlatb1;
vec3 u_xlat2;
vec3 u_xlat3;
bvec2 u_xlatb3;
float u_xlat9;
bool u_xlatb9;
void main()
{
    u_xlatb0.xy = greaterThanEqual(vs_TEXCOORD1.xyxx, _ClipRect.xyxx).xy;
    u_xlatb0.zw = greaterThanEqual(_ClipRect.zzzw, vs_TEXCOORD1.xxxy).zw;
    u_xlat0 = mix(vec4(0.0, 0.0, 0.0, 0.0), vec4(1.0, 1.0, 1.0, 1.0), vec4(u_xlatb0));
    u_xlat0.xy = u_xlat0.zw * u_xlat0.xy;
    u_xlat0.x = u_xlat0.y * u_xlat0.x;
    u_xlat3.x = Rotation * 0.0174532924;
    u_xlat1.x = sin(u_xlat3.x);
    u_xlat2.x = cos(u_xlat3.x);
    u_xlat2.yz = u_xlat1.xx;
    u_xlat3.xyz = u_xlat2.xyz * vec3(0.5, -0.5, 0.5) + vec3(0.5, 0.5, 0.5);
    u_xlat3.xyz = u_xlat3.xyz * vec3(2.0, 2.0, 2.0) + vec3(-1.0, -1.0, -1.0);
    u_xlat1.xy = _MainTex_TexelSize.zw * vec2(xPivot, yPivot);
    u_xlat1.xy = vs_TEXCOORD0.xy * _MainTex_TexelSize.zw + (-u_xlat1.xy);
    u_xlat2.x = dot(u_xlat1.xy, u_xlat3.xz);
    u_xlat2.y = dot(u_xlat1.yx, u_xlat3.xy);
    u_xlat3.xy = vec2(xPivot, yPivot) * _MainTex_TexelSize.zw + u_xlat2.xy;
    u_xlat3.xy = u_xlat3.xy * _MainTex_TexelSize.xy;
    u_xlat10_1 = nativeSample(texture0, u_xlat3.xy);
    u_xlat1 = u_xlat10_1 + _TextureSampleAdd;
    u_xlat1 = u_xlat1 * vs_COLOR0;
    u_xlat9 = u_xlat1.w * u_xlat0.x + -0.00100000005;
    u_xlat0.x = u_xlat0.x * u_xlat1.w;
    SV_Target0.xyz = u_xlat1.xyz;
    u_xlatb9 = u_xlat9<0.0;
    if((int(u_xlatb9) * int(0xffffffffu))!=0){discard;}
    u_xlatb1.xy = lessThan(u_xlat3.xyxx, vec4(0.0, 0.0, 0.0, 0.0)).xy;
    u_xlatb3.xy = lessThan(vec4(1.0, 1.0, 0.0, 0.0), u_xlat3.xyxx).xy;
    u_xlatb3.x = u_xlatb3.x || u_xlatb1.x;
    u_xlatb3.y = u_xlatb3.y || u_xlatb1.y;
    u_xlatb3.x = u_xlatb3.y || u_xlatb3.x;
    SV_Target0.w = (u_xlatb3.x) ? 0.0 : u_xlat0.x;
    return;
}

