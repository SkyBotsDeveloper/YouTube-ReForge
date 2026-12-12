#!/usr/bin/env bash
set -Eeuo pipefail

# Patch one verified universal Google-signed YouTube APK from a
# ReVanced-documented full-APK source with the signed ReForge RVP.
# This script never uses a CLI verification bypass.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INPUT="${1:-$ROOT/inputs/youtube.apk}"
BUNDLE_DIR="${REFORGE_PATCH_BUNDLE_DIR:-$ROOT/inputs/trusted-rvp}"
CLI="${REFORGE_CLI_JAR:-$ROOT/inputs/revanced-cli-6.0.0-all.jar}"
OUTPUT="${REFORGE_STAGE_APK_OUTPUT:-$ROOT/output/youtube-reforge-stage.apk}"
EXPECTED_GOOGLE_CERT="${REFORGE_YOUTUBE_CERT_SHA256:-}"
RELEASE_SEQUENCE="${REFORGE_ANDROID_RELEASE_SEQUENCE:-}"
EXPECTED_PGP_FINGERPRINT="B90DCF91EB8F1B0C46952F58D92D60A005F68783"
CLI_SHA256="c25549bc17d59d2eb94fa5f86e60e9b77a02772ca88f7050f8f1276f923a9958"
PATCHES_SHA="015fe10a23ea5b919a3fda6e7da2c176517ae75d"
PATCHES_VERSION="6.1.0"
SUPPORTED_YOUTUBE="20.40.45"
PATCH_REPOSITORY="SkyBotsDeveloper/YouTube-ReForge"
PACKAGE_NAME="app.youtube.reforge"
APP_NAME="YouTube ReForge"

die() { echo "ERROR: $*" >&2; exit 1; }
need_file() { [[ -f "$1" ]] || die "Required file is missing: $1"; }
need_command() { command -v "$1" >/dev/null 2>&1 || die "Required command is missing: $1"; }

[[ -f "$INPUT" ]] || die "The authorized original YouTube APK is missing: $INPUT"
[[ "${INPUT,,}" == *.apk ]] || die 'Provide one universal/base APK file. Split sets and app bundles need a verified official merge step first.'
[[ ! -e "$OUTPUT" && ! -e "$OUTPUT.provenance.json" && ! -e "$OUTPUT.patch.log" ]] || die 'Refusing to overwrite an existing patch-stage APK or release record.'
[[ -n "$EXPECTED_GOOGLE_CERT" ]] || die 'Set REFORGE_YOUTUBE_CERT_SHA256 to the independently verified Google Play signing-certificate SHA-256 before patching.'
[[ "$EXPECTED_GOOGLE_CERT" =~ ^[[:xdigit:]]{64}$ ]] || die 'REFORGE_YOUTUBE_CERT_SHA256 must be exactly 64 hexadecimal characters.'
[[ "$RELEASE_SEQUENCE" =~ ^[1-9][0-9]{0,8}$ ]] || die 'Set REFORGE_ANDROID_RELEASE_SEQUENCE to the positive GitHub Actions run_number.'
need_file "$CLI"
need_file "$BUNDLE_DIR/revanced-patches-$PATCHES_VERSION.rvp"
need_file "$BUNDLE_DIR/revanced-patches-$PATCHES_VERSION.rvp.asc"
need_file "$BUNDLE_DIR/revanced-patches-$PATCHES_VERSION.rvp.sigstore.json"
need_file "$BUNDLE_DIR/revanced-patches-public-key.gpg"
need_file "$BUNDLE_DIR/revanced-patches-corresponding-source.tar.gz"
need_file "$BUNDLE_DIR/build-provenance.json"
need_file "$BUNDLE_DIR/SHA256SUMS"
need_command java
need_command python3
need_command aapt
need_command apksigner
need_command sha256sum
need_command gpg

CLI="$(realpath "$CLI")"
INPUT="$(realpath "$INPUT")"
RVP="$BUNDLE_DIR/revanced-patches-$PATCHES_VERSION.rvp"
RVP_ASC="$RVP.asc"
RVP_ATTESTATION="$RVP.sigstore.json"
PUBLIC_KEY="$BUNDLE_DIR/revanced-patches-public-key.gpg"

python3 - "$ROOT/UPSTREAM_PINS.json" "$ROOT/config/release-profile.json" "$PATCHES_SHA" "$PATCHES_VERSION" "$SUPPORTED_YOUTUBE" <<'PY'
import json, pathlib, sys
pins = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))
profile = json.loads(pathlib.Path(sys.argv[2]).read_text(encoding="utf-8"))
source = pins["revanced_patches"]
target = profile["upstream"]
if (source["commit"], source["version"], source["supported_youtube_max"]) != tuple(sys.argv[3:6]):
    raise SystemExit("Patch script pins differ from UPSTREAM_PINS.json.")
if (target["commit"], target["version"], target["supportedYoutubeVersion"]) != tuple(sys.argv[3:6]):
    raise SystemExit("Release profile differs from the pinned official upstream.")
if profile["application"]["packageName"] != "app.youtube.reforge":
    raise SystemExit("Unexpected ReForge application identity in the selected release profile.")
enabled = ["Change package name", "Custom branding", "GmsCore support", "Change version code", "Disable Sentry telemetry", "Predictive back gesture", "ReForge updater"]
if profile.get("explicitlyEnabled") != enabled:
    raise SystemExit("Release profile does not match the audited maximum safe feature set.")
if profile.get("versionCodeStrategy", {}).get("formula") != "2000000000 + GitHub Actions run_number":
    raise SystemExit("Release profile versionCode strategy is missing or changed.")
if "Preserve upstream patch defaults and user-configurable ReVanced settings" not in profile.get("settingsPolicy", ""):
    raise SystemExit("Release profile does not preserve upstream user-configurable settings.")
excluded = [
    "Disable Pairip license check", "Export all activities", "Spoof build info",
    "Spoof SIM provider", "Spoof Wi-Fi connection", "Custom network security",
    "Enable Android debugging", "Export internal data documents provider",
    "Override certificate pinning", "Disable Play Integrity", "Spoof Play Age Signals",
    "Remove screen capture restriction", "Enable ROM signature spoofing",
    "Spoof keystore security level", "Spoof root of trust", "Set target SDK version 34",
]
if profile.get("explicitlyDisabled") != excluded:
    raise SystemExit("Release profile does not match the documented safety exclusions.")
PY

python3 - "$BUNDLE_DIR" "$PATCHES_VERSION" "$PATCHES_SHA" <<'PY'
import hashlib, json, pathlib, re, sys
root = pathlib.Path(sys.argv[1])
version, commit = sys.argv[2:]
required = [
    f"revanced-patches-{version}.rvp",
    "revanced-patches-corresponding-source.tar.gz",
    "build-provenance.json",
    f"revanced-patches-{version}.rvp.asc",
    f"revanced-patches-{version}.rvp.sigstore.json",
    "revanced-patches-public-key.gpg",
]
lines = (root / "SHA256SUMS").read_text(encoding="ascii").splitlines()
checks = {}
for line in lines:
    match = re.fullmatch(r"([0-9a-fA-F]{64})\s+[* ]?(.+)", line)
    if not match:
        raise SystemExit("Malformed SHA256SUMS entry.")
    checks.setdefault(pathlib.PurePosixPath(match.group(2).replace("\\", "/")).name, []).append(match.group(1).lower())
for name in required:
    path = root / name
    if not path.is_file() or name not in checks:
        raise SystemExit(f"Bundle checksum inventory is missing {name}.")
    digest = hashlib.sha256(path.read_bytes()).hexdigest()
    if any(value != digest for value in checks[name]):
        raise SystemExit(f"SHA256SUMS does not match {name}.")
provenance = json.loads((root / "build-provenance.json").read_text(encoding="utf-8"))
source = provenance.get("patch_source", {})
artifact = provenance.get("artifact", {})
verification = provenance.get("verification", {})
overlay = provenance.get("reforge_updater_overlay", {})
if (source.get("commit"), source.get("version"), source.get("license")) != (commit, version, "GNU GPL version 3"):
    raise SystemExit("RVP build provenance does not match the pinned official source.")
if artifact.get("file") != f"revanced-patches-{version}.rvp" or not artifact.get("signed") or not artifact.get("cli_provenance_verified"):
    raise SystemExit("RVP provenance does not mark the expected bundle as signed and CLI-verified.")
rvp_digest = hashlib.sha256((root / f"revanced-patches-{version}.rvp").read_bytes()).hexdigest()
if artifact.get("sha256") != rvp_digest:
    raise SystemExit("RVP digest does not match the build provenance record.")
if verification.get("official_cli_signature_and_provenance_verified") is not True or verification.get("cli_bypass_used") is not False:
    raise SystemExit("Build provenance lacks successful no-bypass official CLI verification.")
if (not re.fullmatch(r"(?:[0-9a-f]{40}|[0-9a-f]{64})", overlay.get("source_commit", ""))
        or overlay.get("patch_name") != "ReForge updater"
        or overlay.get("license") != "GPL-3.0-only"
        or overlay.get("included_in_bundle") is not True
        or not re.fullmatch(r"[0-9a-f]{64}", overlay.get("manifest_sha256", ""))):
    raise SystemExit("Signed patch bundle lacks the pinned ReForge updater overlay provenance.")
PY

actual_cli_sha="$(sha256sum "$CLI" | awk '{print $1}')"
[[ "$actual_cli_sha" == "$CLI_SHA256" ]] || die 'CLI JAR does not match the pinned official ReVanced CLI 6.0.0 digest.'
actual_key_fingerprint="$(gpg --batch --show-keys --with-colons "$PUBLIC_KEY" | awk -F: '$1 == "fpr" { print toupper($10); exit }')"
[[ "$actual_key_fingerprint" == "$EXPECTED_PGP_FINGERPRINT" ]] || die 'RVP trust key does not match the pinned persistent ReForge signer fingerprint.'

WORK_PARENT="${TMPDIR:-/tmp}"
mkdir -p "$WORK_PARENT"
WORK="$(mktemp -d "$WORK_PARENT/youtube-reforge-patch.XXXXXX")"
cleanup() {
  case "$WORK" in
    "$WORK_PARENT"/youtube-reforge-patch.*) rm -rf -- "$WORK" ;;
    *) echo "Refusing to clean unexpected temporary path $WORK" >&2; return 1 ;;
  esac
}
trap cleanup EXIT

echo 'Verifying the PGP signature and GitHub build attestation with the official CLI…'
java -jar "$CLI" list-patches \
  -p "$RVP" -k "$PUBLIC_KEY" -s "$RVP_ASC" -a "$RVP_ATTESTATION" \
  -r "$PATCH_REPOSITORY" --filter-package-name com.google.android.youtube \
  --packages --versions --options >"$WORK/patch-catalog.txt" 2>&1 || {
    cat "$WORK/patch-catalog.txt" >&2
    die 'Official CLI trust verification or patch catalog load failed.'
  }
for patch in 'Change package name' 'Custom branding' 'GmsCore support' \
  'Change version code' 'Disable Sentry telemetry' 'Predictive back gesture' 'ReForge updater' \
  'Disable Pairip license check' 'Export all activities' 'Spoof build info' \
  'Spoof SIM provider' 'Spoof Wi-Fi connection' 'Custom network security' \
  'Enable Android debugging' 'Export internal data documents provider' \
  'Override certificate pinning' 'Disable Play Integrity' 'Spoof Play Age Signals' \
  'Remove screen capture restriction' 'Enable ROM signature spoofing' \
  'Spoof keystore security level' 'Spoof root of trust' 'Set target SDK version 34'; do
  grep -Fq "Name: $patch" "$WORK/patch-catalog.txt" || die "The trusted bundle lacks the required $patch patch."
done
grep -Fq "$SUPPORTED_YOUTUBE" "$WORK/patch-catalog.txt" || die "The trusted bundle does not declare YouTube $SUPPORTED_YOUTUBE compatibility."
for option in 'Name: Package name' 'Name: App name' 'Name: Custom icon' 'Name: Version code'; do
  grep -Fq "$option" "$WORK/patch-catalog.txt" || die "The trusted CLI catalog lacks required branding option $option."
done

INPUT_SHA256="$(sha256sum "$INPUT" | awk '{print $1}')"
echo 'Verifying APK structure, all APK signature schemes, and any proof-of-rotation lineage…'
python3 "$ROOT/scripts/inspect-source-apk.py" "$INPUT" \
  --expected-cert-sha256 "$EXPECTED_GOOGLE_CERT" >"$WORK/input-inspection.json" || \
  die 'The source APK structure, signature schemes, pinned signer, or key-rotation lineage failed verification.'
apksigner verify --verbose --print-certs "$INPUT" >"$WORK/input-signature.txt" 2>&1 || {
  cat "$WORK/input-signature.txt" >&2
  die 'The input APK signature did not pass apksigner verification.'
}
python3 - "$WORK/input-signature.txt" "$WORK/input-inspection.json" "$EXPECTED_GOOGLE_CERT" <<'PY'
import json, pathlib, re, sys
signature_text = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8", errors="strict")
inspection = json.loads(pathlib.Path(sys.argv[2]).read_text(encoding="utf-8"))
expected = sys.argv[3].upper()
schemes = set(inspection.get("signatureSchemesVerified", []))
if not {"v2", "v3", "v3.1"}.issubset(schemes):
    raise SystemExit("Independent inspection did not verify v2, v3, and v3.1 APK signatures.")
certificates = {item.upper() for item in inspection.get("signerCertificateSha256", [])}
if expected not in certificates:
    raise SystemExit("Pinned Google signing certificate is absent from the APK's verified signing lineage.")
lineage = inspection.get("verifiedRotationLineage", [])
if lineage and lineage[0].get("certificateSha256", "").upper() != expected:
    raise SystemExit("The APK signing rotation does not originate from the pinned Google certificate.")
apksigner_certificates = {value.upper() for value in re.findall(
    r"^Signer(?:\s+#\d+|\s+\([^)]*\))\s+certificate SHA-256 digest:\s*([0-9A-Fa-f:]+)",
    signature_text,
    re.M,
)}
apksigner_certificates = {value.replace(":", "") for value in apksigner_certificates}
if not apksigner_certificates:
    raise SystemExit("apksigner did not report a verified signer certificate.")
if not apksigner_certificates.issubset(certificates):
    raise SystemExit("apksigner reports a signer not accounted for by the independently verified APK signing schemes.")
print("Source signature verified by apksigner and independent v2/v3/v3.1 verification; pinned signer/lineage matches.")
PY
actual_google_cert="${EXPECTED_GOOGLE_CERT^^}"

aapt dump badging "$INPUT" >"$WORK/input-badging.txt"
aapt dump xmltree "$INPUT" AndroidManifest.xml >"$WORK/input-manifest-tree.txt"
if grep -Eq 'A: (android:)?split=' "$WORK/input-manifest-tree.txt"; then
  die 'Input is a split APK. Provide the complete authorized split set and an official merge to a universal APK.'
fi
python3 - "$WORK/input-badging.txt" "$INPUT" "$SUPPORTED_YOUTUBE" "$RELEASE_SEQUENCE" "$WORK/source-properties.json" <<'PY'
import re, sys, zipfile
import json
from pathlib import PurePosixPath

badging, apk, expected_version, sequence, properties_path = sys.argv[1:]
text = open(badging, encoding="utf-8", errors="strict").read()
package = re.search(r"^package: name='([^']+)' versionCode='([^']*)' versionName='([^']*)'", text, re.M)
if not package:
    raise SystemExit("Cannot parse the source APK package/version manifest.")
if package.group(1) != "com.google.android.youtube":
    raise SystemExit(f"Unexpected input package: {package.group(1)}")
if package.group(3) != expected_version:
    raise SystemExit(f"YouTube {package.group(3)} is not supported by the pinned stable patches (expected {expected_version}).")
if re.search(r"\bsplit='[^']+'", package.group(0)):
    raise SystemExit("Input is a split APK, not a universal/base APK. Preserve and officially merge the complete authorized split set first.")
source_version_code = int(package.group(2))
if source_version_code <= 0 or source_version_code > 2147483647:
    raise SystemExit("Source APK has a versionCode outside Android's signed 32-bit range.")
release_version_code = 2000000000 + int(sequence)
if release_version_code <= source_version_code or release_version_code > 2147483647:
    raise SystemExit("Monotonic ReForge versionCode is not above the source or is outside Android's valid signed 32-bit range.")
sdk = re.search(r"^sdkVersion:'(\d+)'", text, re.M)
target = re.search(r"^targetSdkVersion:'(\d+)'", text, re.M)
abis = sorted({PurePosixPath(name).parts[1] for name in zipfile.ZipFile(apk).namelist()
               if len(PurePosixPath(name).parts) > 2 and PurePosixPath(name).parts[0] == "lib"})
data = {"sourceVersionCode": source_version_code, "releaseSequence": int(sequence),
        "expectedReforgeVersionCode": release_version_code, "minSdk": int(sdk.group(1)) if sdk else None,
        "targetSdk": int(target.group(1)) if target else None, "abis": abis}
open(properties_path, "w", encoding="utf-8").write(json.dumps(data, indent=2) + "\n")
PY
EXPECTED_REFORGE_VERSION_CODE="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["expectedReforgeVersionCode"])' "$WORK/source-properties.json")"

python3 "$ROOT/branding/generate_icon.py" --output-dir "$WORK/youtube-reforge-icon" >/dev/null
CUSTOM_ICON_PATH="$WORK/youtube-reforge-icon"
if command -v cygpath >/dev/null 2>&1; then
  # MSYS may rewrite a POSIX path embedded in a -Okey=value argument as D:\d\... .
  CUSTOM_ICON_PATH="$(cygpath -m "$CUSTOM_ICON_PATH")"
fi
PATCH_ARGS=(
  patch -p "$RVP" -k "$PUBLIC_KEY" -s "$RVP_ASC" -a "$RVP_ATTESTATION" -r "$PATCH_REPOSITORY"
  -e 'Change package name' "-OPackage name=$PACKAGE_NAME"
  -e 'Custom branding' "-OApp name=$APP_NAME" "-OCustom icon=$CUSTOM_ICON_PATH"
  -e 'GmsCore support'
  -e 'Change version code' "-OVersion code=$EXPECTED_REFORGE_VERSION_CODE"
  -e 'Disable Sentry telemetry'
  -e 'Predictive back gesture'
  -e 'ReForge updater'
  -o "$WORK/patched-stage.apk" "$INPUT"
)
EXCLUDED_PATCHES=(
  'Disable Pairip license check' 'Export all activities' 'Spoof build info'
  'Spoof SIM provider' 'Spoof Wi-Fi connection' 'Custom network security'
  'Enable Android debugging' 'Export internal data documents provider'
  'Override certificate pinning' 'Disable Play Integrity' 'Spoof Play Age Signals'
  'Remove screen capture restriction' 'Enable ROM signature spoofing'
  'Spoof keystore security level' 'Spoof root of trust' 'Set target SDK version 34'
)
for excluded_patch in "${EXCLUDED_PATCHES[@]}"; do
  PATCH_ARGS+=( -d "$excluded_patch" )
done
echo 'Applying upstream defaults plus ReForge identity, GmsCore, safe privacy settings, and the owner-authorized updater…'
java -jar "$CLI" "${PATCH_ARGS[@]}" 2>&1 | tee "$WORK/patch.log"
need_file "$WORK/patched-stage.apk"

apksigner verify --verbose --print-certs "$WORK/patched-stage.apk" >"$WORK/stage-signature.txt" 2>&1 || {
  cat "$WORK/stage-signature.txt" >&2
  die 'The CLI-produced patch-stage APK signature did not pass apksigner verification.'
}
aapt dump badging "$WORK/patched-stage.apk" >"$WORK/output-badging.txt"
grep -Fq "package: name='$PACKAGE_NAME'" "$WORK/output-badging.txt" || die 'The output package ID did not become the configured stable ReForge package.'
grep -Fq "versionName='$SUPPORTED_YOUTUBE'" "$WORK/output-badging.txt" || die 'The output YouTube version changed unexpectedly.'
grep -Fq "application-label:'$APP_NAME'" "$WORK/output-badging.txt" || die 'The ReForge application label was not applied.'
aapt dump permissions "$WORK/patched-stage.apk" >"$WORK/output-permissions.txt"
grep -Fq 'android.permission.REQUEST_INSTALL_PACKAGES' "$WORK/output-permissions.txt" || die 'The updater install permission is missing from the APK manifest.'
aapt dump xmltree "$WORK/patched-stage.apk" AndroidManifest.xml >"$WORK/output-manifest-tree.txt"
grep -Fq 'app.youtube.reforge.updater.UpdateInstallReceiver' "$WORK/output-manifest-tree.txt" || die 'The updater install receiver is missing from the APK manifest.'
python3 - "$INPUT" "$WORK/patched-stage.apk" "$WORK/input-badging.txt" "$WORK/output-badging.txt" "$WORK/apk-properties.json" "$WORK/source-properties.json" "$EXPECTED_REFORGE_VERSION_CODE" <<'PY'
import hashlib, pathlib, re, sys, zipfile
import json

src, out = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
src_badging = pathlib.Path(sys.argv[3]).read_text(encoding="utf-8", errors="strict")
out_badging = pathlib.Path(sys.argv[4]).read_text(encoding="utf-8", errors="strict")
source_properties = json.loads(pathlib.Path(sys.argv[6]).read_text(encoding="utf-8", errors="strict"))
expected_version_code = int(sys.argv[7])
def manifest(text):
    package = re.search(r"^package: name='([^']+)' versionCode='([^']*)' versionName='([^']*)'", text, re.M)
    sdk = re.search(r"^sdkVersion:'(\d+)'", text, re.M)
    if not package:
        raise SystemExit("Cannot parse an APK package/version record.")
    return package.groups(), sdk.group(1) if sdk else None
src_info, src_sdk = manifest(src_badging)
out_info, out_sdk = manifest(out_badging)
if (src_info[2], src_sdk) != (out_info[2], out_sdk):
    raise SystemExit("Patch output changed the source versionName or minSdk.")
if int(out_info[1]) != expected_version_code or expected_version_code != source_properties["expectedReforgeVersionCode"]:
    raise SystemExit("Patch output versionCode differs from the monotonic ReForge release strategy.")
def native_libs(path):
    with zipfile.ZipFile(path) as archive:
        return {name: hashlib.sha256(archive.read(name)).hexdigest() for name in archive.namelist()
                if name.startswith("lib/") and name.endswith(".so")}
source_libs, output_libs = native_libs(src), native_libs(out)
if source_libs != output_libs:
    raise SystemExit("Patched APK changed or dropped native libraries/architectures.")
with zipfile.ZipFile(out) as archive:
    dex_names = [name for name in archive.namelist() if re.fullmatch(r"classes(?:\d+)?\.dex", pathlib.PurePosixPath(name).name)]
    dex = b"".join(archive.read(name) for name in dex_names)
required_updater_classes = (
    b"UpdaterPreference", b"GitHubDeviceFlowClient", b"GitHubPrivateUpdateChecker",
    b"ReleaseVerifier", b"AndroidUpdateInstaller", b"UpdateInstallReceiver",
)
missing_updater = [name.decode("ascii") for name in required_updater_classes if name not in dex]
if missing_updater:
    raise SystemExit("Updater bytecode is missing from the patched APK: " + ", ".join(missing_updater))
if re.search(rb"(?:ghp_|github_pat_|gho_)[A-Za-z0-9_]{20,}", dex):
    raise SystemExit("A credential-like GitHub token string was found in patched APK bytecode.")
abis = sorted({name.split("/", 2)[1] for name in output_libs})
print(f"Output manifest checked: package={out_info[0]} version={out_info[2]} minSdk={out_sdk or 'unspecified'} nativeAbis={','.join(abis) if abis else 'none'}")
def apk_record(package, sdk, libraries):
    return {"packageName": package[0], "versionCode": int(package[1]), "versionName": package[2],
            "minSdk": int(sdk) if sdk else 1,
            "abis": sorted({name.split("/", 2)[1] for name in libraries}) or ["arm64-v8a", "armeabi-v7a", "x86", "x86_64"]}
pathlib.Path(sys.argv[5]).write_text(json.dumps({"source": apk_record(src_info, src_sdk, source_libs),
                                                 "stage": apk_record(out_info, out_sdk, output_libs),
                                                 "releaseSequence": source_properties["releaseSequence"],
                                                 "versionCodeStrategy": "2000000000 + GitHub Actions run_number"}, indent=2) + "\n")
PY

mkdir -p "$(dirname "$OUTPUT")"
EXPECTED_STAGE_SHA256="$(sha256sum "$WORK/patched-stage.apk" | awk '{print $1}')"
install -m 0644 "$WORK/patched-stage.apk" "$OUTPUT.tmp.$$"
mv -n -- "$OUTPUT.tmp.$$" "$OUTPUT"
[[ -f "$OUTPUT" ]] || die 'Could not atomically publish the patch-stage APK.'
OUTPUT_SHA256="$(sha256sum "$OUTPUT" | awk '{print $1}')"
[[ "$OUTPUT_SHA256" == "$EXPECTED_STAGE_SHA256" ]] || die 'The published patch-stage APK differs from the validated CLI output.'
python3 - "$OUTPUT.provenance.json.tmp.$$" "$INPUT" "$INPUT_SHA256" "$actual_google_cert" "$OUTPUT" "$OUTPUT_SHA256" "$PATCHES_VERSION" "$PATCHES_SHA" "$CLI_SHA256" "$RVP" "$RVP_ASC" "$RVP_ATTESTATION" "$PUBLIC_KEY" "$ROOT/config/release-profile.json" "$WORK/apk-properties.json" "$WORK/input-inspection.json" "$WORK/patch.log" "$BUNDLE_DIR/build-provenance.json" "$BUNDLE_DIR/revanced-patches-corresponding-source.tar.gz" <<'PY'
import hashlib, json, pathlib, sys, tarfile
import re
destination, source_name, source_hash, google_cert, output_name, output_hash, version, commit, cli_hash, rvp, rvp_sig, attestation, public_key, profile, properties, inspection_path, patch_log_path, build_provenance_path, source_archive_path = sys.argv[1:]
props = json.loads(pathlib.Path(properties).read_text(encoding="utf-8", errors="strict"))
inspection = json.loads(pathlib.Path(inspection_path).read_text(encoding="utf-8", errors="strict"))
profile_data = json.loads(pathlib.Path(profile).read_text(encoding="utf-8", errors="strict"))
build_provenance = json.loads(pathlib.Path(build_provenance_path).read_text(encoding="utf-8", errors="strict"))
overlay = build_provenance.get("reforge_updater_overlay")
if not isinstance(overlay, dict) or overlay.get("patch_name") != "ReForge updater" or overlay.get("included_in_bundle") is not True:
    raise SystemExit("Signed patch bundle does not attest the ReForge updater overlay.")
with tarfile.open(source_archive_path, "r:gz") as archive:
    manifests = [member for member in archive.getmembers() if member.isfile() and pathlib.PurePosixPath(member.name).name == "YOUTUBE_REFORGE_UPDATER_OVERLAY.json"]
    if len(manifests) != 1:
        raise SystemExit("Corresponding source does not contain exactly one updater overlay manifest.")
    stream = archive.extractfile(manifests[0])
    if stream is None:
        raise SystemExit("Cannot read the updater overlay manifest from corresponding source.")
    overlay_bytes = stream.read(1024 * 1024 + 1)
    if len(overlay_bytes) > 1024 * 1024 or hashlib.sha256(overlay_bytes).hexdigest() != overlay.get("manifest_sha256"):
        raise SystemExit("Updater overlay manifest does not match signed build provenance.")
overlay_manifest = json.loads(overlay_bytes)
if overlay_manifest.get("sourceCommit") != overlay.get("source_commit"):
    raise SystemExit("Updater overlay source commit differs from signed build provenance.")
log = pathlib.Path(patch_log_path).read_text(encoding="utf-8", errors="replace")
applied = list(dict.fromkeys(re.findall(r'INFO:\s+"([^"]+)" succeeded', log)))
missing = sorted(set(profile_data["explicitlyEnabled"]) - set(applied))
if missing:
    raise SystemExit("CLI log does not confirm success for explicitly enabled patches: " + ", ".join(missing))
excluded_applied = sorted(set(profile_data["explicitlyDisabled"]) & set(applied))
if excluded_applied:
    raise SystemExit("CLI unexpectedly applied excluded patches: " + ", ".join(excluded_applied))
patch_count = len(applied)
if patch_count == 0:
    raise SystemExit("CLI log contains no successful patch results.")
data = {
  "schema": "youtube-reforge-apk-provenance/v1",
  "source": {"fileName": pathlib.Path(source_name).name, "sha256": source_hash, "googleSignerCertificateSha256": google_cert, "verifiedSignerCertificateSha256": inspection["signerCertificateSha256"], "verifiedRotationLineage": inspection.get("verifiedRotationLineage", []), "signatureSchemesVerified": inspection["signatureSchemesVerified"], "sourceProvenance": inspection["sourceProvenance"], **props["source"]},
  "patchBundle": {"repository": "https://gitlab.com/revanced/revanced-patches", "version": version, "commit": commit, "license": "GNU GPL version 3", "cli": "6.0.0", "cliJarSha256": cli_hash, "rvpSha256": hashlib.sha256(pathlib.Path(rvp).read_bytes()).hexdigest(), "pgpSignatureSha256": hashlib.sha256(pathlib.Path(rvp_sig).read_bytes()).hexdigest(), "sigstoreAttestationSha256": hashlib.sha256(pathlib.Path(attestation).read_bytes()).hexdigest(), "pgpPublicKeySha256": hashlib.sha256(pathlib.Path(public_key).read_bytes()).hexdigest(), "profileSha256": hashlib.sha256(pathlib.Path(profile).read_bytes()).hexdigest(), "reforgeUpdaterOverlay": overlay},
  "stage": {"fileName": pathlib.Path(output_name).name, "sha256": output_hash, **props["stage"]},
  "verification": {"sourceApkSignatureVerified": True, "googleCertificateMatch": True, "cliSignatureAndAttestationVerified": True, "verificationBypassUsed": False, "nativeLibrariesPreserved": True, "updaterClassesAndManifestVerified": True},
  "patchResults": {"appliedCount": patch_count, "appliedPatches": applied, "patchLogSha256": hashlib.sha256(pathlib.Path(patch_log_path).read_bytes()).hexdigest(), "explicitlyEnabled": profile_data["explicitlyEnabled"], "explicitlyDisabled": profile_data["explicitlyDisabled"], "releaseSequence": props["releaseSequence"], "versionCodeStrategy": props["versionCodeStrategy"], "settingsPolicy": profile_data["settingsPolicy"]},
  "features": {"upstreamDefaultEnabledPatches": True, "customBranding": "Custom branding" in applied, "stablePackageIdentity": "Change package name" in applied, "officialGmsCoreSupport": "GmsCore support" in applied, "disableSentryTelemetry": "Disable Sentry telemetry" in applied, "predictiveBackGesture": "Predictive back gesture" in applied, "monotonicVersionCode": "Change version code" in applied, "inAppUpdater": "ReForge updater" in applied, "inAppUpdaterPatchEmbedded": "ReForge updater" in applied, "inAppUpdaterClientIdConfigured": overlay_manifest.get("githubAppClientIdConfigured") is True, "inAppUpdaterDeviceTested": False, "safetySensitiveExclusionsApplied": True}
}
pathlib.Path(destination).write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
PY
mv -n -- "$OUTPUT.provenance.json.tmp.$$" "$OUTPUT.provenance.json"
install -m 0644 "$WORK/patch.log" "$OUTPUT.patch.log"
echo "Created temporary-signed patch stage: $OUTPUT"
echo "SHA-256: $OUTPUT_SHA256"

