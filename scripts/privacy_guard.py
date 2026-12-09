#!/usr/bin/env python3
"""Kept privacy guard. Enforces the privacy promise in CI.

Kept has no account, no server, no analytics and no third-party SDKs. The only data that leaves the app is the
family copy: plain-text files of notes marked For them, written to the app's own iCloud Drive folder. Private notes
are sealed with a key in the iCloud Keychain and are never written to that folder (KeptCore tests prove it).

Usage:
    python3 -I scripts/privacy_guard.py              check the repo; exit 1 on any violation
    python3 -I scripts/privacy_guard.py --self-test  prove every rule catches what it should; exit 1 if one doesn't
"""
import pathlib
import plistlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCE_DIRS = ["App", "Packages/KeptCore/Sources"]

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
    "com.apple.developer.icloud-container-identifiers": ["iCloud.com.grahamdeno.kept"],
    "com.apple.developer.icloud-services": ["CloudDocuments"],
    "com.apple.developer.ubiquity-container-identifiers": ["iCloud.com.grahamdeno.kept"],
}

ALLOWED_USAGE_KEYS = {"NSFaceIDUsageDescription"}


def violations_in_source(text):
    return [(name, why) for name, pattern, why in SOURCE_RULES if pattern.search(text)]


def violations_in_entitlements(data):
    found = []
    for key, value in data.items():
        if key not in ALLOWED_ENTITLEMENTS:
            found.append(("entitlement", f"{key} is not allowed"))
        elif value != ALLOWED_ENTITLEMENTS[key]:
            found.append(("entitlement", f"{key} must be {ALLOWED_ENTITLEMENTS[key]}, found {value}"))
    return found


def violations_in_plist(data):
    found = []
    for key in data:
        if key.startswith("NS") and key.endswith("UsageDescription") and key not in ALLOWED_USAGE_KEYS:
            found.append(("permission", f"{key}: Kept asks for no permission besides Face ID"))
    if data.get("NSAppTransportSecurity"):
        found.append(("network", "NSAppTransportSecurity must not be set"))
    return found


def violations_in_package(text):
    if re.search(r"\.package\s*\(\s*url\s*:", text):
        return [("remote package", "no remote Swift packages")]
    return []


def check_repo():
    problems = []
    for folder in SOURCE_DIRS:
        for path in sorted((ROOT / folder).rglob("*.swift")):
            text = path.read_text(encoding="utf-8")
            for name, why in violations_in_source(text):
                problems.append((path, name, why))
    ent = ROOT / "App/Kept.entitlements"
    for name, why in violations_in_entitlements(plistlib.loads(ent.read_bytes())):
        problems.append((ent, name, why))
    info = ROOT / "App/Info.plist"
    for name, why in violations_in_plist(plistlib.loads(info.read_bytes())):
        problems.append((info, name, why))
    for pkg in [ROOT / "Packages/KeptCore/Package.swift"]:
        for name, why in violations_in_package(pkg.read_text(encoding="utf-8")):
            problems.append((pkg, name, why))
    project = (ROOT / "project.yml").read_text(encoding="utf-8")
    if re.search(r"^\s+url\s*:", project, re.M):
        problems.append((ROOT / "project.yml", "remote package", "no remote Swift packages"))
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
    if not violations_in_plist({"NSContactsUsageDescription": "x"}):
        failures.append("extra permission not caught")
    if violations_in_plist({"NSFaceIDUsageDescription": "x"}):
        failures.append("false alarm on Face ID")
    if not violations_in_package('.package(url: "https://github.com/x/y", from: "1.0.0")'):
        failures.append("remote package not caught")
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
    print("Privacy guard passed: no network, no cloud database, no SDKs, only the allowed entitlements and Face ID.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
