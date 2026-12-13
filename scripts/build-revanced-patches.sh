#!/usr/bin/env bash
set -Eeuo pipefail

# Reproducible build of the official ReVanced patch bundle from pinned source.
# It deliberately produces an unsigned .rvp. Do not pass --bypass-verification
# to the official CLI; signing/attestation is a separate release prerequisite.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PATCHES_COMMIT="015fe10a23ea5b919a3fda6e7da2c176517ae75d"
PATCHES_VERSION="6.1.0"
PATCH_PLUGIN_COMMIT="7bdf4324e1ad394cd33f8b77e1c166b5257bbbd5"
PATCH_PLUGIN_VERSION="1.0.0-dev.10"
PROTOBUF_PLUGIN_COMMIT="4d2ccc9d92a7571264ede97f02376c5040bb7894"
CLI_VERSION="6.0.0"
CLI_COMMIT="30faac46c75efc620c4f5f10f38bc0bbf1c18319"
CLI_SHA256="c25549bc17d59d2eb94fa5f86e60e9b77a02772ca88f7050f8f1276f923a9958"
GRADLE_VERSION="9.3.1"
GRADLE_SHA256="b266d5ff6b90eada6dc3b20cb090e3731302e553a27c5d3e4df1f0d76beaff06"
ANDROID_PLATFORM="34"
ANDROID_BUILD_TOOLS="36.0.0"

if [[ -n "${ANDROID_SDK_ROOT:-}" ]]; then
  SDK_ROOT="$ANDROID_SDK_ROOT"
elif [[ -n "${ANDROID_HOME:-}" ]]; then
  SDK_ROOT="$ANDROID_HOME"
else
  echo "ANDROID_SDK_ROOT or ANDROID_HOME must point to an SDK with command-line tools." >&2
  exit 2
fi
if [[ -z "${JAVA_HOME:-}" ]] || [[ ! -x "$JAVA_HOME/bin/java" ]]; then
  echo "Set JAVA_HOME to a usable JDK 17 installation." >&2
  exit 2
fi

SDKMANAGER="$(find "$SDK_ROOT/cmdline-tools" -type f -name sdkmanager -path '*/bin/sdkmanager' -print -quit 2>/dev/null || true)"
if [[ -z "$SDKMANAGER" ]]; then
  echo "No sdkmanager found under $SDK_ROOT/cmdline-tools." >&2
  exit 2
fi

WORK_PARENT="${RUNNER_TEMP:-${TMPDIR:-/tmp}}"
mkdir -p "$WORK_PARENT"
WORK="$(mktemp -d "$WORK_PARENT/youtube-reforge-build.XXXXXX")"
OUT="${REFORGE_OUTPUT_DIR:-$ROOT/output/revanced-patches}"
mkdir -p "$OUT"
cleanup() {
  case "$WORK" in
    "$WORK_PARENT"/youtube-reforge-build.*) rm -rf -- "$WORK" ;;
    *) echo "Refusing to clean an unexpected temporary path: $WORK" >&2; return 1 ;;
  esac
}
trap cleanup EXIT

clone_pinned() {
  local url="$1" commit="$2" dir="$3"
  mkdir -p "$dir"
  git -C "$dir" init --quiet
  git -C "$dir" remote add origin "$url"
  git -C "$dir" fetch --quiet --no-tags --depth=1 origin "$commit"
  git -C "$dir" checkout --quiet --detach FETCH_HEAD
  local actual
  actual="$(git -C "$dir" rev-parse HEAD)"
  [[ "$actual" == "$commit" ]] || { echo "Expected $commit, got $actual in $dir" >&2; exit 1; }
}

echo "Installing only required Android SDK packages in $SDK_ROOT"
set +o pipefail
yes | "$SDKMANAGER" --sdk_root="$SDK_ROOT" --licenses >/dev/null
set -o pipefail
"$SDKMANAGER" --sdk_root="$SDK_ROOT" "platforms;android-$ANDROID_PLATFORM" "build-tools;$ANDROID_BUILD_TOOLS"

PATCHES_DIR="$WORK/official-revanced-patches"
PLUGIN_DIR="$WORK/official-patches-gradle-plugin"
clone_pinned "https://gitlab.com/revanced/revanced-patches.git" "$PATCHES_COMMIT" "$PATCHES_DIR"
clone_pinned "https://github.com/ReVanced/revanced-patches-gradle-plugin.git" "$PATCH_PLUGIN_COMMIT" "$PLUGIN_DIR"
clone_pinned "https://github.com/ReVanced/protobuf-gradle-plugin.git" "$PROTOBUF_PLUGIN_COMMIT" "$WORK/official-protobuf-gradle-plugin"

git -C "$PATCHES_DIR" apply --check "$ROOT/patches/revanced-patches-local-resolution.patch"
git -C "$PATCHES_DIR" apply "$ROOT/patches/revanced-patches-local-resolution.patch"
git -C "$PLUGIN_DIR" apply --ignore-whitespace --check "$ROOT/patches/revanced-plugin-local-patcher.patch"
git -C "$PLUGIN_DIR" apply --ignore-whitespace "$ROOT/patches/revanced-plugin-local-patcher.patch"

CLI_JAR="$WORK/revanced-cli-$CLI_VERSION-all.jar"
curl --fail --location --silent --show-error \
  "https://github.com/ReVanced/revanced-cli/releases/download/v$CLI_VERSION/revanced-cli-$CLI_VERSION-all.jar" \
  --output "$CLI_JAR"
printf '%s  %s\n' "$CLI_SHA256" "$CLI_JAR" | sha256sum --check --status || {
  echo "Official CLI release asset did not match the pinned SHA-256." >&2
  exit 1
}
java -jar "$CLI_JAR" --version

LOCAL_MAVEN="$WORK/local-m2"
PATCHER_M2="$LOCAL_MAVEN/app/revanced/patcher/22.0.0"
mkdir -p "$PATCHER_M2"
cp "$CLI_JAR" "$PATCHER_M2/patcher-22.0.0.jar"
cat > "$PATCHER_M2/patcher-22.0.0.pom" <<'POM'
<project xmlns="http://maven.apache.org/POM/4.0.0">
  <modelVersion>4.0.0</modelVersion>
  <groupId>app.revanced</groupId>
  <artifactId>patcher</artifactId>
  <version>22.0.0</version>
  <packaging>jar</packaging>
  <name>ReVanced Patcher 22.0.0 from the official ReVanced CLI 6.0.0 all-in-one release</name>
  <description>Build-only resolution shim. SHA-256 of the copied official CLI artifact is verified before use.</description>
</project>
POM

GENERATED_MATRIX="$WORK/feature-matrix.generated.md"
python3 "$ROOT/scripts/audit-patches.py" \
  --source "$PATCHES_DIR" \
  --output "$GENERATED_MATRIX" \
  --commit "$PATCHES_COMMIT" \
  --patch-version "$PATCHES_VERSION" \
  --cli-version "$CLI_VERSION"
if ! python3 "$ROOT/scripts/compare-feature-matrix.py" "$ROOT/FEATURE_MATRIX.md" "$GENERATED_MATRIX"; then
  echo "The committed named patch inventory does not match the pinned source catalog." >&2
  exit 1
fi

# Add the separate ReForge-owned updater extension only after the upstream
# catalog is reconciled. This keeps the official 87-patch inventory distinct
# while producing an explicitly branded derivative bundle.
REFORGE_OVERLAY_COMMIT="${GITHUB_SHA:-}"
[[ "$REFORGE_OVERLAY_COMMIT" =~ ^([[:xdigit:]]{40}|[[:xdigit:]]{64})$ ]] || {
  echo 'The ReForge updater overlay must be built from an immutable Git commit.' >&2
  exit 1
}
OVERLAY_MANIFEST_SHA256="$(python3 - "$ROOT" "$PATCHES_DIR" "$REFORGE_OVERLAY_COMMIT" <<'PY'
import hashlib, json, pathlib, shutil, sys
import os, re

root, upstream, commit = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2]), sys.argv[3].lower()
files = []

def copy_file(source, destination, relative):
    if not source.is_file():
        raise SystemExit(f"Required ReForge updater source is missing: {source}")
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(source, destination)
    files.append({"path": relative, "sha256": hashlib.sha256(source.read_bytes()).hexdigest()})

copy_file(root / "patches/reforge-updater/ReForgeUpdaterPatch.kt",
          upstream / "patches/src/main/kotlin/app/revanced/patches/youtube/reforge/ReForgeUpdaterPatch.kt",
          "patches/reforge-updater/ReForgeUpdaterPatch.kt")
copy_file(root / "updater/revanced-extension/build.gradle.kts",
          upstream / "extensions/reforge-updater/build.gradle.kts",
          "updater/revanced-extension/build.gradle.kts")
copy_file(root / "updater/revanced-extension/src/main/AndroidManifest.xml",
          upstream / "extensions/reforge-updater/src/main/AndroidManifest.xml",
          "updater/revanced-extension/src/main/AndroidManifest.xml")
keep_rules_source = root / "patches/reforge-updater/proguard-rules.pro"
keep_rules_path = upstream / "extensions/proguard-rules.pro"
if not keep_rules_source.is_file() or not keep_rules_path.is_file():
    raise SystemExit("The updater's R8 keep rules or upstream ProGuard configuration is missing.")
keep_rules = keep_rules_source.read_text(encoding="utf-8").strip()
keep_marker = "# YouTube ReForge updater reflection keep rules"
if keep_marker in keep_rules_path.read_text(encoding="utf-8"):
    raise SystemExit("The derived extension ProGuard file already contains the updater keep rules.")
keep_rules_path.write_text(
    keep_rules_path.read_text(encoding="utf-8").rstrip() + "\n\n" + keep_marker + "\n" + keep_rules + "\n",
    encoding="utf-8",
)
files.append({"path": "patches/reforge-updater/proguard-rules.pro",
              "sha256": hashlib.sha256(keep_rules_source.read_bytes()).hexdigest()})
files.append({"path": "derived extensions/proguard-rules.pro with updater keep rules",
              "sha256": hashlib.sha256(keep_rules_path.read_bytes()).hexdigest()})
for base in (root / "updater/core/src/main/java/app/youtube/reforge/updater",
             root / "updater/android/src/main/java/app/youtube/reforge/updater"):
    for source in sorted(base.glob("*.java")):
        relative = source.relative_to(root).as_posix()
        copy_file(source,
                  upstream / "extensions/reforge-updater/src/main/java/app/youtube/reforge/updater" / source.name,
                  relative)

# A GitHub OAuth App's client ID is public configuration, not a credential.
# Never accept a client secret or arbitrary source text through this variable.
client_id = os.environ.get("REFORGE_GITHUB_APP_CLIENT_ID", "").strip()
if client_id and not re.fullmatch(r"Iv1\.[A-Za-z0-9]{8,128}", client_id):
    raise SystemExit("REFORGE_GITHUB_APP_CLIENT_ID must be a public GitHub App OAuth client ID, not a token or secret.")
repository_id = os.environ.get("REFORGE_PRIVATE_RELEASE_REPOSITORY_ID", "").strip() or "1494841928"
if repository_id and (not re.fullmatch(r"[1-9][0-9]{0,18}", repository_id)
                      or int(repository_id) > 9223372036854775807):
    raise SystemExit("REFORGE_PRIVATE_RELEASE_REPOSITORY_ID must be the positive numeric ID of the dedicated private delivery repository.")
if repository_id != "1494841928":
    raise SystemExit("REFORGE_PRIVATE_RELEASE_REPOSITORY_ID does not match the API-verified private delivery repository.")
config_path = upstream / "extensions/reforge-updater/src/main/java/app/youtube/reforge/updater/ReForgeUpdaterConfig.java"
config = config_path.read_text(encoding="utf-8")
placeholder = 'public static final String GITHUB_APP_CLIENT_ID = "";'
if config.count(placeholder) != 1:
    raise SystemExit("Updater client ID placeholder is missing or duplicated in the extension source.")
config = config.replace(placeholder,
                        'public static final String GITHUB_APP_CLIENT_ID = "' + client_id + '";', 1)
repository_pattern = re.compile(r"public static final long PRIVATE_REPOSITORY_ID = ([0-9]+)L;")
repository_matches = list(repository_pattern.finditer(config))
if len(repository_matches) != 1:
    raise SystemExit("Updater private repository ID is missing or duplicated in the extension source.")
configured_repository_id = repository_matches[0].group(1)
if configured_repository_id not in ("0", repository_id):
    raise SystemExit("Updater source is pinned to a different private delivery repository ID.")
config = repository_pattern.sub(
    "public static final long PRIVATE_REPOSITORY_ID = " + repository_id + "L;", config, count=1)
config_path.write_text(config, encoding="utf-8")
files.append({"path": "generated private-delivery updater configuration",
              "sha256": hashlib.sha256(config_path.read_bytes()).hexdigest()})

snippet = root / "patches/reforge-updater/strings.xml"
lines = snippet.read_text(encoding="utf-8").strip().splitlines()
if len(lines) < 3 or lines[0].strip() != '<app id="youtube">' or lines[-1].strip() != "</app>":
    raise SystemExit("ReForge updater resource block has an unexpected XML wrapper.")
strings_path = upstream / "patches/src/main/resources/addresources/values/strings.xml"
strings = strings_path.read_text(encoding="utf-8")
needle = '    <app id="youtube">\n'
if strings.count(needle) != 1 or '<patch id="misc.settings.reforgeUpdaterPatch">' in strings:
    raise SystemExit("The pinned source YouTube resource block is missing, duplicated, or already modified.")
inner = "\n".join("        " + line for line in lines[1:-1]) + "\n"
strings_path.write_text(strings.replace(needle, needle + inner, 1), encoding="utf-8")
files.append({"path": "patches/reforge-updater/strings.xml",
              "sha256": hashlib.sha256(snippet.read_bytes()).hexdigest()})

gradle_path = upstream / "patches/build.gradle.kts"
gradle = gradle_path.read_text(encoding="utf-8")
replacements = {
    'name = "ReVanced Patches"': 'name = "YouTube ReForge Patches"',
    'description = "Patches for ReVanced"': 'description = "ReVanced Patches 6.1.0 with the GPL-3.0 ReForge updater extension"',
    'source = "git@github.com:revanced/revanced-patches.git"': 'source = "https://github.com/SkyBotsDeveloper/YouTube-ReForge"',
    'author = "ReVanced"': 'author = "ReVanced contributors; YouTube ReForge"',
    'contact = "patches@revanced.app"': 'contact = "See the YouTube ReForge project repository"',
    'website = "https://revanced.app"': 'website = "https://github.com/SkyBotsDeveloper/YouTube-ReForge"',
}
for old, new in replacements.items():
    if gradle.count(old) != 1:
        raise SystemExit(f"Could not uniquely update derivative bundle metadata: {old}")
    gradle = gradle.replace(old, new, 1)
gradle_path.write_text(gradle, encoding="utf-8")
files.append({"path": "patches/build.gradle.kts derivative metadata",
              "sha256": hashlib.sha256(gradle_path.read_bytes()).hexdigest()})

files.sort(key=lambda item: item["path"])
manifest = {"schema": "youtube-reforge-updater-overlay/v1", "sourceCommit": commit,
            "license": "GPL-3.0-only", "officialReVancedSourceCommit": "015fe10a23ea5b919a3fda6e7da2c176517ae75d",
            "githubAppClientIdConfigured": bool(client_id),
            "privateReleaseRepositoryIdConfigured": bool(repository_id),
            "files": files}
manifest_bytes = (json.dumps(manifest, indent=2, sort_keys=True) + "\n").encode()
(upstream / "YOUTUBE_REFORGE_UPDATER_OVERLAY.json").write_bytes(manifest_bytes)
print(hashlib.sha256(manifest_bytes).hexdigest())
PY
)"

export ANDROID_HOME="$SDK_ROOT"
export ANDROID_SDK_ROOT="$SDK_ROOT"
export REFORGE_LOCAL_MAVEN="$LOCAL_MAVEN"
export GRADLE_USER_HOME="$WORK/gradle-home"
mkdir -p "$GRADLE_USER_HOME"
chmod +x "$PATCHES_DIR/gradlew"
(
  cd "$PATCHES_DIR"
  ./gradlew --no-daemon --stacktrace \
    :patches:buildAndroid
)

mapfile -t RVP_FILES < <(find "$PATCHES_DIR/patches/build/libs" -maxdepth 1 -type f -name 'patches-*.rvp' -print | sort)
if [[ "${#RVP_FILES[@]}" -ne 1 ]]; then
  printf 'Expected exactly one .rvp output, found %s\n' "${#RVP_FILES[@]}" >&2
  find "$PATCHES_DIR/patches/build/libs" -maxdepth 1 -type f -printf '%f\n' >&2 || true
  exit 1
fi

RVP_NAME="revanced-patches-$PATCHES_VERSION.rvp"
cp "${RVP_FILES[0]}" "$OUT/$RVP_NAME"
cp "$ROOT/FEATURE_MATRIX.md" "$OUT/FEATURE_MATRIX.md"
cp "$ROOT/UPSTREAM_PINS.json" "$OUT/UPSTREAM_PINS.json"
cp "$ROOT/SOURCE_NOTICES.md" "$OUT/SOURCE_NOTICES.md"
cp "$ROOT/patches/revanced-patches-local-resolution.patch" "$OUT/"
cp "$ROOT/patches/revanced-plugin-local-patcher.patch" "$OUT/"

tar -C "$WORK" \
  --exclude='*/.git' --exclude='*/.gradle' --exclude='*/build' \
  -czf "$OUT/revanced-patches-corresponding-source.tar.gz" \
  official-revanced-patches official-patches-gradle-plugin official-protobuf-gradle-plugin

sha256sum "$OUT/$RVP_NAME" "$OUT/revanced-patches-corresponding-source.tar.gz" > "$OUT/SHA256SUMS"
python3 - "$OUT" "$RVP_NAME" "$PATCHES_COMMIT" "$PATCHES_VERSION" "$PATCH_PLUGIN_COMMIT" "$PATCH_PLUGIN_VERSION" "$CLI_COMMIT" "$CLI_VERSION" "$CLI_SHA256" "$GRADLE_VERSION" "$GRADLE_SHA256" "$ANDROID_PLATFORM" "$ANDROID_BUILD_TOOLS" "$PROTOBUF_PLUGIN_COMMIT" "$REFORGE_OVERLAY_COMMIT" "$OVERLAY_MANIFEST_SHA256" <<'PY'
import hashlib, json, pathlib, sys
out = pathlib.Path(sys.argv[1])
artifact = out / sys.argv[2]
sha = hashlib.sha256(artifact.read_bytes()).hexdigest()
data = {
  "schema": "youtube-reforge-build-provenance/v1",
  "artifact": {"file": artifact.name, "sha256": sha, "signed": False, "cli_provenance_verified": False},
  "patch_source": {"url": "https://gitlab.com/revanced/revanced-patches", "commit": sys.argv[3], "version": sys.argv[4], "license": "GNU GPL version 3"},
  "reforge_updater_overlay": {"repository": "https://github.com/SkyBotsDeveloper/YouTube-ReForge", "source_commit": sys.argv[15], "manifest_sha256": sys.argv[16], "patch_name": "ReForge updater", "license": "GPL-3.0-only", "included_in_bundle": True},
  "patch_gradle_plugin": {"url": "https://github.com/ReVanced/revanced-patches-gradle-plugin", "commit": sys.argv[5], "version": sys.argv[6], "local_maven_resolution_patch": True},
  "cli": {"url": "https://github.com/ReVanced/revanced-cli", "commit": sys.argv[7], "version": sys.argv[8], "jar_sha256": sys.argv[9]},
  "gradle": {"version": sys.argv[10], "distribution_sha256": sys.argv[11]},
  "protobuf_gradle_plugin": {"url": "https://github.com/ReVanced/protobuf-gradle-plugin", "commit": sys.argv[14], "version_source": "commit-pinned JitPack coordinate", "license": "BSD 3-Clause"},
  "android_sdk": {"platform": sys.argv[12], "build_tools": sys.argv[13]},
  "verification": {"cli_bypass_used": False, "source_catalog_reconciled": True, "apk_built": False}
}
(out / "build-provenance.json").write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
PY

sha256sum "$OUT/build-provenance.json" >> "$OUT/SHA256SUMS"

RVP_SHA256="$(sha256sum "$OUT/$RVP_NAME" | awk '{print $1}')"
echo "Built unsigned ReVanced Patches bundle: $OUT/$RVP_NAME"
echo "SHA-256: $RVP_SHA256"
echo "This RVP has no trusted signature or build attestation; the official CLI must reject it unless a separate approved trust signature/attestation is configured."
