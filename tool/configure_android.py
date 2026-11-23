"""Align older plugin compile SDK with flutter_plugin_android_lifecycle >=36.

This changes compile SDK only; it does not raise runtime minSdk or targetSdk.
Run after flutter create, before the Android release build.
"""
from pathlib import Path
import argparse
import shutil

MARKER='// BR Tun: align older Android libraries with API 36.'
BLOCK='''// BR Tun: align older Android libraries with API 36.
subprojects {
    afterEvaluate {
        if (plugins.hasPlugin("com.android.library")) {
            extensions.getByName("android").withGroovyBuilder {
                "compileSdkVersion"(36)
            }
        }
    }
}

'''

def configure(root):
    path=Path(root)/'android/build.gradle.kts'
    source=path.read_text(encoding='utf-8')
    if MARKER not in source:
        anchor='subprojects {\n    project.evaluationDependsOn(":app")\n}'
        if anchor not in source:raise RuntimeError('Unknown Flutter Gradle template; review compileSdk alignment before building')
        path.write_text(source.replace(anchor,BLOCK+anchor,1),encoding='utf-8')
    properties=Path(root)/'android/gradle.properties'
    value=properties.read_text(encoding='utf-8').replace('-Xmx8G -XX:MaxMetaspaceSize=4G','-Xmx4G -XX:MaxMetaspaceSize=1G')
    if 'org.gradle.workers.max=' not in value:value+='\norg.gradle.workers.max=4\n'
    properties.write_text(value,encoding='utf-8')
    artwork=Path(root)/'assets/branding/android-res'
    if artwork.exists():
        shutil.copytree(artwork,Path(root)/'android/app/src/main/res',dirs_exist_ok=True)
    app_gradle=Path(root)/'android/app/build.gradle.kts'
    value=app_gradle.read_text(encoding='utf-8')
    if 'useLegacyPackaging = true' not in value:
        value=value.replace('    buildTypes {', '    // tun2socks is executed from nativeLibraryDir, not dlopen-ed from the APK.\n    packaging { jniLibs { useLegacyPackaging = true } }\n\n    buildTypes {',1)
        app_gradle.write_text(value,encoding='utf-8')
    activity=Path(root)/'tool/android/MainActivity.kt'
    if activity.exists():
        destination=Path(root)/'android/app/src/main/kotlin/net/brovpn/brovpn/MainActivity.kt'
        destination.parent.mkdir(parents=True,exist_ok=True)
        shutil.copy2(activity,destination)
    manifest=Path(root)/'android/app/src/main/AndroidManifest.xml'
    value=manifest.read_text(encoding='utf-8')
    if 'android.permission.ACCESS_NETWORK_STATE' not in value:
        value=value.replace('<application','<uses-permission android:name="android.permission.ACCESS_NETWORK_STATE"/>\n    <application',1)
        manifest.write_text(value,encoding='utf-8')

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--root',type=Path,default=Path(__file__).resolve().parents[1])
    configure(parser.parse_args().root)
