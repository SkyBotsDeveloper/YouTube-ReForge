#!/usr/bin/env python3
"""Create canonical update metadata from a release-signed ReForge APK."""

import argparse
import hashlib
import re
import subprocess
import sys
import zipfile
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import urlsplit

PACKAGE = "app.youtube.reforge"
CERT_SHA256 = "812667ABD96451D0D4C635706F290F08163242E298C34AF8BD30F1E7B0152780"
ABIS = {"arm64-v8a", "armeabi-v7a", "x86", "x86_64"}


def run(args):
    return subprocess.run(args, check=True, capture_output=True, text=True, encoding="utf-8", errors="strict").stdout


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("apk", type=Path)
    parser.add_argument("--url", required=True, help="HTTPS URL on the owner-authorized update host")
    parser.add_argument("--allowed-host", action="append", required=True, help="Host compiled into the update client's allowlist; repeat as needed")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--aapt", default="aapt")
    parser.add_argument("--apksigner", default="apksigner")
    parser.add_argument("--apksigner-jar", type=Path, help="Use the official Android Build Tools apksigner JAR directly (useful from Windows).")
    args = parser.parse_args()

    apk = args.apk.resolve(strict=True)
    if not apk.is_file() or apk.suffix.lower() != ".apk":
        raise SystemExit("Input must be one APK file.")
    if args.output.exists():
        raise SystemExit("Refusing to overwrite existing metadata.")
    url = urlsplit(args.url)
    hosts = {host.lower() for host in args.allowed_host}
    if (url.scheme != "https" or not url.hostname or url.username or url.password or url.fragment
            or url.port not in (None, 443) or url.hostname.lower() not in hosts or not url.path):
        raise SystemExit("APK URL must use HTTPS on the default TLS port and an explicitly allowed host.")

    signer_command = [args.apksigner]
    if args.apksigner_jar:
        signer_command = ["java", "-jar", str(args.apksigner_jar.resolve(strict=True))]
    signature_output = run([*signer_command, "verify", "--verbose", "--print-certs", str(apk)])
    matches = re.findall(
        r"^Signer(?:\s+#\d+|\s+\([^)]*\))\s+certificate SHA-256 digest:\s*([0-9a-fA-F:]+)",
        signature_output,
        re.M,
    )
    if len(matches) != 1:
        raise SystemExit("Cannot find a verified APK signer certificate digest.")
    signer = matches[0].replace(":", "").upper()
    if signer != CERT_SHA256:
        raise SystemExit("APK is not signed by the existing persistent ReForge v2 release identity.")

    badging = run([args.aapt, "dump", "badging", str(apk)])
    package = re.search(r"^package: name='([^']+)' versionCode='([^']*)' versionName='([^']*)'", badging, re.M)
    sdk = re.search(r"^sdkVersion:'([0-9]+)'", badging, re.M)
    if not package or not sdk:
        raise SystemExit("Cannot read APK package/version/minSdk manifest metadata.")
    package_name, version_code, version_name = package.groups()
    if package_name != PACKAGE:
        raise SystemExit("APK package ID does not match the stable ReForge identity.")
    minimum_sdk = int(sdk.group(1))
    if minimum_sdk < 28:
        raise SystemExit("APK manifest must genuinely require Android 9 / API 28 or newer.")
    if not version_code.isdecimal() or int(version_code) < 1:
        raise SystemExit("APK versionCode is invalid.")
    if not re.fullmatch(r"[A-Za-z0-9._+-]{1,96}", version_name):
        raise SystemExit("APK versionName is invalid for the signed canonical format.")
    if re.search(r"\bsplit='[^']+'", package.group(0)):
        raise SystemExit("Split APKs cannot be advertised as a single update APK.")

    with zipfile.ZipFile(apk) as archive:
        corrupt_entry = archive.testzip()
        if corrupt_entry:
            raise SystemExit(f"APK ZIP integrity check failed at {corrupt_entry}.")
        native_abis = {part[1] for name in archive.namelist()
                       if len(part := Path(name).parts) > 2 and part[0] == "lib"}
    if native_abis - ABIS:
        raise SystemExit("APK contains an architecture not supported by the metadata schema.")
    # An APK with no native libraries is architecture-independent.
    release_abis = sorted(native_abis or ABIS)
    digest = hashlib.sha256()
    with apk.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    published = datetime.now(timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")
    content = (
        "schema=youtube-reforge-release-v1\n"
        "channel=stable\n"
        f"packageName={PACKAGE}\n"
        f"versionName={version_name}\n"
        f"versionCode={int(version_code)}\n"
        f"minSdk={minimum_sdk}\n"
        f"abis={','.join(release_abis)}\n"
        f"signingCertificateSha256={CERT_SHA256.lower()}\n"
        f"apkUrl={args.url}\n"
        f"apkSize={apk.stat().st_size}\n"
        f"apkSha256={digest.hexdigest()}\n"
        f"publishedAt={published}\n"
    )
    output = args.output.resolve()
    output.parent.mkdir(parents=True, exist_ok=True)
    with output.open("x", encoding="ascii", newline="\n") as stream:
        stream.write(content)
    print(f"Created canonical metadata for {apk.name}: {output}")
    print(f"package={package_name} version={version_name} versionCode={version_code} minSdk={minimum_sdk} abis={','.join(release_abis)}")
    print(f"apkSha256={digest.hexdigest()} signingCertificateSha256={signer}")
    print("Sign the metadata with scripts/sign-update-metadata.ps1; do not publish it without the matching detached signature.")


if __name__ == "__main__":
    try:
        main()
    except subprocess.CalledProcessError as exc:
        sys.stderr.write(exc.stderr or "Verified Android SDK tools failed.\n")
        raise SystemExit(exc.returncode or 1)
