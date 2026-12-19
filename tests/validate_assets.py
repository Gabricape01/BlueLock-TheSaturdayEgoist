"""Every asset the app code names by literal path must exist in the repository.
chapter.json scene art (background/insert) is optional: the code checks it and falls back."""
from pathlib import Path
import re,sys
root=Path(__file__).resolve().parents[1]
pattern=re.compile(r'res://[A-Za-z0-9_./\-àèéìòù ]+?\.(?:webp|png|jpg|svg|ogg|mp3|json|tscn|gd|gdshader)(?![A-Za-z])')
# Optional art: the code checks ResourceLoader.exists() and falls back.
OPTIONAL={'res://art/ch07/07_pacchetto.webp'}
missing=[]
count=0
for src in sorted(list((root/'story').rglob('*.gd'))+[p for p in (root/'story').rglob('*.json') if p.name!='chapter.json']+list((root/'story').glob('*.tscn'))+list((root/'interface').glob('*.gd'))+[root/'project.godot',root/'export_presets.cfg']):
    if 'charts' in src.parts: continue
    for path in sorted(set(pattern.findall(src.read_text(encoding='utf-8')))):
        if path in OPTIONAL: continue
        count+=1
        if not (root/path[len('res://'):]).exists(): missing.append(f'{src.relative_to(root)}: {path}')
for m in missing: print('MISSING',m)
if missing: sys.exit(1)
print(f'PASS {count} referenced assets exist')
