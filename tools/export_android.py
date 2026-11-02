#!/usr/bin/env python3
"""Build the portrait APK with a persistent local signing key, without publishing."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import secrets
import shutil
import subprocess
import sys


ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default=os.environ.get("GODOT_BIN") or shutil.which("godot") or "/Applications/Godot.app/Contents/MacOS/Godot")
    parser.add_argument("--output", type=Path, default=ROOT / "build/android/WolfMoon-Remastered-0.1.0.apk")
    parser.add_argument("--signing-dir", type=Path, default=Path(os.environ.get("WOLFMOON_ANDROID_SIGNING_DIR", Path.home() / ".local/share/wolfmoon-remastered/android-signing")))
    args = parser.parse_args()
    signing = args.signing_dir.expanduser().resolve()
    if signing.is_relative_to(ROOT):
        parser.error("Keep signing credentials outside the repository.")
    signing.mkdir(parents=True, exist_ok=True, mode=0o700)
    signing.chmod(0o700)
    credentials_file = signing / "credentials.json"
    keystore = signing / "wolfmoon-release.keystore"
    if credentials_file.exists() != keystore.exists():
        parser.error("Restore the matching local keystore and credentials before building.")
    if not credentials_file.exists():
        keytool = shutil.which("keytool")
        if not keytool:
            parser.error("OpenJDK 17 and keytool are required.")
        credentials = {"alias": "wolfmoon", "password": secrets.token_hex(24)}
        env = dict(os.environ, WOLFMOON_ANDROID_KEY_PASSWORD=credentials["password"])
        result = subprocess.run([
            keytool, "-genkeypair", "-noprompt", "-keystore", str(keystore),
            "-storetype", "PKCS12", "-alias", credentials["alias"],
            "-keyalg", "RSA", "-keysize", "3072", "-validity", "10000",
            "-dname", "CN=Wolf Moon Remastered, O=PilotOfAsuka",
            "-storepass:env", "WOLFMOON_ANDROID_KEY_PASSWORD",
            "-keypass:env", "WOLFMOON_ANDROID_KEY_PASSWORD",
        ], env=env, capture_output=True, text=True)
        if result.returncode:
            raise RuntimeError("Could not generate the APK signing key.")
        keystore.chmod(0o600)
        descriptor = os.open(credentials_file, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
        with os.fdopen(descriptor, "w") as output:
            json.dump(credentials, output)
    else:
        credentials_file.chmod(0o600)
        keystore.chmod(0o600)
        credentials = json.loads(credentials_file.read_text())
    env = dict(os.environ,
        GODOT_ANDROID_KEYSTORE_RELEASE_PATH=str(keystore),
        GODOT_ANDROID_KEYSTORE_RELEASE_USER=credentials["alias"],
        GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=credentials["password"])
    apk = args.output.expanduser().resolve()
    apk.parent.mkdir(parents=True, exist_ok=True)
    log = ROOT / "build/android-export.log"
    log.parent.mkdir(parents=True, exist_ok=True)
    print("Building signed portrait APK…", flush=True)
    with log.open("w") as output:
        process = subprocess.Popen([
            args.godot, "--headless", "--path", str(ROOT / "game"),
            "--export-release", "Android Portrait", str(apk),
        ], env=env, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        for line in process.stdout:
            output.write(line.replace(credentials["password"], "[redacted]"))
        result = process.wait()
    if result or not apk.is_file():
        raise RuntimeError(f"APK export failed. See {log}")
    print(f"APK: {apk}\nSize: {apk.stat().st_size / 1048576:.1f} MiB")
    print(f"SHA-256: {hashlib.sha256(apk.read_bytes()).hexdigest()}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, RuntimeError) as error:
        print(error, file=sys.stderr)
        sys.exit(1)
