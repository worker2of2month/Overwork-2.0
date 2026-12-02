#version 330 core
#define hlslcc_mtx4x4unity_ObjectToWorld mat4(1.0)
uniform mat4 mvp;
#define hlslcc_mtx4x4unity_MatrixVP mvp
uniform 	vec4 _MainTex_ST;
uniform 	float Width;
uniform 	float old_x;
in  vec4 vertexPosition;
in  vec4 vertexColor;
in vec2 vertexTexCoord;
uniform float nativeFlipY;
#define in_TEXCOORD0 vec2(vertexTexCoord.x, mix(vertexTexCoord.y,1.0-vertexTexCoord.y,nativeFlipY))
out vec4 vs_COLOR0;
out vec2 vs_TEXCOORD0;
out vec4 vs_TEXCOORD1;
vec4 u_xlat0;
vec4 u_xlat1;
float u_xlat2;
void main()
{
    u_xlat0.x = max(abs(Width), 3.0);
    u_xlat2 = u_xlat0.x + -1.0;
    u_xlat2 = u_xlat2 * old_x;
    u_xlat0.x = vertexPosition.x * u_xlat0.x + u_xlat2;
    u_xlat1 = vertexPosition.yyyy * hlslcc_mtx4x4unity_ObjectToWorld[1];
    u_xlat1 = hlslcc_mtx4x4unity_ObjectToWorld[0] * u_xlat0.xxxx + u_xlat1;
    vs_TEXCOORD1.x = u_xlat0.x;
    u_xlat0 = hlslcc_mtx4x4unity_ObjectToWorld[2] * vertexPosition.zzzz + u_xlat1;
    u_xlat0 = u_xlat0 + hlslcc_mtx4x4unity_ObjectToWorld[3];
    u_xlat1 = u_xlat0.yyyy * hlslcc_mtx4x4unity_MatrixVP[1];
    u_xlat1 = hlslcc_mtx4x4unity_MatrixVP[0] * u_xlat0.xxxx + u_xlat1;
    u_xlat1 = hlslcc_mtx4x4unity_MatrixVP[2] * u_xlat0.zzzz + u_xlat1;
    gl_Position = hlslcc_mtx4x4unity_MatrixVP[3] * u_xlat0.wwww + u_xlat1;
    vs_COLOR0 = vertexColor;
    vs_TEXCOORD0.xy = in_TEXCOORD0.xy * _MainTex_ST.xy + _MainTex_ST.zw;
    vs_TEXCOORD1.yzw = vertexPosition.yzw;
    return;
}

