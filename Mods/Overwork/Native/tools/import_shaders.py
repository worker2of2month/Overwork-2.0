"""Import desktop OpenGL shader variants from local 0.6.6 LTS 1 bundles.

Requires UnityPy 1.25.4. Pass one or more Shaders directories and --output
pointing at shader-assets beside UTPRmaster. Original bundles remain untouched.
"""
import argparse
import hashlib
from pathlib import Path
import re

import UnityPy


PROGRAM = re.compile(r'SubProgram "glcore\s*"\s*\{\s*(?:Keywords\s*\{([^}]*)\}\s*)?"(#ifdef VERTEX[^"]+)"')


def fingerprint(source):
    value = 14695981039346656037
    for byte in source:
        value = ((value ^ byte) * 1099511628211) & ((1 << 64) - 1)
    return f"{value:016x}"


def adapt(code, vertex):
    lines = code.strip().splitlines()
    if not lines[0].startswith("#version ") or lines[-1] != "#endif":
        raise ValueError("unexpected GLSL program layout")
    code = "\n".join(lines[1:-1])
    code = re.sub(r'^#extension GL_ARB_explicit_attrib_location[^\n]*\n', '', code, flags=re.M)
    code = re.sub(r'^#ifdef GL_ARB_shader_bit_encoding\s*#extension[^\n]*\s*#endif\s*', '', code, flags=re.M)
    code = re.sub(r'\b_MainTex\b', 'texture0', code)
    if vertex:
        code = re.sub(r'uniform\s+vec4\s+hlslcc_mtx4x4unity_ObjectToWorld\[4\];',
                      '#define hlslcc_mtx4x4unity_ObjectToWorld mat4(1.0)', code)
        code = re.sub(r'uniform\s+vec4\s+hlslcc_mtx4x4unity_MatrixVP\[4\];',
                      'uniform mat4 mvp;\n#define hlslcc_mtx4x4unity_MatrixVP mvp', code)
        code = code.replace('in_POSITION0', 'vertexPosition').replace('in_COLOR0', 'vertexColor')
        code = re.sub(r'in\s+vec2\s+in_TEXCOORD0;',
                      'in vec2 vertexTexCoord;\nuniform float nativeFlipY;\n'
                      '#define in_TEXCOORD0 vec2(vertexTexCoord.x, mix(vertexTexCoord.y,1.0-vertexTexCoord.y,nativeFlipY))',
                      code)
    else:
        # The source uses Unity UVs (bottom-left) for its calculations. Convert
        # at sampling time. Render textures and regular sprite images differ in Y.
        code = re.sub(r'\btexture\((\w+),\s*([A-Za-z_][\w.]*)\)',
                      lambda m: f'nativeSample(texture0, {m[2]})' if m[1]=="texture0" else
                      f'texture({m[1]}, nativeUV({m[2]}, 1.0))', code)
        code = ('uniform float nativeFlipY;\nuniform int nativeUseOverride;\nuniform sampler2D nativePrimaryOverride;\n'
                'vec4 nativeSample(sampler2D original,vec2 uv) {\n'
                'if(nativeUseOverride!=0) return texture(nativePrimaryOverride,vec2(uv.x,1.0-uv.y));\n'
                'return texture(original,vec2(uv.x,mix(uv.y,1.0-uv.y,nativeFlipY))); }\n'
                'vec2 nativeUV(vec2 uv,float flip) { '
                'return vec2(uv.x,mix(uv.y,1.0-uv.y,flip)); }\n' + code)
    return '#version 330 core\n' + code + '\n'


def save_stage(directory, name, code):
    digest = hashlib.sha256(code.encode()).hexdigest()[:20]
    leaf = f"{digest}.{name}"
    (directory / leaf).write_bytes(code.encode())
    return leaf


def convert(reader, folder):
    shader = reader.read()
    manifest = []
    for prop in shader.m_ParsedForm.m_PropInfo.m_Props:
        kind = ["color", "vector", "float", "float", "texture", "int"][prop.m_Type]
        default = [getattr(prop, f"m_DefValue_{i}_") for i in range(4)]
        if kind == "texture":
            values = [prop.m_DefTexture.m_DefaultName or "white"]
        else:
            values = default if kind in ("color", "vector") else default[:1]
        manifest.append("property " + " ".join(map(str, [kind, prop.m_Name, *values])))
    variants = {}
    for keywords, program in PROGRAM.findall(shader.export()):
        keys = tuple(sorted(re.findall(r'"([^"]+)"', keywords)))
        v, f = program.removeprefix("#ifdef VERTEX\n").split("#ifdef FRAGMENT\n", 1)
        stages = (adapt(v, True), adapt(f, False))
        if keys in variants and stages != variants[keys]:
            raise ValueError("multiple different passes for the same keyword set")
        variants[keys] = stages
    if () not in variants:
        raise ValueError("no base OpenGL Core vertex/fragment pair")
    folder.mkdir(parents=True, exist_ok=True)
    used_stages = set()
    for keys, (vertex, fragment) in sorted(variants.items()):
        vs = save_stage(folder, "vert", vertex)
        fs = save_stage(folder, "frag", fragment)
        used_stages.update((vs, fs))
        manifest.append(" ".join(["variant", vs, fs, *keys]))
    metadata = folder / "shader.meta"
    temporary = metadata.with_suffix(".new")
    temporary.write_text("\n".join(manifest) + "\n", encoding="utf8")
    temporary.replace(metadata)
    # Prune only old generated stages whose file names match their content hashes.
    for path in folder.iterdir():
        if path.name in used_stages or not re.fullmatch(r"[0-9a-f]{20}\.(vert|frag)", path.name):
            continue
        if hashlib.sha256(path.read_bytes()).hexdigest().startswith(path.stem):
            path.unlink()


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("roots", nargs="+", type=Path)
    cli.add_argument("--output", required=True, type=Path)
    args = cli.parse_args()
    count = 0
    for root in args.roots:
        if not root.is_dir():
            cli.error(f"missing shader directory: {root}")
        for path in sorted(root.glob("*/linux")):
            bundle = UnityPy.load(str(path))
            dest = args.output / fingerprint(path.read_bytes())
            for asset, reader in sorted(bundle.container.items(), key=lambda item: item[0]):
                if reader.type.name != "Shader":
                    continue
                name = Path(asset).stem.lower()
                if name in ("", ".", ".."):
                    raise ValueError(f"invalid shader asset name: {asset}")
                try:
                    convert(reader, dest / name)
                except ValueError as error:
                    raise ValueError(f"{path} / {name}: {error}") from error
                count += 1
    print(f"Imported {count} shaders into {args.output}")


if __name__ == "__main__":
    main()
