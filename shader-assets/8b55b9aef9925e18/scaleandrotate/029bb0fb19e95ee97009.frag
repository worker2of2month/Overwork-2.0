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
uniform 	float VerMult;
uniform 	float HorMult;
uniform 	float Rotation;
uniform 	float xPivot;
uniform 	float yPivot;
uniform  sampler2D texture0;
in  vec4 vs_COLOR0;
in  vec2 vs_TEXCOORD0;
layout(location = 0) out vec4 SV_Target0;
vec3 u_xlat0;
bvec2 u_xlatb0;
vec4 u_xlat1;
vec4 u_xlat10_1;
vec2 u_xlat2;
float u_xlat6;
bvec2 u_xlatb6;
vec2 u_xlat7;
void main()
{
    u_xlat0.x = Rotation * 0.0174532924;
    u_xlat1.x = cos(u_xlat0.x);
    u_xlat0.x = sin(u_xlat0.x);
    u_xlat1.yz = u_xlat0.xx;
    u_xlat0.xyz = u_xlat1.xyz * vec3(0.5, -0.5, 0.5) + vec3(0.5, 0.5, 0.5);
    u_xlat0.xyz = u_xlat0.xyz * vec3(2.0, 2.0, 2.0) + vec3(-1.0, -1.0, -1.0);
    u_xlat1.x = _MainTex_TexelSize.z * xPivot;
    u_xlat1.y = _MainTex_TexelSize.w * yPivot;
    u_xlat7.xy = vs_TEXCOORD0.xy * _MainTex_TexelSize.zw + (-u_xlat1.xy);
    u_xlat2.x = dot(u_xlat7.xy, u_xlat0.xz);
    u_xlat2.y = dot(u_xlat7.yx, u_xlat0.xy);
    u_xlat0.xy = u_xlat1.xy + u_xlat2.xy;
    u_xlat0.xy = u_xlat0.xy * _MainTex_TexelSize.xy + vec2(-0.5, -0.5);
    u_xlat0.xy = u_xlat0.xy / vec2(HorMult, VerMult);
    u_xlat0.xy = u_xlat0.xy + vec2(0.5, 0.5);
    u_xlat0.xy = u_xlat0.xy * _MainTex_TexelSize.zw;
    u_xlat0.xy = floor(u_xlat0.xy);
    u_xlat0.xy = u_xlat0.xy + vec2(0.5, 0.5);
    u_xlat0.xy = u_xlat0.xy / _MainTex_TexelSize.zw;
    u_xlat10_1 = nativeSample(texture0, u_xlat0.xy);
    u_xlat1 = u_xlat10_1 + _TextureSampleAdd;
    u_xlat6 = u_xlat1.w * vs_COLOR0.w + -0.00100000005;
    u_xlat1 = u_xlat1 * vs_COLOR0;
    u_xlatb6.x = u_xlat6<0.0;
    if((int(u_xlatb6.x) * int(0xffffffffu))!=0){discard;}
    u_xlatb6.xy = lessThan(u_xlat0.xyxy, vec4(0.0, 0.0, 0.0, 0.0)).xy;
    u_xlatb0.xy = lessThan(vec4(1.0, 1.0, 0.0, 0.0), u_xlat0.xyxx).xy;
    u_xlatb0.x = u_xlatb0.x || u_xlatb6.x;
    u_xlatb0.y = u_xlatb0.y || u_xlatb6.y;
    u_xlatb0.x = u_xlatb0.y || u_xlatb0.x;
    SV_Target0.w = (u_xlatb0.x) ? 0.0 : u_xlat1.w;
    SV_Target0.xyz = u_xlat1.xyz;
    return;
}

