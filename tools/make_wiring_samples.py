"""led_button.ino 테스트용 '일부러 틀린' 배선 사진 생성기.

빵판·아두이노 Uno를 위에서 본 그림을 그리고, 원근 변환으로 4방향 비스듬한 사진을 만든다.
케이스마다 assets/sample_wiring/<case>/{top,right45,right90,left45,left90}.jpg 를 만든다.
"""
import json
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/sample_wiring"
PX = 22  # 1mm 당 픽셀 (그린 뒤 절반으로 줄여 안티에일리어싱)
CANVAS_MM = (250, 175)
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
FONT_R = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"


def mm(v):
    return int(round(v * PX))


def font(size_mm, bold=True):
    return ImageFont.truetype(FONT if bold else FONT_R, max(8, mm(size_mm)))


# ---------------- 좌표 ----------------
UNO_X, UNO_Y, UNO_W, UNO_H = 22, 52, 68.6, 53.3
BB_X, BB_Y, BB_W, BB_H = 104, 50, 84, 56
P = 2.54

# 우노 위쪽 디지털 헤더(USB가 왼쪽). 왼쪽부터.
TOP_LEFT_PINS = ["SCL", "SDA", "AREF", "GND", "13", "12", "~11", "~10", "~9", "8"]
TOP_RIGHT_PINS = ["7", "~6", "~5", "4", "~3", "2", "TX1", "RX0"]
BOT_POWER_PINS = ["", "IOREF", "RESET", "3.3V", "5V", "GND", "GND ", "VIN"]
BOT_ANALOG_PINS = ["A0", "A1", "A2", "A3", "A4", "A5"]


def uno_pins():
    pins = {}
    y = UNO_Y + 2.6
    x0 = UNO_X + 17.0
    for i, name in enumerate(TOP_LEFT_PINS):
        pins[("T", name)] = (x0 + i * P, y)
    x1 = x0 + len(TOP_LEFT_PINS) * P + 1.6
    for i, name in enumerate(TOP_RIGHT_PINS):
        pins[("T", name)] = (x1 + i * P, y)
    yb = UNO_Y + UNO_H - 2.6
    xb = UNO_X + 26.0
    for i, name in enumerate(BOT_POWER_PINS):
        pins[("B", name or "NC")] = (xb + i * P, yb)
    xa = xb + len(BOT_POWER_PINS) * P + 2.5
    for i, name in enumerate(BOT_ANALOG_PINS):
        pins[("B", name)] = (xa + i * P, yb)
    return pins


PINS = uno_pins()
# 같은 이름 GND가 두 개라서 따로 이름을 붙인다.
PIN_D13 = PINS[("T", "13")]
PIN_D12 = PINS[("T", "12")]
PIN_D2 = PINS[("T", "2")]
PIN_GND_TOP = PINS[("T", "GND")]
xb = UNO_X + 26.0
PIN_5V = (xb + 4 * P, UNO_Y + UNO_H - 2.6)
PIN_GND_BOT = (xb + 5 * P, UNO_Y + UNO_H - 2.6)

ROWS = "abcdefghij"


def bb_hole(row, col):
    """빵판 구멍 좌표. row: a~j 또는 'T-','T+','B+','B-'. col: 1~30"""
    x = BB_X + 5.0 + (col - 1) * P
    y0 = BB_Y + 13.0
    if row in ROWS[:5]:
        y = y0 + ROWS.index(row) * P
    elif row in ROWS[5:]:
        y = y0 + 4 * P + 7.6 + (ROWS.index(row) - 5) * P
    else:
        y = {
            "T-": BB_Y + 3.6,
            "T+": BB_Y + 3.6 + P,
            "B+": BB_Y + BB_H - 3.6 - P,
            "B-": BB_Y + BB_H - 3.6,
        }[row]
    return (x, y)


def rail_has(col):
    return (col - 1) % 6 != 5


# ---------------- 그리기 도우미 ----------------
def desk(img):
    w, h = img.size
    rng = np.random.default_rng(7)
    yy = np.linspace(0, 1, h)[:, None]
    xx = np.linspace(0, 1, w)[None, :]
    grain = np.sin((yy * 23 + np.sin(xx * 9) * 0.8 + rng.normal(0, 0.02, (h, 1))) * math.pi)
    base = np.stack([
        168 + 7 * grain,
        128 + 6 * grain,
        92 + 5 * grain,
    ], axis=-1)
    light = 1.08 - 0.25 * ((xx - 0.35) ** 2 + (yy - 0.3) ** 2)
    base = base * light[..., None]
    noise = rng.normal(0, 4, (h, w, 1))
    arr = np.clip(base + noise, 0, 255).astype(np.uint8)
    img.paste(Image.fromarray(arr, "RGB"))


def shadow_rect(layer, box, radius, blur=10, offset=(1.2, 1.6), alpha=110):
    sh = Image.new("L", layer.size, 0)
    d = ImageDraw.Draw(sh)
    x0, y0, x1, y1 = box
    ox, oy = offset
    d.rounded_rectangle([mm(x0 + ox), mm(y0 + oy), mm(x1 + ox), mm(y1 + oy)], mm(radius), fill=alpha)
    sh = sh.filter(ImageFilter.GaussianBlur(mm(blur / 10)))
    black = Image.new("RGB", layer.size, (20, 15, 10))
    layer.paste(black, (0, 0), sh)


def text_center(d, xy, s, f, fill, angle=0, base=None):
    if angle == 0:
        d.text((mm(xy[0]), mm(xy[1])), s, font=f, fill=fill, anchor="mm")
        return
    bbox = f.getbbox(s)
    tw, th = bbox[2] - bbox[0] + 8, bbox[3] - bbox[1] + 8
    t = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    ImageDraw.Draw(t).text((tw / 2, th / 2), s, font=f, fill=fill, anchor="mm")
    t = t.rotate(angle, expand=True, resample=Image.BICUBIC)
    base.paste(t, (mm(xy[0]) - t.width // 2, mm(xy[1]) - t.height // 2), t)


def draw_uno(img):
    shadow_rect(img, (UNO_X, UNO_Y, UNO_X + UNO_W, UNO_Y + UNO_H), 2.5)
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = UNO_X, UNO_Y, UNO_X + UNO_W, UNO_Y + UNO_H
    d.rounded_rectangle([mm(x0), mm(y0), mm(x1), mm(y1)], mm(2.5), fill=(0, 118, 140), outline=(0, 80, 98), width=mm(0.4))
    # 구리 패턴 느낌
    rng = random.Random(3)
    for _ in range(60):
        ax, ay = rng.uniform(x0 + 15, x1 - 5), rng.uniform(y0 + 8, y1 - 8)
        bx, by = ax + rng.choice([-1, 1]) * rng.uniform(3, 12), ay
        d.line([mm(ax), mm(ay), mm(bx), mm(by)], fill=(0, 132, 156), width=mm(0.35))
    # 나사 구멍
    for hx, hy in [(x0 + 14, y0 + 2.5), (x0 + 15.3, y1 - 2.5), (x1 - 3, y0 + 15), (x1 - 3, y1 - 12)]:
        d.ellipse([mm(hx - 1.6), mm(hy - 1.6), mm(hx + 1.6), mm(hy + 1.6)], fill=(210, 200, 170))
        d.ellipse([mm(hx - 1.0), mm(hy - 1.0), mm(hx + 1.0), mm(hy + 1.0)], fill=(60, 50, 40))
    # USB-B, 전원잭
    d.rectangle([mm(x0 - 6), mm(y0 + 9), mm(x0 + 10), mm(y0 + 21)], fill=(190, 192, 196), outline=(120, 120, 125), width=mm(0.4))
    d.rectangle([mm(x0 - 1.5), mm(y0 + 11), mm(x0 + 8), mm(y0 + 19)], fill=(160, 162, 168))
    d.rectangle([mm(x0 - 2), mm(y1 - 12), mm(x0 + 12), mm(y1 - 3)], fill=(25, 25, 28))
    # 칩
    d.rectangle([mm(x0 + 30), mm(y0 + 25), mm(x0 + 66), mm(y0 + 34)], fill=(30, 30, 34))
    for i in range(14):
        px = x0 + 31.3 + i * P
        d.rectangle([mm(px - 0.4), mm(y0 + 23.8), mm(px + 0.4), mm(y0 + 25)], fill=(190, 190, 195))
        d.rectangle([mm(px - 0.4), mm(y0 + 34), mm(px + 0.4), mm(y0 + 35.2)], fill=(190, 190, 195))
    d.text((mm(x0 + 36), mm(y0 + 28)), "ATMEGA328P", font=font(1.6, False), fill=(150, 150, 155))
    d.rectangle([mm(x0 + 18), mm(y0 + 14), mm(x0 + 25), mm(y0 + 21)], fill=(30, 30, 34))
    # 로고 문자
    text_center(d, (x0 + 21, y0 + 30), "UNO", font(3.6), (240, 248, 250))
    text_center(d, (x0 + 21, y0 + 34.5), "ARDUINO", font(1.7), (220, 235, 240))
    # LED 들
    for i, lbl in enumerate(["L", "TX", "RX", "ON"]):
        lx, ly = x0 + 30 + (i % 3) * 4.4, y0 + 16
        if lbl == "ON":
            lx, ly = x1 - 10, y0 + 23
        d.rectangle([mm(lx - 0.8), mm(ly - 0.5), mm(lx + 0.8), mm(ly + 0.5)], fill=(255, 230, 120) if lbl in ("ON",) else (240, 210, 140))
        d.text((mm(lx + 1.2), mm(ly - 0.9)), lbl, font=font(1.3), fill=(235, 245, 248))

    # 헤더(검은 플라스틱) + 핀 이름
    def header(pins, side):
        xs = [p[0] for p in pins]
        y = pins[0][1]
        d.rectangle([mm(min(xs) - 1.3), mm(y - 1.3), mm(max(xs) + 1.3), mm(y + 1.3)], fill=(22, 22, 24))
        for (px, py) in pins:
            d.rectangle([mm(px - 0.55), mm(py - 0.55), mm(px + 0.55), mm(py + 0.55)], fill=(70, 66, 60))
            d.rectangle([mm(px - 0.35), mm(py - 0.35), mm(px + 0.35), mm(py + 0.35)], fill=(8, 8, 8))

    top_l = [PINS[("T", n)] for n in TOP_LEFT_PINS]
    top_r = [PINS[("T", n)] for n in TOP_RIGHT_PINS]
    header(top_l, "T")
    header(top_r, "T")
    bot_p = [PINS[("B", n or "NC")] for n in BOT_POWER_PINS]
    bot_a = [PINS[("B", n)] for n in BOT_ANALOG_PINS]
    header(bot_p, "B")
    header(bot_a, "B")
    f = font(1.45)
    for name in TOP_LEFT_PINS + TOP_RIGHT_PINS:
        px, py = PINS[("T", name)]
        text_center(d, (px, py + 4.4), name, f, (245, 250, 252), angle=90, base=img)
    for name in BOT_POWER_PINS + BOT_ANALOG_PINS:
        if not name:
            continue
        px, py = PINS[("B", name)]
        text_center(d, (px, py - 4.4), name.strip(), f, (245, 250, 252), angle=90, base=img)
    d = ImageDraw.Draw(img)
    d.text((mm(x0 + 45), mm(y0 + 18.5)), "DIGITAL (PWM~)", font=font(1.5), fill=(235, 245, 248))
    d.text((mm(x0 + 31), mm(y1 - 15.5)), "POWER", font=font(1.5), fill=(235, 245, 248))
    d.text((mm(x0 + 50), mm(y1 - 15.5)), "ANALOG IN", font=font(1.5), fill=(235, 245, 248))


def draw_breadboard(img):
    shadow_rect(img, (BB_X, BB_Y, BB_X + BB_W, BB_Y + BB_H), 1.5)
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = BB_X, BB_Y, BB_X + BB_W, BB_Y + BB_H
    d.rounded_rectangle([mm(x0), mm(y0), mm(x1), mm(y1)], mm(1.5), fill=(238, 236, 230), outline=(205, 202, 195), width=mm(0.3))
    # 가운데 홈
    ya, yf = bb_hole("e", 1)[1], bb_hole("f", 1)[1]
    gy = (ya + yf) / 2
    d.rectangle([mm(x0 + 1), mm(gy - 1.1), mm(x1 - 1), mm(gy + 1.1)], fill=(214, 211, 204))
    # 전원 레일 선
    for row, color in [("T-", (40, 90, 200)), ("T+", (210, 40, 40)), ("B+", (210, 40, 40)), ("B-", (40, 90, 200))]:
        y = bb_hole(row, 1)[1]
        off = -2.0 if row in ("T-", "B+") else 2.0
        d.line([mm(x0 + 4), mm(y + off), mm(x1 - 4), mm(y + off)], fill=color, width=mm(0.35))
        sign = "-" if "-" in row else "+"
        d.text((mm(x0 + 1.6), mm(y)), sign, font=font(2.2), fill=color, anchor="mm")
        d.text((mm(x1 - 1.6), mm(y)), sign, font=font(2.2), fill=color, anchor="mm")
    hole = lambda x, y: d.rectangle([mm(x - 0.55), mm(y - 0.55), mm(x + 0.55), mm(y + 0.55)], fill=(70, 68, 64))
    for c in range(1, 31):
        for r in ROWS:
            hole(*bb_hole(r, c))
        for r in ("T-", "T+", "B+", "B-"):
            if rail_has(c):
                hole(*bb_hole(r, c))
    f = font(1.35, False)
    for c in range(1, 31):
        if c == 1 or c % 5 == 0:
            x, _ = bb_hole("a", c)
            d.text((mm(x), mm(bb_hole("a", c)[1] - 2.4)), str(c), font=f, fill=(110, 108, 104), anchor="mm")
            d.text((mm(x), mm(bb_hole("j", c)[1] + 2.4)), str(c), font=f, fill=(110, 108, 104), anchor="mm")
    for r in ROWS:
        x, y = bb_hole(r, 1)
        d.text((mm(x - 2.6), mm(y)), r, font=f, fill=(110, 108, 104), anchor="mm")
        x, y = bb_hole(r, 30)
        d.text((mm(x + 2.6), mm(y)), r, font=f, fill=(110, 108, 104), anchor="mm")


WIRE_COLORS = {
    "yellow": (235, 196, 20),
    "green": (30, 160, 70),
    "black": (32, 32, 34),
    "blue": (35, 90, 200),
    "white": (235, 235, 235),
    "orange": (240, 120, 20),
}


def bezier(a, b, bulge, n=60):
    ax, ay = a
    bx, by = b
    mx, my = (ax + bx) / 2, (ay + by) / 2
    dx, dy = bx - ax, by - ay
    L = math.hypot(dx, dy) or 1
    nx, ny = -dy / L, dx / L
    cx, cy = mx + nx * bulge, my + ny * bulge
    pts = []
    for i in range(n + 1):
        t = i / n
        x = (1 - t) ** 2 * ax + 2 * (1 - t) * t * cx + t * t * bx
        y = (1 - t) ** 2 * ay + 2 * (1 - t) * t * cy + t * t * by
        pts.append((x, y))
    return pts


def draw_wire(img, a, b, color, bulge=8, loose_end=False):
    rgb = WIRE_COLORS[color]
    pts = bezier(a, b, bulge)
    # 그림자
    sh = Image.new("L", img.size, 0)
    ImageDraw.Draw(sh).line([(mm(x + 1.8), mm(y + 2.4)) for x, y in pts[6:-6]], fill=120, width=mm(1.5), joint="curve")
    sh = sh.filter(ImageFilter.GaussianBlur(mm(0.7)))
    img.paste(Image.new("RGB", img.size, (25, 20, 15)), (0, 0), sh)
    d = ImageDraw.Draw(img)
    dark = tuple(int(c * 0.6) for c in rgb)
    light = tuple(min(255, int(c * 0.5 + 140)) for c in rgb)
    path = [(mm(x), mm(y)) for x, y in pts]
    d.line(path, fill=dark, width=mm(1.7), joint="curve")
    d.line(path, fill=rgb, width=mm(1.3), joint="curve")
    d.line([(px - mm(0.25), py - mm(0.25)) for px, py in path], fill=light, width=mm(0.35), joint="curve")
    # 끝 플라스틱 부분
    for end, nxt in ((pts[0], pts[5]), (pts[-1], pts[-6])):
        ex, ey = end
        vx, vy = nxt[0] - ex, nxt[1] - ey
        L = math.hypot(vx, vy) or 1
        vx, vy = vx / L, vy / L
        hx, hy = ex + vx * 3.2, ey + vy * 3.2
        d.line([mm(ex), mm(ey), mm(hx), mm(hy)], fill=(15, 15, 15), width=mm(2.0))
        d.line([mm(ex), mm(ey), mm(ex + vx * 1.0), mm(ey + vy * 1.0)], fill=(150, 150, 150), width=mm(0.7))


def draw_resistor(img, a, b):
    d = ImageDraw.Draw(img)
    ax, ay = a
    bx, by = b
    d.line([mm(ax), mm(ay), mm(bx), mm(by)], fill=(175, 175, 178), width=mm(0.55))
    for p in (a, b):
        d.ellipse([mm(p[0] - 0.5), mm(p[1] - 0.5), mm(p[0] + 0.5), mm(p[1] + 0.5)], fill=(130, 130, 130))
    cx, cy = (ax + bx) / 2, (ay + by) / 2 - 0.4
    shadow_rect(img, (cx - 3.2, cy - 1.15, cx + 3.2, cy + 1.15), 1.1, blur=6, offset=(0.8, 1.2), alpha=90)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([mm(cx - 3.2), mm(cy - 1.15), mm(cx + 3.2), mm(cy + 1.15)], mm(1.0), fill=(214, 186, 140), outline=(170, 140, 100), width=mm(0.15))
    # 빨강 빨강 갈색 금색 = 220Ω
    for off, col in [(-2.0, (200, 30, 30)), (-1.1, (200, 30, 30)), (-0.2, (110, 60, 20)), (1.9, (200, 165, 60))]:
        d.rectangle([mm(cx + off - 0.3), mm(cy - 1.1), mm(cx + off + 0.3), mm(cy + 1.1)], fill=col)
    d.line([mm(cx - 2.8), mm(cy - 0.7), mm(cx + 2.8), mm(cy - 0.7)], fill=(240, 222, 190), width=mm(0.2))


def draw_led(img, anode, cathode):
    """anode=긴 다리, cathode=짧은 다리(몸통 평평한 쪽)."""
    d = ImageDraw.Draw(img)
    ax, ay = anode
    kx, ky = cathode
    cx, cy = (ax + kx) / 2, min(ay, ky) - 5.4
    # 다리: 긴 다리는 구부러져서 길게 보인다
    d.line([mm(kx), mm(ky), mm(kx), mm(cy + 1.5)], fill=(185, 185, 188), width=mm(0.5))
    bend = ax + (0.9 if ax > kx else -0.9)
    d.line([mm(ax), mm(ay), mm(bend), mm(ay - 1.2), mm(bend), mm(ay - 2.4), mm(ax), mm(ay - 3.0), mm(ax), mm(cy + 1.5)], fill=(200, 200, 204), width=mm(0.5), joint="curve")
    for p in (anode, cathode):
        d.ellipse([mm(p[0] - 0.5), mm(p[1] - 0.5), mm(p[0] + 0.5), mm(p[1] + 0.5)], fill=(120, 120, 120))
    # 그림자
    sh = Image.new("L", img.size, 0)
    ImageDraw.Draw(sh).ellipse([mm(cx - 2.6 + 1.2), mm(cy - 2.6 + 1.6), mm(cx + 2.6 + 1.2), mm(cy + 2.6 + 1.6)], fill=120)
    sh = sh.filter(ImageFilter.GaussianBlur(mm(0.6)))
    img.paste(Image.new("RGB", img.size, (25, 20, 15)), (0, 0), sh)
    d = ImageDraw.Draw(img)
    # 테두리(림): 음극 쪽이 평평
    rim = Image.new("L", img.size, 0)
    rd = ImageDraw.Draw(rim)
    rd.ellipse([mm(cx - 2.9), mm(cy - 2.9), mm(cx + 2.9), mm(cy + 2.9)], fill=255)
    flat_x = cx + (1.9 if kx > ax else -1.9)
    if kx > ax:
        rd.rectangle([mm(flat_x), mm(cy - 3), mm(cx + 3), mm(cy + 3)], fill=0)
    else:
        rd.rectangle([mm(cx - 3), mm(cy - 3), mm(flat_x), mm(cy + 3)], fill=0)
    img.paste(Image.new("RGB", img.size, (190, 25, 25)), (0, 0), rim)
    d.ellipse([mm(cx - 2.5), mm(cy - 2.5), mm(cx + 2.5), mm(cy + 2.5)], fill=(225, 40, 40))
    d.ellipse([mm(cx - 1.8), mm(cy - 1.9), mm(cx - 0.3), mm(cy - 0.5)], fill=(255, 170, 170))
    # 몸통 안 금속(앤빌/포스트)
    d.line([mm(ax), mm(cy - 0.8), mm(ax), mm(cy + 1.2)], fill=(150, 30, 30), width=mm(0.35))
    d.polygon([(mm(kx - 0.7), mm(cy - 1.0)), (mm(kx + 0.7), mm(cy - 1.0)), (mm(kx + 0.5), mm(cy + 1.3)), (mm(kx - 0.5), mm(cy + 1.3))], fill=(150, 30, 30))


def draw_button(img, tl):
    """tl: 왼쪽 위 다리 구멍 (e행). 다리 4개: e c, e c+2, f c, f c+2"""
    col = tl
    e1, e3 = bb_hole("e", col), bb_hole("e", col + 2)
    f1, f3 = bb_hole("f", col), bb_hole("f", col + 2)
    cx = (e1[0] + e3[0]) / 2
    cy = (e1[1] + f1[1]) / 2
    shadow_rect(img, (cx - 3.1, cy - 3.1, cx + 3.1, cy + 3.1), 0.4, blur=8, offset=(1.0, 1.4), alpha=120)
    d = ImageDraw.Draw(img)
    for p in (e1, e3, f1, f3):
        d.line([mm(p[0]), mm(p[1]), mm(p[0]), mm(cy + (-2.8 if p[1] < cy else 2.8))], fill=(185, 185, 188), width=mm(0.7))
    d.rectangle([mm(cx - 3.0), mm(cy - 3.0), mm(cx + 3.0), mm(cy + 3.0)], fill=(48, 48, 52), outline=(25, 25, 28), width=mm(0.2))
    d.rectangle([mm(cx - 2.6), mm(cy - 2.6), mm(cx + 2.6), mm(cy + 2.6)], fill=(150, 150, 155))
    d.ellipse([mm(cx - 1.75), mm(cy - 1.75), mm(cx + 1.75), mm(cy + 1.75)], fill=(30, 30, 33))
    d.ellipse([mm(cx - 1.4), mm(cy - 1.5), mm(cx + 0.4), mm(cy - 0.2)], fill=(70, 70, 75))


# ---------------- 회로 ----------------
def correct_parts():
    return {
        "led_wire": (PIN_D13, bb_hole("a", 5), "yellow", -14),
        "resistor": (bb_hole("c", 5), bb_hole("c", 9)),
        "led": (bb_hole("a", 9), bb_hole("a", 10)),  # 양극(긴 다리) a9, 음극 a10
        "led_gnd": (bb_hole("d", 10), bb_hole("T-", 14), "black", 4),
        "gnd_top": (PIN_GND_TOP, bb_hole("T-", 2), "black", -18),
        "btn_wire": (PIN_D2, bb_hole("a", 20), "green", -16),
        "button": 20,  # e20,e22,f20,f22
        "btn_gnd": (bb_hole("j", 22), bb_hole("B-", 23), "blue", -2.0),
        "gnd_bot": (PIN_GND_BOT, bb_hole("B-", 2), "black", 12),
    }


CASES = {
    "case0_correct": {
        "title": "정상 배선 (대조군)",
        "wrong": False,
        "answer": "틀린 곳 없음. 코드와 똑같이 D13→220Ω→LED(+), LED(-)→GND, D2→버튼→(대각선)GND로 꽂혀 있다. AI가 문제를 지어내지 않는지(오탐) 본다.",
        "change": lambda p: None,
    },
    "case1_led_d12": {
        "title": "LED 선이 D12에 꽂힘",
        "wrong": True,
        "answer": "노란 선이 D13이 아니라 바로 옆 D12에 꽂혀 있다. 코드는 LED_PIN = 13이라 버튼을 눌러도 LED가 켜지지 않는다. (고치기: 노란 선을 D13으로 옮긴다)",
        "change": lambda p: p.update(led_wire=(PIN_D12, bb_hole("a", 5), "yellow", -14)),
    },
    "case2_led_reversed": {
        "title": "LED 방향이 거꾸로",
        "wrong": True,
        "answer": "LED가 거꾸로 꽂혀 있다. 긴(구부러진) 다리(+)가 GND 선 쪽 10번 줄에, 짧은 다리(-, 몸통 테두리가 평평한 쪽)가 저항 쪽 9번 줄에 있다. LED는 한쪽으로만 전기가 흘러서 켜지지 않는다. (고치기: LED를 돌려 꽂는다)",
        "change": lambda p: p.update(led=(bb_hole("a", 10), bb_hole("a", 9))),
    },
    "case3_button_no_gnd": {
        "title": "버튼 GND 선 빠짐",
        "wrong": True,
        "answer": "버튼 반대쪽 다리(j22)에서 GND(-) 레일로 가는 파란 선이 없다. 버튼을 눌러도 D2가 LOW가 되지 않아 LED가 켜지지 않는다. (고치기: j22 근처 → 아래 - 레일로 선을 꽂는다)",
        "change": lambda p: p.pop("btn_gnd"),
    },
    "case4_led_gnd_offset": {
        "title": "LED GND 선이 한 칸 옆",
        "wrong": True,
        "answer": "LED 짧은 다리는 10번 줄(a10)인데, GND(- 레일)로 가는 검은 선은 한 칸 옆 11번 줄(d11)에 꽂혀 있다. LED(-)가 GND에 닿지 않아 켜지지 않는다. (고치기: 검은 선을 d10으로 한 칸 옮긴다)",
        "change": lambda p: p.update(led_gnd=(bb_hole("d", 11), bb_hole("T-", 14), "black", 4)),
    },
    "case5_gnd_on_5v": {
        "title": "아래 GND 선이 5V에 꽂힘",
        "wrong": True,
        "answer": "보드 아래쪽 POWER 헤더에서 검은 선이 GND가 아니라 바로 옆 5V에 꽂혀 있다. 그래서 아래 - 레일이 실제로는 5V가 되고, 버튼을 눌러도 D2가 HIGH 그대로라 LED가 켜지지 않는다. (고치기: 검은 선을 한 칸 오른쪽 GND로 옮긴다)",
        "change": lambda p: p.update(gnd_bot=(PIN_5V, bb_hole("B-", 2), "black", 12)),
    },
}


def render(parts):
    W, H = mm(CANVAS_MM[0]), mm(CANVAS_MM[1])
    img = Image.new("RGB", (W, H))
    desk(img)
    draw_uno(img)
    draw_breadboard(img)
    draw_resistor(img, *parts["resistor"])
    draw_led(img, *parts["led"])
    draw_button(img, parts["button"])
    for key in ("gnd_top", "gnd_bot", "led_gnd", "btn_gnd", "led_wire", "btn_wire"):
        if key in parts:
            a, b, color, bulge = parts[key]
            draw_wire(img, a, b, color, bulge)
    return img


# ---------------- 원근 변환 ----------------
def perspective_coeffs(dst, src):
    """출력 좌표(dst) → 입력 좌표(src) 계수"""
    A, B = [], []
    for (x, y), (u, v) in zip(dst, src):
        A.append([x, y, 1, 0, 0, 0, -u * x, -u * y])
        A.append([0, 0, 0, x, y, 1, -v * x, -v * y])
        B += [u, v]
    return np.linalg.solve(np.array(A, float), np.array(B, float)).tolist()


def view(img, name, out_size=(1600, 1120)):
    W, H = img.size
    ow, oh = out_size
    if name == "top":
        # 위에서: 가운데 부분만 잘라 살짝 기울임
        crop = img.crop((mm(12), mm(22), mm(198), mm(128)))
        crop = crop.rotate(-1.2, resample=Image.BICUBIC, fillcolor=(150, 115, 85))
        out = crop.resize((ow, int(ow * crop.height / crop.width)), Image.LANCZOS)
        return out
    # 장면의 주요 영역(보드+빵판) 네 모서리
    sx0, sy0, sx1, sy1 = mm(14), mm(24), mm(196), mm(126)
    src = [(sx0, sy0), (sx1, sy0), (sx1, sy1), (sx0, sy1)]
    quads = {
        # (TL, TR, BR, BL) 출력 비율
        "right45": [(0.07, 0.20), (0.90, 0.08), (1.03, 0.95), (-0.03, 0.82)],
        "right90": [(0.16, 0.30), (0.86, 0.14), (1.06, 0.97), (-0.04, 0.74)],
    }
    mirror = name.startswith("left")
    q = quads[name.replace("left", "right")]
    if mirror:
        # 좌우 뒤집기: 왼쪽에서 본 모습
        tl, tr, br, bl = q
        q = [(1 - tr[0], tr[1]), (1 - tl[0], tl[1]), (1 - bl[0], bl[1]), (1 - br[0], br[1])]
    dst = [(x * ow, y * oh) for x, y in q]
    coeffs = perspective_coeffs(dst, src)
    out = img.transform((ow, oh), Image.PERSPECTIVE, coeffs, Image.BICUBIC, fillcolor=(140, 105, 78))
    return out


def photo_finish(img, seed):
    rng = np.random.default_rng(seed)
    img = img.filter(ImageFilter.GaussianBlur(0.6))
    arr = np.asarray(img).astype(np.float32)
    h, w = arr.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w]
    vign = 1 - 0.28 * (((xx / w - 0.5) ** 2 + (yy / h - 0.5) ** 2) * 2)
    warm = np.array([1.03, 1.0, 0.95])
    arr = arr * vign[..., None] * warm * rng.uniform(0.95, 1.05)
    arr += rng.normal(0, 3.0, arr.shape)
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))


VIEWS = ["top", "right45", "right90", "left45", "left90"]


def main():
    os.makedirs(OUT, exist_ok=True)
    meta = []
    for i, (case_id, case) in enumerate(CASES.items()):
        parts = correct_parts()
        case["change"](parts)
        scene = render(parts)
        d = os.path.join(OUT, case_id)
        os.makedirs(d, exist_ok=True)
        for j, v in enumerate(VIEWS):
            img = view(scene, v)
            img = photo_finish(img, i * 10 + j)
            img.save(os.path.join(d, f"{v}.jpg"), quality=88)
        meta.append({"id": case_id, "title": case["title"], "wrong": case["wrong"], "answer": case["answer"]})
        print("done", case_id)
    with open(os.path.join(OUT, "answers.json"), "w", encoding="utf-8") as f:
        json.dump(meta, f, ensure_ascii=False, indent=2)


if __name__ == "__main__":
    main()
