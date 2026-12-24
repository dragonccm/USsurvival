"""Mảng texture địa hình 128 px (5 lớp xếp dọc) và nhiễu dùng chung cho trời/biển.
Lớp: 0 cỏ, 1 nền rừng, 2 đất, 3 cát, 4 đá. Alpha albedo = độ cao để hoà lớp."""
import numpy as np

from common import noise, normal_from_height, ramp, worley, write_png

N = 128
rng = np.random.default_rng(7)


def dabs(img, height, count, length, colors, angle=None, lift=0.25):
    """Vẽ các nét ngắn 1 px (lá cỏ, lá thông, cành vụn), cuộn mép để lát kín."""
    for _ in range(count):
        x, y = rng.random(2) * N
        a = rng.random() * np.pi * 2 if angle is None else rng.normal(*angle)
        c = np.array(colors[rng.integers(len(colors))]) * rng.uniform(0.85, 1.12)
        n = int(rng.integers(*length))
        for i in range(n):
            px, py = int(x + np.cos(a) * i) % N, int(y + np.sin(a) * i) % N
            t = i / max(n - 1, 1)
            img[py, px] = img[py, px] * 0.15 + c * (0.72 + 0.4 * t) * 0.85
            height[py, px] = min(1.0, height[py, px] * 0.6 + lift + 0.35 * t)


def grass():
    base = noise(N, 1.1, 2, 40, 1)
    img = ramp(base, [(0, (.17, .20, .09)), (.5, (.27, .32, .13)), (1, (.37, .41, .18))])
    h = base * 0.4
    dabs(img, h, 1500, (3, 7), [(.26, .33, .12), (.36, .42, .17), (.44, .47, .21), (.20, .27, .10)], (-1.57, .55), .2)
    dabs(img, h, 90, (3, 6), [(.52, .48, .27), (.58, .53, .30)], (-1.57, .7), .3)
    return img, h, 3.0, 0.92


def forest():
    base = noise(N, 1.2, 2, 40, 2)
    img = ramp(base, [(0, (.12, .09, .06)), (.5, (.22, .16, .10)), (1, (.30, .22, .13))])
    h = base * 0.4
    dabs(img, h, 1300, (3, 8), [(.34, .22, .12), (.26, .17, .10), (.42, .29, .16), (.17, .12, .08)], None, .2)
    moss = np.clip((noise(N, 1.5, 2, 30, 3) - .56) * 5, 0, 1) * (noise(N, .3, 8, 64, 4) > .32)
    img = img * (1 - moss[..., None] * .8) + ramp(noise(N, .4, 6, 64, 5), [(0, (.15, .20, .07)), (1, (.32, .38, .14))]) * moss[..., None] * .8
    dabs(img, h, 14, (8, 16), [(.36, .29, .22), (.24, .18, .13)], None, .4)
    return img, h + moss * .2, 3.0, 0.95


def dirt():
    base = noise(N, 1.0, 2, 50, 6)
    img = ramp(base, [(0, (.21, .16, .11)), (.5, (.33, .26, .18)), (1, (.43, .35, .25))])
    d1, d2, idx = worley(N, 90, 8)
    size = np.random.default_rng(9).uniform(1.2, 4.6, 90)[idx]
    peb = np.clip(1 - d1 / size, 0, 1)
    tone = np.random.default_rng(10).uniform(.75, 1.25, 90)[idx][..., None]
    img = np.where(peb[..., None] > 0, np.array([.40, .37, .33]) * tone * (.72 + .5 * peb[..., None]), img * (1 - .35 * (d1 < size + 1.2))[..., None])
    return img, base * .4 + peb * .6, 4.0, 0.95


def sand():
    warp = noise(N, 1.8, 1, 12, 11)
    y, x = np.mgrid[0:N, 0:N] / N
    rip = np.sin((y * 9 + x * 2 + warp * 2.2) * 2 * np.pi) * .5 + .5
    base = rip * .28 + noise(N, .4, 6, 64, 12) * .5 + .1
    img = ramp(base, [(0, (.42, .37, .28)), (.5, (.55, .49, .37)), (1, (.66, .60, .47))])
    speck = rng.random((N, N))
    img[speck > .985] *= .68
    img[speck < .012] = (.74, .70, .62)
    return img, base * .6, 2.0, 0.85


def rock():
    # Vách đá phân thớ: gờ nhọn từ nhiễu gập, thêm vài vết nứt mảnh thay vì ô lát đều.
    ridge = 1 - np.abs(noise(N, 1.35, 2, 28, 13, (1.0, .6)) * 2 - 1)
    facet = noise(N, 1.7, 1, 14, 19)
    d1, d2, idx = worley(N, 11, 14)
    crack = np.clip((d2 - d1 + (noise(N, 1.2, 2, 40, 20) - .5) * 9) / 3.0, 0, 1)
    fine = noise(N, .5, 10, 64, 17)
    h = np.clip(facet * .45 + ridge * .3 + fine * .15 + crack * .12, 0, 1)
    img = ramp(np.clip(facet * .45 + ridge * .25 + fine * .4 - .05, 0, 1), [(0, (.19, .19, .20)), (.5, (.37, .365, .36)), (1, (.57, .56, .53))])
    img *= (.62 + .38 * crack)[..., None]
    lichen = np.clip((noise(N, 1.3, 3, 40, 18) - .70) * 6, 0, 1)[..., None] * (fine > .4)[..., None]
    img = img * (1 - lichen * .55) + np.array([.46, .47, .30]) * lichen * .55
    return img, h, 7.0, 0.8


def main():
    albedo, normal = [], []
    for make in (grass, forest, dirt, sand, rock):
        img, h, strength, rough = make()
        # Rút bảng màu mỗi lớp xuống 24 mức: nét pixel rõ, không bệt.
        img = np.round(img * 40) / 40
        h = np.clip(h, 0, 1)
        albedo.append(np.dstack([img, h]))
        nm = normal_from_height(h, strength * .5)
        normal.append(np.dstack([nm[..., :2], np.clip(rough + (.5 - h) * .16, 0, 1), np.ones_like(h)]))
    write_png("terrain_albedo.png", np.concatenate(albedo))
    write_png("terrain_normal.png", np.concatenate(normal))

    n = 256
    cloud = noise(n, 1.55, 2, 90, 21)
    detail = noise(n, 1.0, 5, 128, 22)
    white = np.random.default_rng(23).random((n, n))
    d1, _, _ = worley(n, 60, 24)
    write_png("noise.png", np.dstack([cloud, detail, white, 1 - np.clip(d1 / 26, 0, 1)]))
    # Sóng gợn: normal lát kín cho mặt biển.
    rip = noise(128, 1.0, 2, 30, 25)
    foam_d1, foam_d2, _ = worley(128, 60, 26)
    foam = np.clip(1 - (foam_d2 - foam_d1) / 5, 0, 1) * .75 + noise(128, .8, 4, 64, 27) * .25
    nm = normal_from_height(rip, 5.0)
    write_png("water.png", np.dstack([nm[..., :2], foam, np.ones((128, 128))]))


main()
