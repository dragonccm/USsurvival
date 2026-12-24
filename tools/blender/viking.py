"""Ráp nhân vật chính: lưới + texture + xương + hoạt ảnh. Chỉ dựng lại clip thì vẫn chạy cả file này (khoảng một phút):
$BLENDER --background --factory-startup --python tools/blender/build_all.py -- viking"""
import lib_anim as A
import lib_scene as S
import viking_anim
import viking_body as V
import viking_motion
import viking_moves
import viking_paint as P
from lib_rig import Rig

ATLAS = {"body": 512, "cloth": 512}


def model():
    """Lưới đã gắn xương, chưa có clip."""
    rig = Rig(V.bones())
    mesh, maps = V.build(P, ATLAS)
    maps["gear"] = P.gear_maps()
    mats = {k: S.material(k, alb, normal=nor, orm=orm, prefix="viking_" + k) for k, (alb, nor, orm) in maps.items()}
    rig.skin("viking", mesh, mats, ao=(0.20, 0.42), loose=("cape_1", "cape_2"))
    return rig


def viking():
    S.reset()
    viking_motion.load(viking_moves.USED)
    S.reset()
    rig = model()
    A.make(A.Clip(rig, V.BODY, cape=True, skirt=True, shield=True), viking_anim.CLIPS)
    return S.export("viking", animated=True, tint=True, import_params=A.import_params(viking_anim.LOOPS))


BUILD = {"viking": viking}
