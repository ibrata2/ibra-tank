#!/usr/bin/env python3
"""يرسم علم العراق (بخط عربي صحيح) لملف ui/iraq_flag.png"""
from PIL import Image, ImageDraw, ImageFont
W, H = 768, 512
im = Image.new('RGB', (W, H))
d = ImageDraw.Draw(im)
for i, c in enumerate(['#ce1126', '#ffffff', '#000000']):
    d.rectangle([0, i * H // 3, W, (i + 1) * H // 3], fill=c)
f = ImageFont.truetype('fonts/Cairo.ttf', 120, layout_engine=ImageFont.Layout.RAQM)
try: f.set_variation_by_axes([800, 0])
except Exception: pass
txt = 'الله أكبر'
bb = d.textbbox((0, 0), txt, font=f, direction='rtl', language='ar')
x = (W - (bb[2] - bb[0])) / 2 - bb[0]; y = H / 2 - (bb[3] + bb[1]) / 2
d.text((x, y), txt, font=f, fill='#007a3d', direction='rtl', language='ar')
im.save('ui/iraq_flag.png'); print('ok')
