"""Rebuild the offline scene after editing scene.src.js or source-model.glb."""
from pathlib import Path
import argparse,base64,shutil,subprocess
here=Path(__file__).resolve().parent
app=here.parents[1]
parser=argparse.ArgumentParser()
parser.add_argument('--esbuild',default=shutil.which('esbuild'))
args=parser.parse_args()
if not args.esbuild:raise SystemExit('Install esbuild 0.25.12 and pass --esbuild /path/to/esbuild')
source=(here/'scene.src.js').read_text(encoding='utf-8')
model=base64.b64encode((app/'assets/brand3d/source-model.glb').read_bytes()).decode('ascii')
temporary=here/'.scene.generated.js'
try:
 temporary.write_text(source.replace('__BR_TUN_MODEL_BASE64__',model),encoding='utf-8')
 subprocess.run([args.esbuild,str(temporary),'--bundle','--minify','--format=iife','--outfile='+str(app/'assets/brand3d/scene.min.js')],check=True)
finally:
 temporary.unlink(missing_ok=True)
