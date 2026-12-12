#!/usr/bin/env bash
set -Eeuo pipefail

# Isolated release-signing stage. This script receives only the already-patched
# APK and its provenance; it never runs the patcher or upstream code.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STAGE="${1:-$ROOT/output/youtube-reforge-stage.apk}"
PROVENANCE="${REFORGE_STAGE_PROVENANCE:-$STAGE.provenance.json}"
KEYSTORE="${REFORGE_ANDROID_KEYSTORE:-$ROOT/.secrets/android/youtube-reforge-release-v2.p12}"
OUTPUT="${REFORGE_APK_OUTPUT:-$ROOT/output/youtube-reforge.apk}"
RELEASE_SEQUENCE="${REFORGE_ANDROID_RELEASE_SEQUENCE:-}"
EXPECTED_CERT="812667ABD96451D0D4C635706F290F08163242E298C34AF8BD30F1E7B0152780"
ALIAS="youtube-reforge-release-v2"
PACKAGE_NAME="app.youtube.reforge"

die() { echo "ERROR: $*" >&2; exit 1; }
need_file() { [[ -f "$1" ]] || die "Required file is missing: $1"; }
need_command() { command -v "$1" >/dev/null 2>&1 || die "Required command is missing: $1"; }

need_file "$STAGE"
need_file "$PROVENANCE"
need_file "$STAGE.patch.log"
need_file "$KEYSTORE"
[[ -n "${REFORGE_ANDROID_KEYSTORE_PASSWORD:-}" ]] || die 'Set REFORGE_ANDROID_KEYSTORE_PASSWORD in the calling process; it is not accepted on the command line.'
[[ "$RELEASE_SEQUENCE" =~ ^[1-9][0-9]{0,8}$ ]] || die 'Set REFORGE_ANDROID_RELEASE_SEQUENCE to the positive GitHub Actions run_number.'
[[ ! -e "$OUTPUT" && ! -e "$OUTPUT.provenance.json" ]] || die 'Refusing to overwrite an existing signed release.'
need_command python3
need_command aapt
need_command apksigner
need_command sha256sum

ROOT="$(realpath "$ROOT")"
STAGE="$(realpath "$STAGE")"
PROVENANCE="$(realpath "$PROVENANCE")"
KEYSTORE="$(realpath "$KEYSTORE")"
STAGE_SHA256="$(sha256sum "$STAGE" | awk '{print $1}')"
python3 - "$PROVENANCE" "$STAGE_SHA256" "$RELEASE_SEQUENCE" "$STAGE.patch.log" <<'PY'
import hashlib, json, pathlib, re, sys
record = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))
if record.get("schema") != "youtube-reforge-apk-provenance/v1":
    raise SystemExit("Unknown patch-stage provenance schema.")
source = record.get("source", {})
bundle = record.get("patchBundle", {})
stage = record.get("stage", {})
verified = record.get("verification", {})
features = record.get("features", {})
if source.get("packageName") != "com.google.android.youtube" or source.get("versionName") != "20.40.45":
    raise SystemExit("Stage provenance does not identify the supported original YouTube APK.")
if bundle.get("repository") != "https://gitlab.com/revanced/revanced-patches" or bundle.get("commit") != "015fe10a23ea5b919a3fda6e7da2c176517ae75d" or bundle.get("version") != "6.1.0":
    raise SystemExit("Stage provenance does not identify the pinned official patch source.")
if not re.fullmatch(r"[0-9a-f]{64}", bundle.get("rvpSha256", "")) or not re.fullmatch(r"[0-9a-f]{64}", source.get("sha256", "")):
    raise SystemExit("Stage provenance is missing a source or patch-bundle checksum.")
if verified.get("sourceApkSignatureVerified") is not True or verified.get("googleCertificateMatch") is not True or verified.get("cliSignatureAndAttestationVerified") is not True or verified.get("verificationBypassUsed") is not False or verified.get("nativeLibrariesPreserved") is not True or verified.get("updaterClassesAndManifestVerified") is not True:
    raise SystemExit("Required source, CLI, no-bypass, architecture, or updater integration verification is missing.")
required_features = ("customBranding", "stablePackageIdentity", "officialGmsCoreSupport", "disableSentryTelemetry", "predictiveBackGesture", "monotonicVersionCode", "inAppUpdater", "inAppUpdaterPatchEmbedded", "safetySensitiveExclusionsApplied")
if features.get("upstreamDefaultEnabledPatches") is not True or any(features.get(name) is not True for name in required_features):
    raise SystemExit("The approved ReForge feature profile is incomplete.")
if features.get("inAppUpdater") is not True or features.get("inAppUpdaterPatchEmbedded") is not True:
    raise SystemExit("The ReForge updater patch is not embedded in the signed release candidate.")
if not isinstance(features.get("inAppUpdaterClientIdConfigured"), bool):
    raise SystemExit("Updater GitHub App client ID configuration status is not recorded.")
if features.get("inAppUpdaterDeviceTested") is not False:
    raise SystemExit("Device runtime testing must remain explicitly unverified until tested on a real device.")
if stage.get("packageName") != "app.youtube.reforge" or stage.get("versionName") != "20.40.45" or stage.get("sha256") != sys.argv[2]:
    raise SystemExit("Stage APK package, version, or checksum differs from its provenance.")
if not isinstance(source.get("versionCode"), int) or not isinstance(stage.get("versionCode"), int) or not isinstance(stage.get("minSdk"), int) or not stage.get("abis"):
    raise SystemExit("Stage APK manifest/ABI record is malformed.")
sequence = int(sys.argv[3])
expected_version_code = 2000000000 + sequence
if expected_version_code > 2147483647 or stage["versionCode"] != expected_version_code:
    raise SystemExit("Stage APK versionCode does not match the fixed-base-plus-release-sequence policy.")
results = record.get("patchResults", {})
if results.get("releaseSequence") != sequence or results.get("versionCodeStrategy") != "2000000000 + GitHub Actions run_number":
    raise SystemExit("Stage provenance release sequence/versionCode strategy is missing or changed.")
if not isinstance(results.get("appliedPatches"), list) or results.get("appliedCount") != len(set(results["appliedPatches"])) or results.get("appliedCount", 0) < len(results.get("explicitlyEnabled", [])):
    raise SystemExit("Stage provenance does not contain a complete patch-result list.")
applied = set(results["appliedPatches"])
if not set(results.get("explicitlyEnabled", [])) <= applied:
    raise SystemExit("One or more explicitly enabled patches are absent from the stage provenance.")
if set(results.get("explicitlyDisabled", [])) & applied:
    raise SystemExit("A safety-excluded patch appears in the stage provenance.")
patch_log = pathlib.Path(sys.argv[4]).read_bytes()
if hashlib.sha256(patch_log).hexdigest() != results.get("patchLogSha256"):
    raise SystemExit("Patch log SHA-256 does not match the stage provenance.")
log_successes = set(re.findall(r'INFO:\s+"([^"]+)" succeeded', patch_log.decode("utf-8", errors="replace")))
if log_successes != applied:
    raise SystemExit("Patch log successes differ from the recorded patch-result list.")
PY

WORK_PARENT="${TMPDIR:-/tmp}"
mkdir -p "$WORK_PARENT"
WORK="$(mktemp -d "$WORK_PARENT/youtube-reforge-sign.XXXXXX")"
cleanup() {
  case "$WORK" in
    "$WORK_PARENT"/youtube-reforge-sign.*) rm -rf -- "$WORK" ;;
    *) echo "Refusing to clean unexpected temporary path $WORK" >&2; return 1 ;;
  esac
}
trap cleanup EXIT

apksigner verify --verbose "$STAGE" >/dev/null 2>&1 || die 'Patch-stage APK signature is invalid.'
aapt dump badging "$STAGE" >"$WORK/stage-badging.txt"
grep -Fq "package: name='$PACKAGE_NAME'" "$WORK/stage-badging.txt" || die 'Patch-stage package ID is not the stable ReForge package.'
grep -Fq "versionName='20.40.45'" "$WORK/stage-badging.txt" || die 'Patch-stage YouTube version is outside the verified stable target.'
grep -Fq "application-label:'YouTube ReForge'" "$WORK/stage-badging.txt" || die 'Patch-stage application label is not YouTube ReForge.'
python3 - "$STAGE" "$WORK/stage-badging.txt" "$PROVENANCE" "$STAGE_SHA256" "$RELEASE_SEQUENCE" <<'PY'
import hashlib, json, pathlib, re, sys, zipfile
def sha256(path):
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()
apk, badging_path, provenance_path = map(pathlib.Path, sys.argv[1:4])
text = badging_path.read_text(encoding="utf-8")
record = json.loads(provenance_path.read_text(encoding="utf-8"))
match = re.search(r"^package: name='([^']+)' versionCode='([^']*)' versionName='([^']*)'", text, re.M)
sdk = re.search(r"^sdkVersion:'(\d+)'", text, re.M)
if not match or not sdk:
    raise SystemExit("Cannot parse patch-stage package, version, and minSdk fields.")
with zipfile.ZipFile(apk) as archive:
    libraries = {name: hashlib.sha256(archive.read(name)).hexdigest() for name in archive.namelist()
                 if name.startswith("lib/") and name.endswith(".so")}
abis = sorted({name.split("/", 2)[1] for name in libraries}) or ["arm64-v8a", "armeabi-v7a", "x86", "x86_64"]
stage = record["stage"]
actual = {"packageName": match.group(1), "versionCode": int(match.group(2)), "versionName": match.group(3),
          "minSdk": int(sdk.group(1)), "abis": abis}
for key, value in actual.items():
    if stage.get(key) != value:
        raise SystemExit(f"Patch-stage APK {key} differs from its provenance.")
if stage.get("sha256") != sys.argv[4] or sha256(apk) != sys.argv[4]:
    raise SystemExit("Patch-stage APK SHA-256 differs from its provenance.")
source = record["source"]
if source.get("minSdk") != stage["minSdk"] or source.get("abis") != stage["abis"]:
    raise SystemExit("Patch stage does not preserve source SDK/architecture metadata.")
if stage["versionCode"] != 2000000000 + int(sys.argv[5]) or stage["versionCode"] <= source["versionCode"]:
    raise SystemExit("Patch-stage versionCode is not monotonic for this workflow run.")
PY

apksigner sign --ks "$KEYSTORE" --ks-type PKCS12 --ks-key-alias "$ALIAS" \
  --ks-pass env:REFORGE_ANDROID_KEYSTORE_PASSWORD \
  --key-pass env:REFORGE_ANDROID_KEYSTORE_PASSWORD \
  --out "$WORK/youtube-reforge.apk" "$STAGE"
apksigner verify --verbose --print-certs "$WORK/youtube-reforge.apk" >"$WORK/release-signature.txt" 2>&1 || {
  cat "$WORK/release-signature.txt" >&2
  die 'Release APK signature verification failed.'
}
ACTUAL_CERT="$(awk -F': ' '/^Signer .*certificate SHA-256 digest:/ { print toupper($NF); exit }' "$WORK/release-signature.txt" | tr -d ':')"
[[ "$ACTUAL_CERT" == "$EXPECTED_CERT" ]] || die 'Release APK does not use the existing v2 Android signing identity.'
aapt dump badging "$WORK/youtube-reforge.apk" >"$WORK/release-badging.txt"
grep -Fq "package: name='$PACKAGE_NAME'" "$WORK/release-badging.txt" || die 'Release signing changed the package identity.'
grep -Fq "versionName='20.40.45'" "$WORK/release-badging.txt" || die 'Release signing changed the YouTube version.'
grep -Fq "application-label:'YouTube ReForge'" "$WORK/release-badging.txt" || die 'Release signing changed the ReForge application label.'
python3 - "$STAGE" "$WORK/youtube-reforge.apk" "$WORK/stage-badging.txt" "$WORK/release-badging.txt" <<'PY'
import hashlib, pathlib, re, sys, zipfile
stage, release = map(pathlib.Path, sys.argv[1:3])
def manifest(path):
    text = pathlib.Path(path).read_text(encoding="utf-8")
    package = re.search(r"^package: name='([^']+)' versionCode='([^']*)' versionName='([^']*)'", text, re.M)
    sdk = re.search(r"^sdkVersion:'(\d+)'", text, re.M)
    if not package or not sdk:
        raise SystemExit("Cannot parse signed release APK manifest.")
    return package.groups(), int(sdk.group(1))
if manifest(sys.argv[3]) != manifest(sys.argv[4]):
    raise SystemExit("Release signing changed package/version/minSdk manifest metadata.")
def libraries(path):
    with zipfile.ZipFile(path) as archive:
        return {name: hashlib.sha256(archive.read(name)).hexdigest() for name in archive.namelist()
                if name.startswith("lib/") and name.endswith(".so")}
if libraries(stage) != libraries(release):
    raise SystemExit("Release signing changed or dropped native libraries/architectures.")
PY

mkdir -p "$(dirname "$OUTPUT")"
EXPECTED_OUTPUT_SHA256="$(sha256sum "$WORK/youtube-reforge.apk" | awk '{print $1}')"
install -m 0644 "$WORK/youtube-reforge.apk" "$OUTPUT.tmp.$$"
mv -n -- "$OUTPUT.tmp.$$" "$OUTPUT"
[[ -f "$OUTPUT" ]] || die 'Could not atomically publish the release APK.'
OUTPUT_SHA256="$(sha256sum "$OUTPUT" | awk '{print $1}')"
[[ "$OUTPUT_SHA256" == "$EXPECTED_OUTPUT_SHA256" ]] || die 'Published APK differs from the release-signed artifact.'
python3 - "$PROVENANCE" "$OUTPUT.provenance.json.tmp.$$" "$OUTPUT" "$OUTPUT_SHA256" "$ACTUAL_CERT" <<'PY'
import json, pathlib, sys
source = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))
source["release"] = {
    "fileName": pathlib.Path(sys.argv[3]).name,
    "sha256": sys.argv[4],
    "packageName": "app.youtube.reforge",
    "signingCertificateSha256": sys.argv[5],
    "signerAlias": "youtube-reforge-release-v2",
}
pathlib.Path(sys.argv[2]).write_text(json.dumps(source, indent=2) + "\n", encoding="utf-8")
PY
mv -n -- "$OUTPUT.provenance.json.tmp.$$" "$OUTPUT.provenance.json"
if [[ -f "$STAGE.patch.log" ]]; then install -m 0644 "$STAGE.patch.log" "$OUTPUT.patch.log"; fi
echo "Created signed YouTube ReForge APK: $OUTPUT"
echo "SHA-256: $OUTPUT_SHA256"
echo "Signing certificate SHA-256: $ACTUAL_CERT"

