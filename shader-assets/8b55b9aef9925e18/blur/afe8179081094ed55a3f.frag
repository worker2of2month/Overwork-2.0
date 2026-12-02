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
uniform 	int Intensity;
uniform  sampler2D texture0;
in  vec4 vs_COLOR0;
in  vec2 vs_TEXCOORD0;
in  vec4 vs_TEXCOORD1;
layout(location = 0) out vec4 SV_Target0;
vec4 u_xlat0;
int u_xlati0;
bvec4 u_xlatb0;
vec4 u_xlat1;
int u_xlati2;
vec4 u_xlat3;
int u_xlati4;
vec4 u_xlat5;
vec4 u_xlat10_5;
float u_xlat6;
int u_xlati6;
float u_xlat8;
bool u_xlatb8;
float u_xlat10;
bool u_xlatb10;
vec2 u_xlat12;
vec2 u_xlat14;
void main()
{
    u_xlati0 = 0 - Intensity;
    u_xlati6 = Intensity << 1;
    u_xlati6 = u_xlati6 + 1;
    u_xlati6 = u_xlati6 * u_xlati6;
    u_xlat6 = float(u_xlati6);
    u_xlat12.xy = vs_TEXCOORD0.xy;
    u_xlat1.x = float(0.0);
    u_xlat1.y = float(0.0);
    u_xlat1.z = float(0.0);
    u_xlat1.w = float(0.0);
    for(int u_xlati_loop_1 = u_xlati0 ; Intensity>=u_xlati_loop_1 ; u_xlati_loop_1++)
    {
        u_xlat8 = float(u_xlati_loop_1);
        u_xlat8 = u_xlat8 / _MainTex_TexelSize.z;
        u_xlat14.xy = u_xlat12.xy;
        u_xlat3 = u_xlat1;
        u_xlati4 = u_xlati0;
        while(true){
            u_xlatb10 = Intensity<u_xlati4;
            if(u_xlatb10){break;}
            u_xlat5.x = u_xlat8 + u_xlat14.x;
            u_xlat10 = float(u_xlati4);
            u_xlat10 = u_xlat10 / _MainTex_TexelSize.w;
            u_xlat5.y = u_xlat14.y + u_xlat10;
            u_xlat10_5 = nativeSample(texture0, u_xlat5.xy);
            u_xlat5 = u_xlat10_5 + _TextureSampleAdd;
            u_xlat5 = u_xlat5 * vs_COLOR0;
            u_xlat5 = u_xlat5 / vec4(u_xlat6);
            u_xlat3 = u_xlat5 + u_xlat3;
            u_xlati4 = u_xlati4 + 1;
            u_xlat14.xy = vs_TEXCOORD0.xy;
        }
        u_xlat12.xy = u_xlat14.xy;
        u_xlat1 = u_xlat3;
    }
    SV_Target0.xyz = u_xlat1.xyz;
    u_xlatb0.xy = greaterThanEqual(vs_TEXCOORD1.xyxx, _ClipRect.xyxx).xy;
    u_xlatb0.zw = greaterThanEqual(_ClipRect.zzzw, vs_TEXCOORD1.xxxy).zw;
    u_xlat0 = mix(vec4(0.0, 0.0, 0.0, 0.0), vec4(1.0, 1.0, 1.0, 1.0), vec4(u_xlatb0));
    u_xlat0.xy = u_xlat0.zw * u_xlat0.xy;
    u_xlat0.x = u_xlat0.y * u_xlat0.x;
    u_xlat6 = u_xlat0.x * u_xlat1.w;
    u_xlat0.x = u_xlat1.w * u_xlat0.x + -0.00100000005;
    u_xlatb0.x = u_xlat0.x<0.0;
    if((int(u_xlatb0.x) * int(0xffffffffu))!=0){discard;}
    SV_Target0.w = u_xlat6;
    return;
}

