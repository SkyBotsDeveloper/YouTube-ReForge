#!/usr/bin/env python3
"""Offline checks for the public, APK-free YouTube ReForge website."""

from __future__ import annotations

import argparse
import json
import re
import shutil
import sys
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parents[1]
SHA256 = re.compile(r"^[0-9a-f]{64}$")
CERT_SHA256 = re.compile(r"^[0-9A-F]{64}$")
ALLOWED_ABIS = {"arm64-v8a", "armeabi-v7a", "x86", "x86_64"}


class SiteParser(HTMLParser):
    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.title = 0
        self.h1 = 0
        self.main = 0
        self.nav_labels: list[str] = []
        self.links: list[str] = []
        self.images: list[tuple[str, str]] = []
        self.ids: set[str] = set()
        self.inline_scripts = 0
        self.remote_resources: list[str] = []
        self._in_title = False
        self._in_nav = False
        self._nav_label = ""

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        attrs_map = dict(attrs)
        if attrs_map.get("id"):
            self.ids.add(attrs_map["id"] or "")
        if tag == "title":
            self._in_title = True
            self.title += 1
        if tag == "h1":
            self.h1 += 1
        if tag == "main":
            self.main += 1
        if tag == "nav":
            self._in_nav = True
            if attrs_map.get("aria-label"):
                self._nav_label = attrs_map["aria-label"] or ""
        if tag == "a" and attrs_map.get("href"):
            self.links.append(attrs_map["href"] or "")
        if tag == "img":
            self.images.append((attrs_map.get("src") or "", attrs_map.get("alt") or ""))
        if tag == "script":
            if attrs_map.get("src", "").startswith("http"):
                self.remote_resources.append(attrs_map["src"] or "")
            elif not attrs_map.get("src"):
                self.inline_scripts += 1
        for name in ("src", "href"):
            value = attrs_map.get(name) or ""
            if tag in {"img", "script", "link", "iframe", "video", "audio"} and value.startswith("https://"):
                self.remote_resources.append(value)

    def handle_endtag(self, tag: str) -> None:
        if tag == "title":
            self._in_title = False
        if tag == "nav" and self._in_nav:
            if self._nav_label:
                self.nav_labels.append(self._nav_label)
            self._nav_label = ""
            self._in_nav = False


def validate(root: Path = ROOT) -> list[str]:
    errors: list[str] = []
    html_path = root / "index.html"
    css_path = root / "assets" / "site.css"
    icon_path = root / "assets" / "reforge-icon.png"
    release_path = root / "release.json"
    for path in (html_path, css_path, icon_path, release_path):
        if not path.is_file():
            errors.append(f"Required site file missing: {path.relative_to(root)}")
    if errors:
        return errors

    html = html_path.read_text(encoding="utf-8")
    css = css_path.read_text(encoding="utf-8")
    parser = SiteParser()
    parser.feed(html)
    if parser.title != 1:
        errors.append("Page must contain exactly one title element.")
    if parser.h1 != 1:
        errors.append("Page must contain exactly one primary heading.")
    if parser.main != 1:
        errors.append("Page must contain one main landmark.")
    if "main navigation" not in [label.lower() for label in parser.nav_labels]:
        errors.append("Page navigation needs an accessible label.")
    if parser.inline_scripts or parser.remote_resources:
        errors.append("Page must not contain inline scripts or remote resources.")
    if "Content-Security-Policy" not in html:
        errors.append("Page needs a restrictive Content-Security-Policy.")
    if "prefers-reduced-motion" not in css:
        errors.append("Styles must respect reduced-motion preferences.")
    if not re.search(r":focus-visible", css):
        errors.append("Styles must provide visible keyboard focus.")
    for breakpoint in (920, 700, 420):
        if not re.search(rf"@media\s*\(max-width:\s*{breakpoint}px\)", css):
            errors.append(f"Responsive layout breakpoint {breakpoint}px is missing.")
    mobile = re.search(r"@media\s*\(max-width:\s*700px\)\s*\{(.*?)(?=@media|\Z)", css, re.DOTALL)
    if not mobile or any(rule not in mobile.group(1) for rule in (
            ".hero { grid-template-columns: 1fr;",
            ".feature-grid { grid-template-columns: 1fr;",
            ".install-grid { grid-template-columns: 1fr;",
            ".history-item { grid-template-columns: 1fr;")):
        errors.append("Mobile CSS must collapse the hero, feature, install, and history grids.")

    for src, alt in parser.images:
        if not src or (not alt and "reforge-icon.png" not in src):
            errors.append(f"Image needs a source and descriptive alt text: {src or '(missing source)'}")
        if src and not (root / src).is_file():
            errors.append(f"Image asset does not exist: {src}")
    for href in parser.links:
        parsed = urlsplit(href)
        if parsed.scheme == "" and href.startswith("#") and href[1:] not in parser.ids:
            errors.append(f"In-page link points to a missing section: {href}")
        if parsed.scheme and parsed.scheme != "https":
            errors.append(f"External link must use HTTPS: {href}")
        if parsed.path.lower().endswith((".apk", ".apks", ".aab")):
            errors.append(f"Public website must not link directly to an APK artifact: {href}")
        if not parsed.scheme and not href.startswith(("#", "mailto:")):
            local_target = (root / href.split("#", 1)[0]).resolve()
            if not local_target.is_relative_to(root.resolve()) or not local_target.exists():
                errors.append(f"Internal link target is missing or outside the site root: {href}")

    icon = icon_path.read_bytes()
    if not icon.startswith(b"\x89PNG\r\n\x1a\n"):
        errors.append("ReForge icon is not a PNG file.")
    release = json.loads(release_path.read_text(encoding="utf-8"))
    item = release.get("release", {})
    if release.get("schema") != "youtube-reforge-public-release/v1":
        errors.append("Release metadata schema is missing or invalid.")
    if item.get("packageName") != "app.youtube.reforge" or item.get("minimumAndroidApi") != 28:
        errors.append("Release metadata has an unexpected package or Android minimum.")
    if item.get("appliedPatchCount") != 65 or item.get("youtubeVersion") != "20.40.45":
        errors.append("Release metadata does not match the verified APK candidate.")
    if not SHA256.fullmatch(item.get("apkSha256", "")) or not CERT_SHA256.fullmatch(item.get("certificateSha256", "")):
        errors.append("Release APK or signer fingerprint is malformed.")
    if set(item.get("abis", [])) != ALLOWED_ABIS:
        errors.append("Release metadata ABI list does not match the verified candidate.")
    if item.get("downloadUrl") is not None or item.get("publicDistributionAuthorized") is not False:
        errors.append("Website must not expose a download without explicit public authorization.")
    if (item.get("privateDeliveryConfigured") is not True
            or item.get("privateReleaseAssetsAvailable") is not False
            or "privateReleaseUrl" in item):
        errors.append("Private delivery must remain asset-free and have no public or guessed release link.")
    if any("YouTube-ReForge/releases" in link for link in parser.links):
        errors.append("Public source Releases must not be presented as private APK delivery.")
    if item.get("downloadAvailable") is not False:
        errors.append("Candidate website must not claim a private download is available before release approval.")
    if item.get("status") != "local-partial-device-test-candidate":
        errors.append("The current release must remain marked as a partially device-tested local candidate.")
    if (item.get("realDeviceTested") is not True or item.get("deviceSmokeStatus") != "partial"
            or item.get("deviceSmokePassed") != ["installation", "launch", "video playback", "music playback", "seeking", "Shorts playback", "background audio", "SponsorBlock promotion skipping", "video quality selection", "playback speed selection", "fullscreen playback", "Google account sign-in", "authenticated playback"]
            or item.get("adFreePlaybackObservation") != {"observedOnTestedDevice": True, "adsObservedDuringTestedSessions": False, "scope": "one Samsung Galaxy A55 and tested playback sessions", "universalGuarantee": False}
            or item.get("deviceChecksUnverified") != ["settings persistence", "long-duration stability", "updater"]
            or item.get("devicePlaybackConfiguration") != {"googleSignedIn": True, "spoofVideoStreams": False, "spoofAppVersion": False}
            or not isinstance(item.get("deviceIssues"), list)
            or not any(issue.get("feature") == "Return YouTube Dislike" and issue.get("rootCause", "").startswith("unresolved") for issue in item.get("deviceIssues", []))
            or item.get("updaterIntegrated") is not True
            or item.get("updaterOperational") is not False
            or item.get("updaterEmbeddedEndpoint") != "private-delivery-repository"
            or item.get("updaterPrivateDeliveryRetargetBuilt") is not True
            or item.get("updaterClientConfigured") is not True
            or item.get("updaterDeviceTested") is not False):
        errors.append("Website must report RC 3's private-delivery updater integration accurately without claiming it is operational.")
    history = item.get("releaseHistory")
    if (not isinstance(history, list) or len(history) != 3
            or not isinstance(history[0], dict)
            or history[0].get("tag") != "RC 3"
            or history[0].get("status") != "local-partial-device-test-candidate"
            or history[0].get("appliedPatchCount") != 65
            or history[0].get("downloadAvailable") is not False
            or history[0].get("realDeviceTested") is not True
            or history[0].get("deviceSmokeStatus") != "partial"
            or history[0].get("deviceSmokePassed") != item.get("deviceSmokePassed")
            or history[0].get("deviceIssues") != item.get("deviceIssues")
            or history[0].get("updaterIntegrated") is not True
            or history[0].get("updaterOperational") is not False
            or history[0].get("updaterClientConfigured") is not True
            or history[0].get("updaterPrivateDeliveryRetargetBuilt") is not True
            or history[1].get("tag") != "RC 2"
            or history[1].get("appliedPatchCount") != 65
            or history[2].get("tag") != "RC 1"
            or history[2].get("appliedPatchCount") != 64
            or history[2].get("updaterIntegrated") is not False):
        errors.append("Release history must list RC 3 as a partially device-tested local candidate and preserve RC 1 and RC 2.")
    if "https://github.com/ReVanced/GmsCore" not in parser.links:
        errors.append("Website must link to official ReVanced GmsCore information.")

    forbidden = {".apk", ".apks", ".aab", ".jks", ".keystore", ".p12", ".pfx", ".pem", ".key"}
    for path in root.rglob("*"):
        if path.is_file() and path.suffix.lower() in forbidden:
            errors.append(f"Private/proprietary binary or key material must not be in the website: {path.relative_to(root)}")
    public_site_text = "\n".join((html, css, release_path.read_text(encoding="utf-8")))
    if "YouTube-ReForge-Private-Releases" in public_site_text or "1494841928" in public_site_text:
        errors.append("Public website must not expose the private delivery repository identity.")
    for text in (html, css, release_path.read_text(encoding="utf-8")):
        if re.search(r"gh[pousr]_[A-Za-z0-9_]{20,}|github_pat_[A-Za-z0-9_]{20,}|BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY", text):
            errors.append("Potential credential or private-key material found in website source.")
            break
    return errors


def stage(source: Path, destination: Path) -> None:
    if destination.exists():
        raise FileExistsError(f"Refusing to overwrite existing staging directory: {destination}")
    destination.mkdir(parents=True)
    shutil.copy2(source / "index.html", destination / "index.html")
    shutil.copy2(source / "release.json", destination / "release.json")
    shutil.copytree(source / "assets", destination / "assets")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--stage", type=Path, help="Copy only the validated public site into a new empty destination")
    args = parser.parse_args()
    errors = validate()
    if errors:
        print("Website validation failed:", file=sys.stderr)
        for error in errors:
            print(f"- {error}", file=sys.stderr)
        return 1
    if args.stage:
        stage(ROOT, args.stage.resolve())
    print("Website checks passed: accessible structure, local links/assets, privacy policy, release metadata, and no APK/key material.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
