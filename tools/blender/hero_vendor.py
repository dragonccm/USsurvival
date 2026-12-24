"""Chép phần cần dùng của hai gói CC0 Quaternius vào tools/vendor/quaternius/hero/ (chỉ chạy lại khi muốn lấy thêm bộ phận).
Lưới chép nguyên vẹn; texture 4096 thu về 2048 vì nhân vật chỉ dùng atlas 1024. Pháp tuyến lấy bản OpenGL (+Y lên).
blender --background --factory-startup --python hero_vendor.py -- <thư mục Universal Base Characters> <thư mục Modular Character Outfits>"""
import os
import shutil
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
import lib_scene as S

OUT = os.path.join(S.ROOT, "tools", "vendor", "quaternius", "hero")
PARTS = ("Peasant_Body", "Peasant_Legs", "Peasant_Feet", "Ranger_Arms", "Ranger_Arms_Bracer")
HAIR = ("Hair_Beard", "Hair_Long", "Eyebrows_Regular")


def shrink(src, name, size=2048):
    im = bpy.data.images.load(src)
    im.colorspace_settings.name = "Non-Color"
    w, h = im.size
    a = np.empty(w * h * 4, np.float32)
    im.pixels.foreach_get(a)
    a = a.reshape(h, w, 4)[::-1, :, :3]
    k = max(w // size, 1)
    S.write_png(os.path.join(OUT, name + ".png"), a.reshape(h // k, k, w // k, k, 3).mean((1, 3)))
    bpy.data.images.remove(im)


def main():
    base, outfit = sys.argv[sys.argv.index("--") + 1:]
    os.makedirs(OUT, exist_ok=True)
    body, tex = os.path.join(base, "Base Characters", "Godot - UE"), os.path.join(base, "Base Characters", "Textures")
    hair, mods = os.path.join(base, "Hairstyles", "Rigged to Head Bone", "glTF (Godot -Unreal)"), os.path.join(outfit, "Exports", "glTF (Godot-Unreal)", "Modular Parts")
    for folder, names in ((body, ("Superhero_Male_FullBody",)), (hair, HAIR), (mods, ["Male_" + p for p in PARTS])):
        for n in names:
            for ext in (".gltf", ".bin"):
                shutil.copyfile(os.path.join(folder, n + ext), os.path.join(OUT, n + ext))
    gl = os.path.join(tex, "Normals Unity - Godot")
    for src, name in ((os.path.join(tex, "T_Superhero_Male_Ligh.png"), "skin_color"), (os.path.join(gl, "T_Superhero_Male_Normal.png"), "skin_normal"), (os.path.join(tex, "T_Superhero_Male_Roughness.png"), "skin_rough"),
                      (os.path.join(tex, "T_Eye_Brown.png"), "eye_color"), *((os.path.join(tex, f"T_Hair_{i}_BaseColor.png"), f"hair{i}_color") for i in (1, 2)), *((os.path.join(gl, f"T_Hair_{i}_Normal.png"), f"hair{i}_normal") for i in (1, 2)),
                      *((os.path.join(outfit, "Textures", k, f"T_{k}_{a}.png"), f"{k.lower()}_{b}") for k in ("Peasant", "Ranger") for a, b in (("BaseColor", "color"), ("Normal", "normal"), ("ORM", "orm")))):
        shrink(src, name)
    shutil.copyfile(os.path.join(base, "License_Standard.txt"), os.path.join(OUT, "LICENSE_base_characters.txt"))
    shutil.copyfile(os.path.join(outfit, "License_Standard.txt"), os.path.join(OUT, "LICENSE_outfits_fantasy.txt"))


main()
