#!/usr/bin/env python3
"""Windows-native local ReForge patch stage; uses the official CLI without bypasses."""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tarfile
import uuid
import zipfile


ROOT = pathlib.Path(__file__).resolve().parents[1]
PATCH_COMMIT = "015fe10a23ea5b919a3fda6e7da2c176517ae75d"
PATCH_VERSION = "6.1.0"
YOUTUBE_VERSION = "20.40.45"
PATCH_REPOSITORY = "SkyBotsDeveloper/YouTube-ReForge"
PACKAGE_NAME = "app.youtube.reforge"
APP_NAME = "YouTube ReForge"
CLI_SHA256 = "c25549bc17d59d2eb94fa5f86e60e9b77a02772ca88f7050f8f1276f923a9958"
PGP_FINGERPRINT = "B90DCF91EB8F1B0C46952F58D92D60A005F68783"

ENABLED = [
    "Change package name", "Custom branding", "GmsCore support",
    "Change version code", "Disable Sentry telemetry", "Predictive back gesture",
    "ReForge updater",
]
DISABLED = [
    "Disable Pairip license check", "Export all activities", "Spoof build info",
    "Spoof SIM provider", "Spoof Wi-Fi connection", "Custom network security",
    "Enable Android debugging", "Export internal data documents provider",
    "Override certificate pinning", "Disable Play Integrity", "Spoof Play Age Signals",
    "Remove screen capture restriction", "Enable ROM signature spoofing",
    "Spoof keystore security level", "Spoof root of trust", "Set target SDK version 34",
]


def fail(message: str) -> None:
    raise RuntimeError(message)


def sha256(path: pathlib.Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def run(command: list[str], *, env: dict[str, str], log_path: pathlib.Path | None = None) -> str:
    result = subprocess.run(
        command, cwd=ROOT, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        text=True, encoding="utf-8", errors="replace", check=False,
    )
    if log_path:
        log_path.write_text(result.stdout, encoding="utf-8")
    if result.returncode != 0:
        tail = "\n".join(result.stdout.splitlines()[-80:])
        fail(f"Command failed ({result.returncode}): {pathlib.Path(command[0]).name}\n{tail}")
    return result.stdout


def package_info(badging: str) -> tuple[str, int, str, int]:
    package = re.search(
        r"^package: name='([^']+)' versionCode='([^']*)' versionName='([^']*)'",
        badging, re.M,
    )
    sdk = re.search(r"^sdkVersion:'(\d+)'", badging, re.M)
    if not package or not sdk:
        fail("Cannot parse package/version/minSdk from the APK manifest.")
    return package.group(1), int(package.group(2)), package.group(3), int(sdk.group(1))


def native_libraries(path: pathlib.Path) -> dict[str, str]:
    with zipfile.ZipFile(path) as archive:
        return {
            name: hashlib.sha256(archive.read(name)).hexdigest()
            for name in archive.namelist()
            if name.startswith("lib/") and name.endswith(".so")
        }


def parse_checksums(bundle: pathlib.Path, required: list[str]) -> None:
    records: dict[str, list[str]] = {}
    for line in (bundle / "SHA256SUMS").read_text(encoding="ascii").splitlines():
        match = re.fullmatch(r"([0-9a-fA-F]{64})\s+[* ]?(.+)", line)
        if not match:
            fail("Malformed patch bundle SHA256SUMS file.")
        name = pathlib.PurePosixPath(match.group(2).replace("\\", "/")).name
        records.setdefault(name, []).append(match.group(1).lower())
    for name in required:
        path = bundle / name
        if not path.is_file() or name not in records or any(value != sha256(path) for value in records[name]):
            fail(f"Patch bundle checksum failed: {name}")


def overlay_manifest(bundle: pathlib.Path, expected_sha: str, expected_commit: str) -> dict:
    matches = []
    source = bundle / "revanced-patches-corresponding-source.tar.gz"
    with tarfile.open(source, "r:gz") as archive:
        for member in archive.getmembers():
            if member.isfile() and pathlib.PurePosixPath(member.name).name == "YOUTUBE_REFORGE_UPDATER_OVERLAY.json":
                stream = archive.extractfile(member)
                if stream is None:
                    fail("Cannot read the updater overlay manifest from corresponding source.")
                data = stream.read(1024 * 1024 + 1)
                if len(data) > 1024 * 1024:
                    fail("Updater overlay manifest exceeds the expected size limit.")
                matches.append(data)
    if len(matches) != 1 or hashlib.sha256(matches[0]).hexdigest() != expected_sha:
        fail("Updater overlay manifest does not match signed build provenance.")
    result = json.loads(matches[0])
    if result.get("sourceCommit") != expected_commit:
        fail("Updater source commit does not match the signed build provenance.")
    return result


def ensure_inside(path: pathlib.Path, parent: pathlib.Path) -> pathlib.Path:
    resolved = path.resolve()
    if not resolved.is_relative_to(parent.resolve()):
        fail(f"Refusing a path outside the project workspace: {resolved}")
    return resolved


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", default=str(ROOT / "inputs" / "youtube.apk"))
    parser.add_argument("--bundle-dir", required=True)
    parser.add_argument("--output", required=True)
    parser.add_argument("--release-sequence", type=int, required=True)
    parser.add_argument("--google-cert-sha256", required=True)
    args = parser.parse_args()

    source = pathlib.Path(args.input).resolve(strict=True)
    bundle = pathlib.Path(args.bundle_dir).resolve(strict=True)
    output = ensure_inside(pathlib.Path(args.output), ROOT)
    provenance_path = pathlib.Path(str(output) + ".provenance.json")
    log_path = pathlib.Path(str(output) + ".patch.log")
    if not source.is_file() or source.suffix.lower() != ".apk":
        fail("Input must be the authorized single universal YouTube APK.")
    if any(path.exists() for path in (output, provenance_path, log_path)):
        fail("Refusing to overwrite an existing patch-stage APK or its records.")
    if args.release_sequence < 1 or args.release_sequence > 99_999_999:
        fail("Release sequence is outside the supported positive range.")
    expected_cert = args.google_cert_sha256.upper()
    if not re.fullmatch(r"[0-9A-F]{64}", expected_cert):
        fail("Google certificate fingerprint must be 64 hexadecimal characters.")

    cli = (ROOT / "inputs" / "revanced-cli-6.0.0-all.jar").resolve(strict=True)
    if sha256(cli) != CLI_SHA256:
        fail("The local CLI does not match the pinned official ReVanced CLI 6.0.0 digest.")
    java = shutil.which("java")
    python = sys.executable
    if not java:
        fail("Java was not found on PATH.")
    build_tools = ROOT / ".work" / "android-build-tools-36.0.0"
    aapt = build_tools / "aapt.exe"
    apksigner_jar = build_tools / "lib" / "apksigner.jar"
    for tool in (aapt, apksigner_jar):
        if not tool.is_file():
            fail(f"Required lightweight Android Build Tools file is missing: {tool.name}")

    profile_path = ROOT / "config" / "release-profile.json"
    pins_path = ROOT / "UPSTREAM_PINS.json"
    profile = json.loads(profile_path.read_text(encoding="utf-8"))
    pins = json.loads(pins_path.read_text(encoding="utf-8"))
    pin = pins["revanced_patches"]
    target = profile["upstream"]
    if (pin["commit"], pin["version"], pin["supported_youtube_max"]) != (PATCH_COMMIT, PATCH_VERSION, YOUTUBE_VERSION):
        fail("Patch script constants differ from UPSTREAM_PINS.json.")
    if (target["commit"], target["version"], target["supportedYoutubeVersion"]) != (PATCH_COMMIT, PATCH_VERSION, YOUTUBE_VERSION):
        fail("Patch script constants differ from the release profile.")
    if profile.get("explicitlyEnabled") != ENABLED or profile.get("explicitlyDisabled") != DISABLED:
        fail("The release profile no longer matches the audited safe feature selection.")

    rvp_name = f"revanced-patches-{PATCH_VERSION}.rvp"
    sig_name = rvp_name + ".asc"
    bundle_name = rvp_name + ".sigstore.json"
    key_name = "revanced-patches-public-key.gpg"
    source_name = "revanced-patches-corresponding-source.tar.gz"
    provenance_name = "build-provenance.json"
    required_files = [rvp_name, sig_name, bundle_name, key_name, source_name, provenance_name]
    parse_checksums(bundle, required_files)
    build_provenance = json.loads((bundle / provenance_name).read_text(encoding="utf-8"))
    artifact = build_provenance.get("artifact", {})
    patch_source = build_provenance.get("patch_source", {})
    overlay = build_provenance.get("reforge_updater_overlay", {})
    verification = build_provenance.get("verification", {})
    if (patch_source.get("commit"), patch_source.get("version"), patch_source.get("license")) != (PATCH_COMMIT, PATCH_VERSION, "GNU GPL version 3"):
        fail("Signed build provenance does not identify the pinned official GPL source.")
    if artifact.get("file") != rvp_name or artifact.get("sha256") != sha256(bundle / rvp_name):
        fail("RVP digest differs from signed build provenance.")
    if artifact.get("signed") is not True or artifact.get("cli_provenance_verified") is not True:
        fail("Build provenance does not mark the RVP as signed and CLI-verified.")
    if artifact.get("pgp_signer_fingerprint") != PGP_FINGERPRINT:
        fail("RVP PGP identity differs from the pinned ReForge signer.")
    if verification.get("official_cli_signature_and_provenance_verified") is not True or verification.get("cli_bypass_used") is not False:
        fail("Build provenance does not record official CLI verification with no bypass.")
    overlay_commit = overlay.get("source_commit", "")
    if not re.fullmatch(r"(?:[0-9a-f]{40}|[0-9a-f]{64})", overlay_commit):
        fail("Updater overlay source commit is malformed.")
    if (overlay.get("patch_name"), overlay.get("license"), overlay.get("included_in_bundle")) != (
        "ReForge updater", "GPL-3.0-only", True
    ):
        fail("Build provenance does not identify the ReForge updater overlay.")
    overlay_info = overlay_manifest(bundle, overlay["manifest_sha256"], overlay_commit)

    work_root = (ROOT / ".work").resolve()
    work_root.mkdir(exist_ok=True)
    work = work_root / ("patch-local-" + uuid.uuid4().hex)
    work = ensure_inside(work, work_root)
    work.mkdir()
    try:
        cli_home = work_root / "cli-home"
        cli_home.mkdir(exist_ok=True)
        env = os.environ.copy()
        catalog_path = work / "official-cli-catalog.txt"
        catalog = run([
            java, f"-Duser.home={cli_home}", "-jar", str(cli), "list-patches",
            "-p", str(bundle / rvp_name), "-k", str(bundle / key_name),
            "-s", str(bundle / sig_name), "-a", str(bundle / bundle_name),
            "-r", PATCH_REPOSITORY, "--filter-package-name", "com.google.android.youtube",
            "--packages", "--versions", "--options",
        ], env=env, log_path=catalog_path)
        for patch in ENABLED + DISABLED:
            if f"Name: {patch}" not in catalog:
                fail(f"Official CLI catalog is missing the required named patch: {patch}")
        if YOUTUBE_VERSION not in catalog:
            fail("Official CLI does not list the verified YouTube target version.")

        inspect = run([
            python, str(ROOT / "scripts" / "inspect-source-apk.py"), str(source),
            "--expected-cert-sha256", expected_cert,
        ], env=env)
        source_inspection = json.loads(inspect)
        schemes = set(source_inspection.get("signatureSchemesVerified", []))
        certs = {item.upper() for item in source_inspection.get("signerCertificateSha256", [])}
        if not {"v2", "v3", "v3.1"}.issubset(schemes) or expected_cert not in certs:
            fail("Source APK v2/v3/v3.1 signing lineage does not match the pinned Google certificate.")
        run([java, "-jar", str(apksigner_jar), "verify", "--verbose", str(source)], env=env)
        source_badging = run([str(aapt), "dump", "badging", str(source)], env=env)
        source_xml = run([str(aapt), "dump", "xmltree", str(source), "AndroidManifest.xml"], env=env)
        if re.search(r"A: (?:android:)?split=", source_xml):
            fail("Source is a split APK; a full authorized split set is required.")
        source_package, source_code, source_version, source_sdk = package_info(source_badging)
        if source_package != "com.google.android.youtube" or source_version != YOUTUBE_VERSION or source_sdk < 28:
            fail("Source APK package, supported YouTube version, or Android minimum is incompatible.")
        source_libs = native_libraries(source)
        source_abis = sorted({name.split("/", 2)[1] for name in source_libs})
        if not source_abis:
            fail("Source APK contains no verified native architectures.")
        version_code = 2_000_000_000 + args.release_sequence
        if version_code <= source_code or version_code > 2_147_483_647:
            fail("ReForge versionCode is not monotonic or exceeds Android's signed 32-bit limit.")

        icon_dir = work / "icon"
        run([python, str(ROOT / "branding" / "generate_icon.py"), "--output-dir", str(icon_dir)], env=env)
        icon_path = str(icon_dir).replace("\\", "/")
        stage = work / "patched-stage.apk"
        patch_log_path = work / "patch.log"
        command = [
            java, f"-Duser.home={cli_home}", "-jar", str(cli), "patch",
            "-p", str(bundle / rvp_name), "-k", str(bundle / key_name),
            "-s", str(bundle / sig_name), "-a", str(bundle / bundle_name),
            "-r", PATCH_REPOSITORY,
            "-e", "Change package name", f"-OPackage name={PACKAGE_NAME}",
            "-e", "Custom branding", f"-OApp name={APP_NAME}", f"-OCustom icon={icon_path}",
            "-e", "GmsCore support",
            "-e", "Change version code", f"-OVersion code={version_code}",
            "-e", "Disable Sentry telemetry", "-e", "Predictive back gesture",
            "-e", "ReForge updater",
        ]
        for patch in DISABLED:
            command.extend(["-d", patch])
        command.extend(["-o", str(stage), str(source)])
        patch_log = run(command, env=env, log_path=patch_log_path)
        applied = list(dict.fromkeys(re.findall(r'INFO:\s+"([^"]+)" succeeded', patch_log)))
        missing = sorted(set(ENABLED) - set(applied))
        if missing:
            fail("CLI did not confirm the required enabled patches: " + ", ".join(missing))
        conflicts = sorted(set(DISABLED) & set(applied))
        if conflicts:
            fail("A safety-excluded patch was applied: " + ", ".join(conflicts))

        run([java, "-jar", str(apksigner_jar), "verify", "--verbose", "--print-certs", str(stage)], env=env)
        stage_badging = run([str(aapt), "dump", "badging", str(stage)], env=env)
        stage_permissions = run([str(aapt), "dump", "permissions", str(stage)], env=env)
        stage_xml = run([str(aapt), "dump", "xmltree", str(stage), "AndroidManifest.xml"], env=env)
        out_package, out_code, out_version, out_sdk = package_info(stage_badging)
        if out_package != PACKAGE_NAME or out_code != version_code or out_version != YOUTUBE_VERSION or out_sdk != source_sdk:
            fail("Patched APK package/version/minSdk differs from the validated release profile.")
        if f"application-label:'{APP_NAME}'" not in stage_badging:
            fail("The ReForge application label was not applied.")
        if "android.permission.REQUEST_INSTALL_PACKAGES" not in stage_permissions:
            fail("Updater manifest is missing Android's user-approved install permission.")
        if "app.youtube.reforge.updater.UpdateInstallReceiver" not in stage_xml:
            fail("Updater manifest is missing its private install-status receiver.")
        dex_blobs = []
        with zipfile.ZipFile(stage) as archive:
            bad_member = archive.testzip()
            if bad_member:
                fail(f"Patched APK ZIP CRC failed at {bad_member}.")
            for name in archive.namelist():
                if re.fullmatch(r"classes(?:\d+)?\.dex", pathlib.PurePosixPath(name).name):
                    dex_blobs.append(archive.read(name))
        dex = b"".join(dex_blobs)
        for class_name in (
            b"UpdaterPreference", b"GitHubDeviceFlowClient", b"GitHubPrivateUpdateChecker",
            b"ReleaseVerifier", b"AndroidUpdateInstaller", b"UpdateInstallReceiver",
        ):
            if class_name not in dex:
                fail(f"Updater bytecode is not embedded in the APK: {class_name.decode('ascii')}")
        if re.search(rb"(?:ghp_|github_pat_|gho_)[A-Za-z0-9_]{20,}", dex):
            fail("A credential-like GitHub token string was found in the APK dex files.")
        patched_libs = native_libraries(stage)
        if patched_libs != source_libs:
            fail("Patch changed or dropped source native libraries or architectures.")

        stage_sha = sha256(stage)
        output.parent.mkdir(parents=True, exist_ok=True)
        props = {
            "source": {"packageName": source_package, "versionCode": source_code, "versionName": source_version,
                       "minSdk": source_sdk, "abis": source_abis},
            "stage": {"packageName": out_package, "versionCode": out_code, "versionName": out_version,
                      "minSdk": out_sdk, "abis": source_abis},
        }
        provenance = {
            "schema": "youtube-reforge-apk-provenance/v1",
            "source": {
                "fileName": source.name, "sha256": sha256(source),
                "googleSignerCertificateSha256": expected_cert,
                "verifiedSignerCertificateSha256": source_inspection["signerCertificateSha256"],
                "verifiedRotationLineage": source_inspection.get("verifiedRotationLineage", []),
                "signatureSchemesVerified": source_inspection["signatureSchemesVerified"],
                "sourceProvenance": source_inspection["sourceProvenance"], **props["source"],
            },
            "patchBundle": {
                "repository": "https://gitlab.com/revanced/revanced-patches", "version": PATCH_VERSION,
                "commit": PATCH_COMMIT, "license": "GNU GPL version 3", "cli": "6.0.0",
                "cliJarSha256": CLI_SHA256, "rvpSha256": sha256(bundle / rvp_name),
                "pgpSignatureSha256": sha256(bundle / sig_name),
                "sigstoreAttestationSha256": sha256(bundle / bundle_name),
                "pgpPublicKeySha256": sha256(bundle / key_name),
                "profileSha256": sha256(profile_path), "reforgeUpdaterOverlay": overlay,
                "sigstoreProvenanceVerifiedByOfficialCli": True,
                "officialCliVerificationBypassUsed": False,
            },
            "stage": {"fileName": output.name, "sha256": stage_sha, **props["stage"]},
            "verification": {
                "sourceApkSignatureVerified": True, "googleCertificateMatch": True,
                "cliSignatureAndAttestationVerified": True, "verificationBypassUsed": False,
                "nativeLibrariesPreserved": True, "patchStageApkSignatureVerified": True,
                "updaterClassesAndManifestVerified": True,
            },
            "patchResults": {
                "appliedCount": len(applied), "appliedPatches": applied,
                "patchLogSha256": sha256(patch_log_path),
                "explicitlyEnabled": ENABLED, "explicitlyDisabled": DISABLED,
                "releaseSequence": args.release_sequence,
                "versionCodeStrategy": "2000000000 + GitHub Actions run_number",
                "settingsPolicy": profile["settingsPolicy"],
            },
            "features": {
                "upstreamDefaultEnabledPatches": True, "customBranding": True,
                "stablePackageIdentity": True, "officialGmsCoreSupport": True,
                "disableSentryTelemetry": True, "predictiveBackGesture": True,
                "monotonicVersionCode": True, "inAppUpdater": True,
                "inAppUpdaterPatchEmbedded": True,
                "inAppUpdaterClientIdConfigured": overlay_info.get("githubAppClientIdConfigured") is True,
                "inAppUpdaterDeviceTested": False,
                "safetySensitiveExclusionsApplied": True,
            },
        }
        staged_provenance = work / "stage.provenance.json"
        staged_provenance.write_text(json.dumps(provenance, indent=2) + "\n", encoding="utf-8")
        for source_file, destination in ((stage, output), (staged_provenance, provenance_path), (patch_log_path, log_path)):
            if destination.exists():
                fail(f"Refusing to overwrite a file created during patching: {destination.name}")
            shutil.copyfile(source_file, destination)
        print(f"Created local patch stage: {output}")
        print(f"Stage SHA-256: {stage_sha}")
        print(f"Applied patches: {len(applied)}; updater bytecode and Android install manifest verified.")
        print(f"Updater client ID configured: {provenance['features']['inAppUpdaterClientIdConfigured']}; device test: not performed.")
        return 0
    finally:
        resolved_work = work.resolve()
        if resolved_work.parent != work_root.resolve() or not resolved_work.name.startswith("patch-local-"):
            fail("Refusing to clean an unexpected workspace path.")
        shutil.rmtree(resolved_work, ignore_errors=False)


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as error:
        print(f"ERROR: {error}", file=sys.stderr)
        raise SystemExit(1)

