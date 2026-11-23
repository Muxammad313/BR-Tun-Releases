"""Restore the exact Android runtime binaries used by BR Tun."""

import argparse
import hashlib
import os
from pathlib import Path
import shutil


VERSION = "1.0.10"
ROOT = Path(__file__).resolve().parents[1]
VENDOR = ROOT / "vendor" / "flutter_v2ray"
BINARIES = {
    "android/libs/libv2ray.aar":
        "5938a61d36b4558626cdc8de708d019c87e49dbcdaf23410383123b72568fa76",
    "android/src/main/jniLibs/arm64-v8a/libtun2socks.so":
        "09edf56b14059ca14df13e04bcdda39d1c5627cf67a7bbf3090fb0051b61eb8d",
    "android/src/main/jniLibs/armeabi-v7a/libtun2socks.so":
        "0dc5814489e5fa266f050d5be9d8c8548a9c95b2db71d283405a7fd1b5c3669a",
    "android/src/main/jniLibs/x86/libtun2socks.so":
        "12abdee081e804875fd76b432d2854b02faf57d7bd28af9602e7347ae1ec4e9e",
    "android/src/main/jniLibs/x86_64/libtun2socks.so":
        "cbf1fe4d4985ed9f66eb93069648f2b2ad19aaf0302373adbf93aff34c3ac730",
}


def default_package() -> Path:
    if cache := os.environ.get("PUB_CACHE"):
        root = Path(cache)
    elif os.name == "nt":
        root = Path(os.environ["LOCALAPPDATA"]) / "Pub" / "Cache"
    else:
        root = Path.home() / ".pub-cache"
    return root / "hosted" / "pub.dev" / f"flutter_v2ray-{VERSION}"


def restore(source: Path) -> None:
    for relative, expected in BINARIES.items():
        binary = source / relative
        if not binary.is_file():
            raise SystemExit(
                f"Missing {relative}. Run flutter pub cache add flutter_v2ray "
                f"--version {VERSION}, or specify --package-dir."
            )
        with binary.open("rb") as stream:
            actual = hashlib.file_digest(stream, "sha256").hexdigest()
        if actual != expected:
            raise SystemExit(f"SHA-256 mismatch for {relative}")
    for relative in BINARIES:
        target = VENDOR / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source / relative, target)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--package-dir", type=Path, default=default_package())
    restore(parser.parse_args().package_dir)
    print(f"Verified and restored {len(BINARIES)} Android runtime files.")
