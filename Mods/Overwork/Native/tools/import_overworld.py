"""Импорт карт из каталога *_Data версии 0.6.6 LTS 1.

python -m pip install UnityPy==1.25.4 numpy
python import_overworld.py "путь/к/игре_Data" "каталог/программы/ow-assets"

Формат вывода содержит текстовые .map (координаты в пикселях, начало снизу
слева) и PNG из спрайтов установки. Исходные файлы остаются на месте.
"""
import argparse
from collections import deque
import math
from pathlib import Path
import struct
import xml.etree.ElementTree as ET

import UnityPy
import numpy as np
from PIL import Image
from UnityPy.helpers.MeshHelper import MeshHandler


def quote(value):
    return '"' + value.replace('\\', '\\\\').replace('"', '\\"') + '"'


def read_string(data, start=0):
    size = struct.unpack_from("<I", data, start)[0]
    begin = start + 4
    return data[begin:begin + size].decode("utf8"), (begin + size + 3) & ~3


def extract_intro(data_dir, index, output):
    env = UnityPy.load(str(data_dir / f"level{index}"))
    for obj in env.objects:
        if obj.type.name != "MonoBehaviour":
            continue
        component = obj.read(check_read=False)
        if not component.m_Script.path_id or component.m_Script.read().m_ClassName != "IntroManager":
            continue
        raw = obj.get_raw_data()
        _, pos = read_string(raw, 28)
        columns = []
        for _ in range(4):
            count, = struct.unpack_from("<I", raw, pos)
            pos += 4
            values = []
            for _ in range(count):
                value, pos = read_string(raw, pos)
                values.append(value)
            columns.append(values)
        if not columns[0] or len({len(values) for values in columns}) != 1:
            raise ValueError("Inconsistent IntroManager page arrays")
        root = ET.Element("intro")
        for image, text, effect, direct in zip(*columns):
            page = ET.SubElement(root, "page", image=image)
            if effect:
                page.set("effect", effect)
            if direct:
                page.set("direct", direct)
            page.text = text
        ET.indent(root)
        ET.ElementTree(root).write(output, encoding="utf-8", xml_declaration=True)
        return
    raise ValueError("Missing IntroManager in Intro scene")


def transform(t, parent):
    q = t.m_LocalRotation
    angle = math.atan2(2 * (q.w * q.z + q.x * q.y), 1 - 2 * (q.y ** 2 + q.z ** 2))
    c, s = math.cos(angle), math.sin(angle)
    px, py = t.m_LocalPosition.x, t.m_LocalPosition.y
    sx, sy = t.m_LocalScale.x, t.m_LocalScale.y
    a,b,c0,d,x,y = parent
    return (sx*(a*c+c0*s), sx*(b*c+d*s), sy*(-a*s+c0*c), sy*(-b*s+d*c),
            x+a*px+c0*py, y+b*px+d*py)


def mesh_image(info, matrix):
    """Bake orthogonal Tiled quads from the scene's own mesh and UV atlas."""
    mesh = MeshHandler(info["MeshFilter"].m_Mesh.read())
    mesh.process()
    renderer = info["MeshRenderer"]
    mat = renderer.m_Materials[0].read()
    texture = dict(mat.m_SavedProperties.m_TexEnvs)["_MainTex"].m_Texture.read().image.convert("RGBA")
    a,b,c,d,tx,ty = matrix
    points = [(round(tx+a*x+c*y),round(ty+b*x+d*y)) for x,y,*_ in mesh.m_Vertices]
    left, right = min(x for x,y in points), max(x for x,y in points)
    low, high = min(y for x,y in points), max(y for x,y in points)
    if right<=left or high<=low:
        return None
    canvas = np.zeros((high-low,right-left,4),dtype=np.uint8)
    atlas = np.asarray(texture)
    for faces in mesh.get_triangles():
        for face in faces:
            coords = np.array([(points[i][0]-left,high-points[i][1]) for i in face],dtype=float)
            uv = np.array([(mesh.m_UV0[i][0],1-mesh.m_UV0[i][1]) for i in face])
            xmin,ymin = coords.min(axis=0).astype(int)
            xmax,ymax = coords.max(axis=0).astype(int)
            a,b = coords[1]-coords[0],coords[2]-coords[0]
            det = a[0]*b[1]-a[1]*b[0]
            if not det:
                continue
            y,x = np.mgrid[ymin:ymax,xmin:xmax]
            px,py = x+.5-coords[0,0],y+.5-coords[0,1]
            u,v = (px*b[1]-py*b[0])/det,(a[0]*py-a[1]*px)/det
            inside = (u>=-1e-6) & (v>=-1e-6) & (u+v<=1.000001)
            texcoords = uv[0] + u[inside,None]*(uv[1]-uv[0]) + v[inside,None]*(uv[2]-uv[0])
            tx = np.clip((texcoords[:,0]*texture.width).astype(int),0,texture.width-1)
            ty = np.clip((texcoords[:,1]*texture.height).astype(int),0,texture.height-1)
            canvas[y[inside],x[inside]] = atlas[ty,tx]
    return Image.fromarray(canvas),left,low


def animation_records(name, raw):
    _, pos = read_string(raw, 28)
    direction, = struct.unpack_from("<i", raw, pos)
    initial, pos = read_string(raw, pos+4)
    header, pos = read_string(raw, pos)
    count, = struct.unpack_from("<i", raw, pos)
    pos += 4
    rows = [f"animator {quote(name)} {direction} {quote(initial)} {quote(header)}"]
    for _ in range(count):
        clip, pos = read_string(raw, pos)
        sequence, pos = read_string(raw, pos)
        seconds, = struct.unpack_from("<f", raw, pos)
        pos += 4
        frames = sequence.replace(" ", "").strip("{}").split(",")
        rows.append(f"clip {quote(name)} {quote(clip)} {seconds:.9g} {len(frames)} " + " ".join(map(quote, frames)))
    return rows


def scene_sprite(sprite):
    image = sprite.image
    size = round(sprite.m_Rect.width), round(sprite.m_Rect.height)
    if image.size == size:
        return image
    render_data = sprite.m_RD
    if sprite.m_SpriteAtlas:
        atlas = sprite.m_SpriteAtlas.read()
        render_data = next(data for key, data in atlas.m_RenderDataMap if key == sprite.m_RenderDataKey)
    offset = render_data.textureRectOffset
    restored = Image.new("RGBA", size)
    restored.paste(image, (round(offset.x), size[1] - round(offset.y) - image.height))
    return restored


def extract_scene(data_dir, scene, index, output, player_animation):
    env = UnityPy.load(str(data_dir / f"level{index}"))
    objects = list(env.objects)
    components, transforms, actors, portals = {}, {}, {}, {}
    music = mod = None
    for ob in objects:
        kind = ob.type.name
        if kind in {"Transform", "RectTransform"}:
            obj = ob.read()
            transforms[ob.path_id] = obj
            components.setdefault(obj.m_GameObject.path_id, {})["transform"] = ob.path_id
        elif kind in {"MonoBehaviour", "SpriteRenderer", "BoxCollider2D", "PolygonCollider2D", "EdgeCollider2D", "MeshFilter", "MeshRenderer"}:
            obj = ob.read(check_read=False)
            if not getattr(obj, "m_Enabled", True) or not obj.m_GameObject.read().m_IsActive:
                continue
            ident = obj.m_GameObject.path_id
            info = components.setdefault(ident, {})
            info["name"] = obj.m_GameObject.read().m_Name
            if kind != "MonoBehaviour":
                info[kind] = obj
                continue
            script = obj.m_Script.read().m_ClassName
            if script == "CYFAnimator":
                info["animation"] = animation_records(info["name"], ob.get_raw_data())
                continue
            if script not in {"MapInfos", "EventOW", "TPHandler"}:
                continue
            # 2018.4 MonoBehaviour header ends with the aligned m_Name.
            raw = ob.get_raw_data()
            _, offset = read_string(raw, 28)
            value, offset = read_string(raw, offset)
            if script == "MapInfos":
                music = value
                mod, offset = read_string(raw, offset)
                kept, safe = struct.unpack_from("<I I", raw, offset)
            elif script == "TPHandler":
                tx, ty, direction, activated, no_fade_in, no_fade_out = struct.unpack_from("<ffiIII", raw, offset)
                if not activated:
                    portals[ident] = (value, tx, ty, direction, no_fade_in, no_fade_out)
            else:
                page, count = struct.unpack_from("<ii", raw, offset)
                triggers = [tuple(int(n) for n in struct.unpack_from("<ff", raw, offset + 8 + 8*i))
                            for i in range(count)]
                speed = struct.unpack_from("<f", raw, offset + 8 + 8*count)[0]
                actors[ident] = (value, page, speed, triggers)
    if music is None:
        return None

    def matrix(i):
        node = transforms[i]
        parent = node.m_Father.path_id
        return transform(node, matrix(parent) if parent else (1, 0, 0, 1, 0, 0))

    def depth(i):
        node = transforms[i]
        z = node.m_LocalPosition.z
        while node.m_Father.path_id:
            node = transforms[node.m_Father.path_id]
            z = node.m_LocalPosition.z + node.m_LocalScale.z * z
        return z

    lines = [f"map {quote(music)} {quote(mod)} {int(kept)} {int(safe)}", *player_animation]
    for ident, info in components.items():
        if "name" not in info or "transform" not in info:
            continue
        name = info["name"]
        a,b,c,d,x,y = matrix(info["transform"])
        z = depth(info["transform"])
        rect = transforms[info["transform"]]
        if name == "Background" and hasattr(rect, "m_SizeDelta"):
            lines.append(f"bounds {rect.m_SizeDelta.x * rect.m_LocalScale.x:.6f} {rect.m_SizeDelta.y * rect.m_LocalScale.x:.6f}")
        if ident in actors:
            script,page,speed,triggers = actors[ident]
            pairs = " ".join(f"{k} {v}" for k,v in triggers)
            lines.append(f"actor {quote(name)} {quote(script)} {x:.6f} {y:.6f} {page} {speed:.6f} {len(triggers)} {pairs} {z:.6f}")
            box = info.get("BoxCollider2D")
            local_box = (0, 0, 0, 0)
            if box:
                width, height = box.m_Size.x, box.m_Size.y
                if width == height == 0:
                    rect = transforms[info["transform"]]
                    width = rect.m_SizeDelta.x / rect.m_LocalScale.x * 100
                    height = rect.m_SizeDelta.y / rect.m_LocalScale.y * 100
                ox, oy = box.m_Offset.x, box.m_Offset.y
                if ox == oy == -1:
                    ox, oy = 0, height/2
                local_box = (100*ox, 100*oy, 50*width, 50*height)
                layer = box.m_GameObject.read().m_Layer
                shape = (a*ox+c*oy, b*ox+d*oy, a*width/2, b*width/2, c*height/2, d*height/2)
                lines.append(f"actorbox {quote(name)} {layer} {int(box.m_IsTrigger)} "
                             + " ".join(f"{value:.6f}" for value in shape))
            else:
                lines.append(f"actorbox {quote(name)} 0 0 0 0 0 0 0 0")
            if not np.allclose((a,b,c,d), (100,0,0,100), atol=1e-5):
                # Sprite.Scale(1, 1) sets the event's local scale to 100 on both axes.
                sx = math.hypot(a, b)
                angle = math.atan2(b, a) if sx else math.atan2(-c, d)
                sy = d*math.cos(angle) - c*math.sin(angle)
                shear = c*math.cos(angle) + d*math.sin(angle)
                pose = (sx/100, sy/100, math.degrees(angle), shear/100, *local_box)
                lines.append(f"actortransform {quote(name)} " + " ".join(format(v, ".9g") for v in pose))
            lines.extend(info.get("animation", []))
        if "MeshRenderer" in info and "MeshFilter" in info:
            baked = mesh_image(info,(a,b,c,d,x,y))
            if baked:
                image,left,low = baked
                filename = f"{scene}-mesh-{ident}.png"
                image.save(output / filename)
                lines.append(f'image {quote(name)} {quote(filename)} {left} {low} {image.width} {image.height} 0 0 {info["MeshRenderer"].m_SortingOrder} "" {z:.6f}')
        spr = info.get("SpriteRenderer")
        if spr and spr.m_Sprite.path_id:
            sprite = spr.m_Sprite.read()
            filename = f"{scene}-{ident}.png"
            scene_sprite(sprite).save(output / filename)
            wid = sprite.m_Rect.width * math.hypot(a,b) / sprite.m_PixelsToUnits
            hei = sprite.m_Rect.height * math.hypot(c,d) / sprite.m_PixelsToUnits
            piv = sprite.m_Pivot
            row = f"image {quote(name)} {quote(filename)} {x:.6f} {y:.6f} {wid:.6f} {hei:.6f} {piv.x} {piv.y} {spr.m_SortingOrder} {quote(sprite.m_Name)} {z:.6f}"
            parallax = "Parallax" in name and not rect.m_Father.path_id and hasattr(rect, "m_SizeDelta")
            if parallax:
                row += f" {rect.m_SizeDelta.x * rect.m_LocalScale.x:.6f} {rect.m_SizeDelta.y * rect.m_LocalScale.x:.6f}"
            tint = spr.m_Color
            channels = (tint.r, tint.g, tint.b, tint.a)
            if channels != (1, 1, 1, 1):
                if not parallax:
                    row += " 0 0"
                row += " " + " ".join(format(channel, ".9g") for channel in channels)
            lines.append(row)
        collider = next((info[k] for k in ("EdgeCollider2D","BoxCollider2D","PolygonCollider2D") if k in info), None)
        if not collider or ident in actors:
            continue
        off = collider.m_Offset
        if "PolygonCollider2D" in info:
            paths = [[(p.x,p.y) for p in path] for path in collider.m_Points.m_Paths]
            closed = True
        elif "BoxCollider2D" in info:
            hx, hy = collider.m_Size.x/2, collider.m_Size.y/2
            paths = [[(-hx,-hy),(hx,-hy),(hx,hy),(-hx,hy)]]
            closed = True
        else:
            paths = [[(p.x,p.y) for p in collider.m_Points]]
            closed = False
        for path in paths:
            coords = [(x + a*(u+off.x) + c*(v+off.y), y + b*(u+off.x) + d*(v+off.y)) for u,v in path]
            for (x1,y1),(x2,y2) in zip(coords, coords[1:]+(coords[:1] if closed else [])):
                seg = f"{x1:.6f} {y1:.6f} {x2:.6f} {y2:.6f}"
                if ident in portals:
                    target,tx,ty,direction,no_fade_in,no_fade_out = portals[ident]
                    lines.append(f"portal {seg} {quote(target)} {tx:.6f} {ty:.6f} {direction} {no_fade_in} {no_fade_out}")
                elif not collider.m_IsTrigger:
                    lines.append(f"wall {seg}")
    (output / f"{scene}.map").write_text("\n".join(lines) + "\n", encoding="utf8")
    print(f"{scene}: {len(actors)} NPC")
    return list(portals.values())


def extract_shared_resources(data, output):
    names = {"topleftcorner", "toprightcorner", "bottomleftcorner", "bottomrightcorner",
             "speechthing", "speechthingshadow"}
    output.mkdir(parents=True, exist_ok=True)
    resources = UnityPy.load(str(data / "resources.assets"))
    player_animation = []
    for obj in resources.objects:
        if obj.type.name == "Sprite":
            sprite = obj.read()
            if sprite.m_Name in names:
                sprite.image.save(output / (sprite.m_Name + ".png"))
        elif obj.type.name == "MonoBehaviour":
            component = obj.read(check_read=False)
            if (component.m_GameObject.read().m_Name == "Player" and component.m_Script.path_id
                    and component.m_Script.read().m_ClassName == "CYFAnimator"):
                player_animation = animation_records("Player", obj.get_raw_data())
    return player_animation


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("data", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    settings = UnityPy.load(str(args.data / "globalgamemanagers"))
    obj = next(o for o in settings.objects if o.type.name == "BuildSettings")
    args.output.mkdir(parents=True, exist_ok=True)
    player_animation = extract_shared_resources(args.data, args.output / "speech")
    scenes = obj.read_typetree()["scenes"]
    exits = {}
    for index, filename in enumerate(scenes):
        name = Path(filename).stem
        if name == "Intro":
            extract_intro(args.data, index, args.output / "Intro.xml")
        routes = extract_scene(args.data, name, index, args.output, player_animation)
        if routes is not None:
            exits[name] = routes

    # A directly opened map starts at the entrance reached from the crossroads.
    # Normal travel and loading a save supply their own position and direction.
    visited = {"test2"}
    pending = deque(["test2"])
    while pending:
        for target, x, y, direction, _, _ in exits.get(pending.popleft(), []):
            if target not in exits or target in visited:
                continue
            visited.add(target)
            pending.append(target)
            with (args.output / f"{target}.map").open("a", encoding="utf8") as stream:
                stream.write(f"entry {x:.6f} {y:.6f} {direction}\n")


if __name__ == "__main__":
    main()

