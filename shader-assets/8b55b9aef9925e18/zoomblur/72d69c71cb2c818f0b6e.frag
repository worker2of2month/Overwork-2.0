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
uniform 	float Intensity;
uniform 	int Neatness;
uniform 	float CenterX;
uniform 	float CenterY;
uniform  sampler2D texture0;
in  vec4 vs_COLOR0;
in  vec2 vs_TEXCOORD0;
in  vec4 vs_TEXCOORD1;
layout(location = 0) out vec4 SV_Target0;
vec4 u_xlat0;
int u_xlati0;
bvec4 u_xlatb0;
float u_xlat1;
vec4 u_xlat2;
vec4 u_xlat3;
vec4 u_xlat10_3;
vec2 u_xlat4;
int u_xlati5;
vec2 u_xlat9;
bool u_xlatb9;
float u_xlat12;
int u_xlati12;
void main()
{
    u_xlati0 = Neatness + int(0xFFFFFFFFu);
    u_xlat4.xy = vs_TEXCOORD0.xy + (-vec2(CenterX, CenterY));
    u_xlati12 = max(u_xlati0, 1);
    u_xlat12 = float(u_xlati12);
    u_xlat1 = float(Neatness);
    u_xlat2.x = float(0.0);
    u_xlat2.y = float(0.0);
    u_xlat2.z = float(0.0);
    u_xlat2.w = float(0.0);
    for(int u_xlati_loop_1 = 0 ; u_xlati0>=u_xlati_loop_1 ; u_xlati_loop_1++)
    {
        u_xlat9.x = float(u_xlati_loop_1);
        u_xlat9.x = u_xlat9.x * (-Intensity);
        u_xlat9.x = u_xlat9.x / u_xlat12;
        u_xlat9.x = u_xlat9.x * 0.00999999978 + 1.0;
        u_xlat9.xy = u_xlat4.xy * u_xlat9.xx + vec2(CenterX, CenterY);
        u_xlat10_3 = nativeSample(texture0, u_xlat9.xy);
        u_xlat3 = u_xlat10_3 + _TextureSampleAdd;
        u_xlat3 = u_xlat3 * vs_COLOR0;
        u_xlat3 = u_xlat3 / vec4(u_xlat1);
        u_xlat2 = u_xlat3 + u_xlat2;
    }
    SV_Target0.xyz = u_xlat2.xyz;
    u_xlatb0.xy = greaterThanEqual(vs_TEXCOORD1.xyxx, _ClipRect.xyxx).xy;
    u_xlatb0.zw = greaterThanEqual(_ClipRect.zzzw, vs_TEXCOORD1.xxxy).zw;
    u_xlat0 = mix(vec4(0.0, 0.0, 0.0, 0.0), vec4(1.0, 1.0, 1.0, 1.0), vec4(u_xlatb0));
    u_xlat0.xy = u_xlat0.zw * u_xlat0.xy;
    u_xlat0.x = u_xlat0.y * u_xlat0.x;
    u_xlat4.x = u_xlat0.x * u_xlat2.w;
    u_xlat0.x = u_xlat2.w * u_xlat0.x + -0.00100000005;
    u_xlatb0.x = u_xlat0.x<0.0;
    if((int(u_xlatb0.x) * int(0xffffffffu))!=0){discard;}
    SV_Target0.w = u_xlat4.x;
    return;
}

