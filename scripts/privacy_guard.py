#!/usr/bin/env python3
"""From My Father privacy guard. Enforces the privacy promise in CI.

From My Father has no account, no server, no analytics and no third-party SDKs. The only data that leaves the app is the
family copy: plain-text files of notes marked For them, written to the app's own iCloud Drive folder. Private notes
are sealed with a key in the iCloud Keychain and are never written to that folder (NotebookCore tests prove it).

Usage:
    python3 -I scripts/privacy_guard.py              check the repo; exit 1 on any violation
    python3 -I scripts/privacy_guard.py --self-test  prove every rule catches what it should; exit 1 if one doesn't
"""
import pathlib
import plistlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SKIP_PARTS = {".build", ".git", "DerivedData"}

IMPORT = r"^\s*(?:@\w+\s+)*import\s+(?:\w+\s+)?"

# (rule name, pattern, why)
SOURCE_RULES = [
    ("network: URLSession", re.compile(r"\bURLSession\b"), "no network calls"),
    ("network: URLRequest", re.compile(r"\bURLRequest\b"), "no network calls"),
    ("network: Network framework", re.compile(IMPORT + r"Network\b", re.M), "no network calls"),
    ("network: sockets", re.compile(r"\b(NWConnection|NWListener|CFStream)\b"), "no network calls"),
    ("network: web URL literal", re.compile(r"\"https?://"), "no web addresses in code"),
    ("network: remote loaders", re.compile(r"\b(AsyncImage\(|AVPlayer\(url)"), "no remote media"),
    ("network: WebKit", re.compile(IMPORT + r"WebKit\b", re.M), "no web views"),
    ("cloud: CloudKit", re.compile(IMPORT + r"CloudKit\b", re.M), "no cloud database; only the iCloud Drive family folder"),
    ("cloud: key-value store", re.compile(r"\bNSUbiquitousKeyValueStore\b"), "nothing synced besides the family folder"),
    ("analytics or SDK", re.compile(
        IMPORT + r"(Firebase\w*|Crashlytics|Sentry|Amplitude\w*|Mixpanel|Segment\w*|AppsFlyer\w*|Adjust\w*|"
        r"FBSDK\w*|FacebookCore|Bugsnag|Datadog\w*|PostHog|RevenueCat|Purchases|OneSignal\w*|Branch|Heap|"
        r"Instabug|TelemetryDeck\w*)\b", re.M), "no analytics or third-party SDKs"),
    ("AI or remote model", re.compile(IMPORT + r"(FoundationModels|OpenAI\w*|Anthropic\w*)\b", re.M),
     "no AI reads or writes notes in 1.0"),
]

ALLOWED_ENTITLEMENTS = {
    "com.apple.developer.icloud-container-identifiers": ["iCloud.com.grahamdeno.frommyfather"],
    "com.apple.developer.icloud-services": ["CloudDocuments"],
    "com.apple.developer.ubiquity-container-identifiers": ["iCloud.com.grahamdeno.frommyfather"],
    "com.apple.security.application-groups": ["group.com.grahamdeno.frommyfather"],
}

ALLOWED_WIDGET_ENTITLEMENTS = {
    "com.apple.security.application-groups": ["group.com.grahamdeno.frommyfather"],
}

ALLOWED_USAGE_KEYS = {
    "NSFaceIDUsageDescription",
    "NSCameraUsageDescription",
}

# Both targets declare why they use UserDefaults (CA92.1 for the app's own settings, 1C8F.1 for the app group).
PRIVACY_MANIFESTS = {
    "App/PrivacyInfo.xcprivacy": {"CA92.1", "1C8F.1"},
    "Widget/PrivacyInfo.xcprivacy": {"1C8F.1"},
}


def violations_in_source(text):
    return [(name, why) for name, pattern, why in SOURCE_RULES if pattern.search(text)]


def violations_in_entitlements(data, allowed=None):
    allowed = ALLOWED_ENTITLEMENTS if allowed is None else allowed
    found = []
    for key, value in data.items():
        if key not in allowed:
            found.append(("entitlement", f"{key} is not allowed"))
        elif value != allowed[key]:
            found.append(("entitlement", f"{key} must be {allowed[key]}, found {value}"))
    return found


def violations_in_plist(data):
    found = []
    for key in data:
        if key.startswith("NS") and key.endswith("UsageDescription") and key not in ALLOWED_USAGE_KEYS:
            found.append(("permission", f"{key}: From My Father asks only for Face ID and the camera (photos come from the system picker, which needs no permission)"))
    if data.get("NSAppTransportSecurity"):
        found.append(("network", "NSAppTransportSecurity must not be set"))
    return found


def violations_in_package(text):
    found = []
    if re.search(r"\.package\s*\([^)]*?\b(url|id)\s*:", text, re.S):
        found.append(("remote package", "no remote or registry Swift packages"))
    if re.search(r"\.binaryTarget\s*\(", text):
        found.append(("binary target", "no prebuilt binaries"))
    return found


REMOTE_PROJECT_KEYS = re.compile(r"(?:(?<![\w-])|[\"'?]\s*)[\"']?(url|github|from|exactVersion|minorVersion|majorVersion|"
                                 r"minVersion|maxVersion|branch|revision|include)[\"']?\s*(?::|$)", re.I)


def violations_in_project(text):
    """project.yml may not name a remote package or include another file, in any YAML form (block, inline,
    any indent). Its packages must be local paths. These keys have no other use in this project file."""
    found = []
    for number, line in enumerate(text.splitlines(), 1):
        code = line.split("#", 1)[0]
        match = REMOTE_PROJECT_KEYS.search(code)
        if match:
            found.append(("remote package", f"project.yml line {number}: '{match.group(1)}:' is not allowed"))
    return found


def is_package_test(parts):
    """Only a Swift package's own Tests folder is skipped: Packages/<name>/Tests/..."""
    return len(parts) > 2 and parts[0] == "Packages" and parts[2] == "Tests"


def swift_files():
    for path in sorted(ROOT.rglob("*.swift")):
        parts = path.relative_to(ROOT).parts
        if SKIP_PARTS.isdisjoint(parts) and not is_package_test(parts):
            yield path


def violations_in_manifest(data, required):
    found = []
    if data.get("NSPrivacyTracking"):
        found.append(("manifest", "NSPrivacyTracking must be false"))
    reasons = set()
    for entry in data.get("NSPrivacyAccessedAPITypes", []):
        reasons.update(entry.get("NSPrivacyAccessedAPITypeReasons", []))
    for reason in sorted(required - reasons):
        found.append(("manifest", f"required API reason {reason} is not declared"))
    return found


def check_repo():
    problems = []
    for rel, required in PRIVACY_MANIFESTS.items():
        manifest = ROOT / rel
        if not manifest.exists():
            problems.append((manifest, "manifest", "privacy manifest is missing"))
            continue
        for name, why in violations_in_manifest(plistlib.loads(manifest.read_bytes()), required):
            problems.append((manifest, name, why))
    for path in swift_files():
        if path.name == "Package.swift":
            continue
        text = path.read_text(encoding="utf-8")
        for name, why in violations_in_source(text):
            problems.append((path, name, why))
    ent = ROOT / "App/FromMyFather.entitlements"
    for name, why in violations_in_entitlements(plistlib.loads(ent.read_bytes())):
        problems.append((ent, name, why))
    info = ROOT / "App/Info.plist"
    for name, why in violations_in_plist(plistlib.loads(info.read_bytes())):
        problems.append((info, name, why))
    widget_ent = ROOT / "Widget/FromMyFatherWidget.entitlements"
    if widget_ent.exists():
        for name, why in violations_in_entitlements(plistlib.loads(widget_ent.read_bytes()), ALLOWED_WIDGET_ENTITLEMENTS):
            problems.append((widget_ent, name, why))
    widget_info = ROOT / "Widget/Info.plist"
    if widget_info.exists():
        for name, why in violations_in_plist(plistlib.loads(widget_info.read_bytes())):
            problems.append((widget_info, name, why))
    for pkg in swift_files():
        if pkg.name != "Package.swift":
            continue
        for name, why in violations_in_package(pkg.read_text(encoding="utf-8")):
            problems.append((pkg, name, why))
    project = ROOT / "project.yml"
    for name, why in violations_in_project(project.read_text(encoding="utf-8")):
        problems.append((project, name, why))
    return problems


def self_test():
    bad_sources = {
        "network: URLSession": "let s = URLSession.shared",
        "network: URLRequest": "var r = URLRequest(url: u)",
        "network: Network framework": "import Network",
        "network: sockets": "let c = NWConnection(host: h, port: p, using: .tcp)",
        "network: web URL literal": 'let u = "https://example.com"',
        "network: remote loaders": "AsyncImage(url: u)",
        "network: WebKit": "import WebKit",
        "cloud: CloudKit": "@preconcurrency import CloudKit",
        "cloud: key-value store": "NSUbiquitousKeyValueStore.default.set(1, forKey: k)",
        "analytics or SDK": "import FirebaseAnalytics",
        "AI or remote model": "import FoundationModels",
    }
    allowed_sources = [
        "import SwiftUI",
        "import CryptoKit",
        "let folder = fm.url(forUbiquityContainerIdentifier: id)",
        "// a comment about networking habits",
        "let networkOfFriends = 3",
    ]
    failures = []
    for rule, sample in bad_sources.items():
        names = [n for n, _ in violations_in_source(sample)]
        if rule not in names:
            failures.append(f"rule '{rule}' missed: {sample}")
    for sample in allowed_sources:
        if violations_in_source(sample):
            failures.append(f"false alarm on allowed code: {sample}")
    if not violations_in_entitlements({"aps-environment": "production"}):
        failures.append("push entitlement not caught")
    if not violations_in_entitlements({"com.apple.developer.icloud-services": ["CloudKit"]}):
        failures.append("CloudKit service not caught")
    if violations_in_entitlements(dict(ALLOWED_ENTITLEMENTS)):
        failures.append("false alarm on allowed entitlements")
    if not violations_in_entitlements({"com.apple.developer.icloud-services": ["CloudDocuments"]}, ALLOWED_WIDGET_ENTITLEMENTS):
        failures.append("widget iCloud entitlement not caught")
    if violations_in_entitlements(dict(ALLOWED_WIDGET_ENTITLEMENTS), ALLOWED_WIDGET_ENTITLEMENTS):
        failures.append("false alarm on allowed widget entitlements")
    if not violations_in_plist({"NSContactsUsageDescription": "x"}):
        failures.append("extra permission not caught")
    if violations_in_plist({"NSFaceIDUsageDescription": "x"}):
        failures.append("false alarm on Face ID")
    if violations_in_plist({"NSCameraUsageDescription": "x"}):
        failures.append("false alarm on camera")
    if not violations_in_plist({"NSPhotoLibraryUsageDescription": "x"}):
        failures.append("photo library permission not caught")
    if not violations_in_manifest({"NSPrivacyAccessedAPITypes": []}, {"1C8F.1"}):
        failures.append("missing app group reason not caught")
    if violations_in_manifest(
        {"NSPrivacyAccessedAPITypes": [{"NSPrivacyAccessedAPITypeReasons": ["CA92.1", "1C8F.1"]}]}, {"CA92.1", "1C8F.1"}
    ):
        failures.append("false alarm on a complete privacy manifest")
    if not violations_in_package('.package(url: "https://github.com/x/y", from: "1.0.0")'):
        failures.append("remote package not caught")
    if not violations_in_plist({"NSAppTransportSecurity": {"NSAllowsArbitraryLoads": True}}):
        failures.append("App Transport Security exception not caught")
    if not violations_in_package('.package(name: "Lib", url: "https://github.com/x/y", from: "1.0.0")'):
        failures.append("named remote package not caught")
    if violations_in_package('.package(path: "../Local")'):
        failures.append("false alarm on a local package")
    if not violations_in_package('.package(id: "scope.name", from: "1.0.0")'):
        failures.append("registry package not caught")
    if not violations_in_package('.binaryTarget(name: "X", url: "u", checksum: "c")'):
        failures.append("binary target not caught")
    local = "packages:\n  NotebookCore:\n    path: Packages/NotebookCore\ntargets:\n  FromMyFather:\n    type: application\n"
    if violations_in_project(local):
        failures.append("false alarm on a local XcodeGen package")
    if violations_in_project((ROOT / "project.yml").read_text(encoding="utf-8")):
        failures.append("false alarm on this repo's project.yml")
    remote_samples = [
        "packages:\n  Lib:\n    url: https://github.com/x/y\n",
        "packages:\n  Lib:\n    github: x/y\n",
        "packages:\n  Lib: {url: https://github.com/x/y, from: 1.0.0}\n",
        "packages:\n    Lib:\n        url: https://github.com/x/y\n",
        "packages:\n  Lib: # remote\n    url: https://github.com/x/y\n",
        "\"packages\":\n  Lib:\n    github: x/y\n",
        "include:\n  - other.yml\n",
        "packages:\n  Lib:\n    \"url\": https://github.com/x/y\n",
        "packages:\n  Lib:\n    ? url\n    : https://github.com/x/y\n",
    ]
    for remote in remote_samples:
        if not violations_in_project(remote):
            failures.append(f"remote XcodeGen form not caught: {remote!r}")
    if is_package_test(("App", "Tests", "X.swift")) or not is_package_test(("Packages", "NotebookCore", "Tests", "X.swift")):
        failures.append("test-folder skip is wrong")
    for f in failures:
        print(f"::error::self-test: {f}")
    if failures:
        return 1
    print(f"Self-test passed: {len(bad_sources)} source rules caught, {len(allowed_sources)} allowed samples passed, "
          "entitlement, permission and package checks hold.")
    return 0


def main():
    if "--self-test" in sys.argv:
        return self_test()
    problems = check_repo()
    for path, name, why in problems:
        print(f"::error file={path.relative_to(ROOT)}::{name}: {why}")
    if problems:
        return 1
    print("Privacy guard passed: no network, no cloud database, no SDKs, only the allowed entitlements and usage strings.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
