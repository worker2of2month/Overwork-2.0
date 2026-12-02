-- CTest runs this script with a writable, isolated --mod directory.
local folder = "Shaders/NativeShaderTest"
if not Misc.DirExists("Shaders") then assert(Misc.CreateDir("Shaders")) end
if not Misc.DirExists(folder) then assert(Misc.CreateDir(folder)) end
local source = [[#version 330 core
in vec2 fragTexCoord;
in vec4 fragColor;
uniform sampler2D texture0;
uniform float intensity;
uniform vec4 tint;
out vec4 finalColor;
void main() {
    vec4 v = texture(texture0,fragTexCoord)*fragColor;
#ifdef INVERT
    v.rgb = vec3(1.0) - v.rgb;
#endif
    finalColor = mix(v,tint,intensity);
}
]]
local file = Misc.OpenFile(folder.."/tint.frag", "w")
file.Write(source, false)

local a, b = CreateSprite("empty"), CreateSprite("empty")
local shader = a.shader
assert(shader == a.shader and shader ~= b.shader)
assert(not shader.isactive and not Misc.ScreenShader.isactive)
shader.Set("NativeShaderTest", "tint")
assert(shader.isactive and not b.shader.isactive and shader.HasProperty("intensity"))
shader.SetFloat("intensity", .5)
assert(shader.GetFloat("intensity") == .5)
shader.SetColor("tint", {1,.25,.5})
assert(shader.GetColor("tint")[4] == 1)
shader.EnableKeyword("INVERT")
shader.DisableKeyword("INVERT")
assert(shader.GetFloat("intensity") == .5)
shader.SetWrapMode("mirror",1)
shader.SetWrapMode("repeat",2)
assert(not pcall(shader.SetWrapMode,"invalid"))
shader.SetInt("count",7)
assert(shader.GetInt("count") == 7)
shader.SetVector("vec",{1,2,3,4})
local v = shader.GetVector("vec")
assert(v[1]==4 and v[2]==1 and v[3]==2 and v[4]==3)
shader.SetFloatArray("weights",{.25,.5,.25})
assert(shader.GetFloatArray("weights")[2] == .5)
shader.SetColorArray("colors",{{.5,0,0},{0,1,1,.5}})
assert(shader.GetColorArray("colors")[2][4] == .5)
shader.SetVectorArray("vectors",{{1,2,3,4},{5,6,7,8}})
assert(shader.GetVectorArray("vectors")[2][1] == 8)
local m=shader.Matrix({1,0,0,0},{0,2,0,0},{0,0,3,0},{0,0,0,1})
shader.SetMatrix("matrix",m)
m[1][1]=8
assert(shader.GetMatrix("matrix")[1][1]==1)
shader.SetMatrixArray("matrices",{m,m})
assert(shader.GetMatrixArray("matrices")[1][1][1]==8)
assert(not pcall(shader.GetFloat,"nonexistent"))
assert(not pcall(shader.SetTexture,"map","no-such-sprite"))
assert(not pcall(shader.Set,"missing-bundle","shader"))
assert(not shader.isactive)
Misc.ScreenShader.Set("NativeShaderTest","tint")
assert(Misc.ScreenShader.isactive)
Misc.ScreenShader.SetColor("tint",{1,0,0,1})
Misc.ScreenShader.SetFloat("intensity",1)
