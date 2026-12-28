#!/bin/sh
# Captures d'écran réunies en une seule image : tools/planche.sh sortie.png
cd "$(dirname "$0")/.." || exit 1
timeout 280 xvfb-run -a -s "-screen 0 540x1170x24" godot --path . --resolution 540x1170 res://tools/captures.tscn --audio-driver Dummy </dev/null 2>&1 | grep -E "ERROR|morceaux|image|doigts|:[0-9]+\)" | head -20
python3 -c "
from PIL import Image;import glob,sys
f=sorted(glob.glob('captures/*.png'))
o=Image.new('RGB',(400*3,867*((len(f)+2)//3)))
for i,x in enumerate(f): o.paste(Image.open(x).convert('RGB').resize((400,867)),(i%3*400,i//3*867))
o.save(sys.argv[1])" "$1"
