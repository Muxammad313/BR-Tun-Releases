from pathlib import Path
import subprocess,hashlib,json,sys,os,re,zipfile
root=Path(__file__).resolve().parents[1]
w=root/'build';w.mkdir(parents=True,exist_ok=True)
payload=Path(sys.argv[1]);output=Path(sys.argv[2]);output.parent.mkdir(parents=True,exist_ok=True)
csc=Path(os.environ.get('WINDIR',r'C:\Windows'))/'Microsoft.NET/Framework64/v4.0.30319/csc.exe'
stage=w/'installer072-work';stage.mkdir(exist_ok=True)

with zipfile.ZipFile(payload) as bundle:
    version=json.loads(bundle.read(next(n for n in bundle.namelist() if n.endswith('/build/web/version.json'))))['version']
assert re.fullmatch(r'[0-9]+\.[0-9]+\.[0-9]+',version)
for filename in ['WindowsInstaller.cs','WindowsUninstaller.cs']:
    content=(root/'desktop'/filename).read_text(encoding='utf-8')
    content=re.sub(r'const string Version="[^"]+";', 'const string Version="'+version+'";', content)
    (stage/filename).write_text(content,encoding='utf-8-sig')

common=[str(csc),'/nologo','/target:winexe','/platform:x64','/reference:System.Windows.Forms.dll','/reference:System.Drawing.dll','/reference:Microsoft.CSharp.dll','/reference:System.Core.dll','/win32icon:'+str(root/'assets/branding/app-icon.ico')]
uninstaller=stage/'Uninstall.exe'
subprocess.run(common+['/out:'+str(uninstaller),str(stage/'WindowsUninstaller.cs')],check=True)
subprocess.run(common+['/reference:System.IO.Compression.dll','/reference:System.IO.Compression.FileSystem.dll','/resource:'+str(payload)+',Client.zip','/resource:'+str(uninstaller)+',Uninstall.exe','/out:'+str(output),str(stage/'WindowsInstaller.cs')],check=True)
verified=subprocess.run([str(output),'--verify-only'],timeout=45).returncode
assert verified==0, verified
sha=hashlib.sha256(output.read_bytes()).hexdigest();output.with_suffix('.exe.sha256').write_text(sha+'  '+output.name+'\n',encoding='ascii')
print(json.dumps({'installer':str(output),'bytes':output.stat().st_size,'sha256':sha,'embedded_archive_verified':True}))
