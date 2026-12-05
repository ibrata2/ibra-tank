# يبني ملف مضغوط للويندوز: IBRA-TANK-<version>.zip فيه ملف التنصيب + ترحيب + تعليمات
# الملفات الكتابية UTF-8 مع BOM وسطور ويندوز حتى تنقرأ عربي صحيح بالـ Notepad
import sys, os, zipfile, glob
ver, dist = sys.argv[1], sys.argv[2]
here = os.path.dirname(os.path.abspath(__file__))
exe = glob.glob(os.path.join(dist, f'*Setup-{ver}.exe')) or glob.glob(os.path.join(dist, '*.exe'))
if not exe:
    print('no exe — skip zip'); sys.exit(0)
def txt(name):
    s = open(os.path.join(here, name), encoding='utf-8').read().replace('{VERSION}', ver)
    return ('﻿' + s.replace('\r\n', '\n').replace('\n', '\r\n')).encode('utf-8')
out = os.path.join(dist, f'IBRA-TANK-{ver}.zip')
with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED, compresslevel=6) as z:
    z.write(exe[0], os.path.basename(exe[0]))
    z.writestr('01 - ترحيب ومعلومات المطور.txt', txt('welcome.txt'))
    z.writestr('02 - تعليمات التنصيب.txt', txt('install.txt'))
print('zip:', out, os.path.getsize(out))
