"""生成 1024x1024 App 图标（蓝底白色终端提示符）。用法：python make-icon.py [输出路径]"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

SIZE = 1024
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else (
    Path(__file__).resolve().parent.parent
    / "DSHRemote/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png"
)

# 对角渐变背景
img = Image.new("RGB", (SIZE, SIZE))
px = img.load()
top = (37, 99, 235)     # #2563EB
bottom = (23, 37, 84)   # #172554
for y in range(SIZE):
    for x in range(SIZE):
        t = (x + y) / (2 * (SIZE - 1))
        px[x, y] = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3))

d = ImageDraw.Draw(img)

# 终端窗口轮廓
box = (170, 250, 854, 774)
d.rounded_rectangle(box, radius=72, fill=(15, 23, 42), outline=(255, 255, 255), width=22)

# 窗口顶部三个小圆点
for i, color in enumerate([(248, 113, 113), (251, 191, 36), (74, 222, 128)]):
    cx = 244 + i * 58
    d.ellipse((cx - 15, 318 - 15, cx + 15, 318 + 15), fill=color)

# 提示符 >_
stroke = 52
white = (255, 255, 255)
# 大于号
d.line([(330, 430), (510, 560), (330, 690)], fill=white, width=stroke, joint="curve")
# 下划线
d.rounded_rectangle((560, 655, 760, 700), radius=22, fill=white)

# 轻微高光
gloss = Image.new("L", (SIZE, SIZE), 0)
gd = ImageDraw.Draw(gloss)
gd.ellipse((-300, -700, 900, 420), fill=36)
img = Image.composite(Image.new("RGB", (SIZE, SIZE), (255, 255, 255)), img, gloss)

OUT.parent.mkdir(parents=True, exist_ok=True)
img.save(OUT, "PNG", optimize=True)
print(f"saved {OUT} {img.size} {OUT.stat().st_size} bytes")
