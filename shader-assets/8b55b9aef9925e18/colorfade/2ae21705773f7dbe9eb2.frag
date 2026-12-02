#version 330 core
uniform float nativeFlipY;
uniform int nativeUseOverride;
uniform sampler2D nativePrimaryOverride;
vec4 nativeSample(sampler2D original,vec2 uv) {
if(nativeUseOverride!=0) return texture(nativePrimaryOverride,vec2(uv.x,1.0-uv.y));
return texture(original,vec2(uv.x,mix(uv.y,1.0-uv.y,nativeFlipY))); }
vec2 nativeUV(vec2 uv,float flip) { return vec2(uv.x,mix(uv.y,1.0-uv.y,flip)); }
uniform 	vec4 _TextureSampleAdd;
uniform 	vec4 _ClipRect;
uniform 	float Red;
uniform 	float Green;
uniform 	float Blue;
uniform 	float Intensity;
uniform  sampler2D texture0;
in  vec4 vs_COLOR0;
in  vec2 vs_TEXCOORD0;
in  vec4 vs_TEXCOORD1;
layout(location = 0) out vec4 SV_Target0;
vec4 u_xlat0;
vec4 u_xlat10_0;
bvec4 u_xlatb0;
vec4 u_xlat1;
float u_xlat6;
void main()
{
    u_xlat10_0 = nativeSample(texture0, vs_TEXCOORD0.xy);
    u_xlat0 = u_xlat10_0 + _TextureSampleAdd;
    u_xlat1.xyz = u_xlat0.xyw * vs_COLOR0.xyw;
    u_xlat6 = u_xlat1.y + u_xlat1.x;
    u_xlat6 = u_xlat0.z * vs_COLOR0.z + u_xlat6;
    u_xlat6 = u_xlat6 * 0.333333343;
    u_xlat1.xyw = vec3(u_xlat6) * vec3(Red, Green, Blue);
    u_xlat0.xyz = u_xlat0.xyz * vs_COLOR0.xyz + (-u_xlat1.xyw);
    SV_Target0.xyz = vec3(vec3(Intensity, Intensity, Intensity)) * u_xlat0.xyz + u_xlat1.xyw;
    u_xlatb0.xy = greaterThanEqual(vs_TEXCOORD1.xyxx, _ClipRect.xyxx).xy;
    u_xlatb0.zw = greaterThanEqual(_ClipRect.zzzw, vs_TEXCOORD1.xxxy).zw;
    u_xlat0 = mix(vec4(0.0, 0.0, 0.0, 0.0), vec4(1.0, 1.0, 1.0, 1.0), vec4(u_xlatb0));
    u_xlat0.xy = u_xlat0.zw * u_xlat0.xy;
    u_xlat0.x = u_xlat0.y * u_xlat0.x;
    SV_Target0.w = u_xlat0.x * u_xlat1.z;
    return;
}

