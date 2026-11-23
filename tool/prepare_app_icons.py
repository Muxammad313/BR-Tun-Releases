"""Package the approved artwork into platform icon sizes; no logo redesign."""
import argparse
import json
import shutil
from pathlib import Path
from PIL import Image

SIZES={'mdpi':48,'hdpi':72,'xhdpi':96,'xxhdpi':144,'xxxhdpi':192}

def prepare(root, android=None):
    source=root/'assets/branding/app-icon-source.png'
    if not source.exists():source=root/'assets/branding/app-icon-source.jpg'
    with Image.open(source) as original:
        if original.width!=original.height:
            raise ValueError('Approved artwork must be square')
        master=original.convert('RGBA')
    output=root/'assets/branding'
    master.save(output/'app-icon-master.png')
    master.resize((256,256),Image.Resampling.LANCZOS).save(output/'app-icon.ico',sizes=[(16,16),(24,24),(32,32),(48,48),(64,64),(128,128),(256,256)])
    for web in (root/'web',root/'build/web'):
        web.mkdir(parents=True,exist_ok=True)
        (web/'icons').mkdir(exist_ok=True)
        master.resize((64,64),Image.Resampling.LANCZOS).save(web/'favicon.png')
        for size in (192,512):master.resize((size,size),Image.Resampling.LANCZOS).save(web/'icons'/f'BR-Tun-{size}.png')
        manifest=web/'manifest.json'
        if manifest.exists():
            data=json.loads(manifest.read_text(encoding='utf-8'))
            data['icons']=[{'src':f'icons/BR-Tun-{s}.png','sizes':f'{s}x{s}','type':'image/png','purpose':'any'} for s in (192,512)]
            manifest.write_text(json.dumps(data,ensure_ascii=False,indent=2),encoding='utf-8')
        index=web/'index.html'
        if index.exists():
            text=index.read_text(encoding='utf-8').replace('favicon.png?v=glass-b-1','favicon.png?v=white-b-072').replace('href="favicon.png"','href="favicon.png?v=white-b-072"')
            index.write_text(text,encoding='utf-8')
    if android:
        res=android/'app/src/main/res'
        for density,size in SIZES.items():
            folder=res/f'mipmap-{density}';folder.mkdir(parents=True,exist_ok=True)
            master.resize((size,size),Image.Resampling.LANCZOS).save(folder/'ic_launcher.png')
            # A complete 108dp adaptive layer. The central B remains inside the
            # system's safe area; the approved white background is preserved.
            foreground=round(size*108/48)
            layer=Image.new('RGBA',(foreground,foreground),(0,0,0,0))
            inset=round(foreground*.82)
            layer.paste(master.resize((inset,inset),Image.Resampling.LANCZOS),((foreground-inset)//2,(foreground-inset)//2))
            layer.save(folder/'ic_launcher_foreground.png')
        adaptive=res/'mipmap-anydpi-v26';adaptive.mkdir(parents=True,exist_ok=True)
        (adaptive/'ic_launcher.xml').write_text('<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android"><background android:drawable="@android:color/white"/><foreground android:drawable="@mipmap/ic_launcher_foreground"/></adaptive-icon>',encoding='utf-8')
        saved=output/'android-res'
        for file in res.glob('mipmap-*/ic_launcher*'):
            destination=saved/file.relative_to(res)
            destination.parent.mkdir(parents=True,exist_ok=True)
            shutil.copy2(file,destination)
    print('Packaged approved app artwork into PNG, ICO, web-app and Android launcher resources.')

if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('--root',type=Path,default=Path(__file__).resolve().parents[1]);parser.add_argument('--android',type=Path)
    args=parser.parse_args();prepare(args.root,args.android)
