#!/usr/bin/env python3
"""TestFlight へ上げる自動ビルド (.github/workflows/testflight.yml) の手伝い。標準ライブラリだけで動く。

    python3 tools/testflight.py next-build 2.14.0 81        # 次に使うビルド番号 (その版が閉じていれば止める)
    python3 tools/testflight.py entitlements IN.entitlements com.example.app OUT.plist
    python3 tools/testflight.py check-entitlements WANT.plist GOT.plist

App Store Connect の鍵は環境変数で受け取る: ASC_KEY_PATH (.p8 の場所)・ASC_KEY_ID・ASC_ISSUER_ID。
中身も番号も出力しない。

# なぜ entitlements を自分で展開するか

Archive は署名なしで作る。署名つきで作ると、毎回まっさらな GitHub のランナーが実行のたびに
開発用の証明書を 1 枚ずつ発行し、上限に当たって止まる。署名は書き出し (exportArchive) で
Apple のクラウドが付ける。ただし署名なしのアプリには entitlements が入っておらず、書き出しは
それを引き継ぐだけなので、そのまま出すと iCloud や Sign in with Apple が黙って外れる。
そこで変数を展開した entitlements を仮の署名で埋め、書き出したあとに残っているかを見比べる。
"""
import base64
import json
import os
import plistlib
import subprocess
import sys
import time
import urllib.parse
import urllib.request

BUNDLE_ID = "com.fugaif.ImasLiveDB"
TEAM_ID = "GQ3WP34LFW"
BASE = "https://api.appstoreconnect.apple.com"

# 審査を通った版にはビルドを足せない。長いビルドのあとに弾かれないよう、最初に見る。
CLOSED = {
    "ACCEPTED", "PENDING_APPLE_RELEASE", "PENDING_DEVELOPER_RELEASE",
    "PROCESSING_FOR_DISTRIBUTION", "READY_FOR_DISTRIBUTION", "REPLACED_WITH_NEW_VERSION",
    "PROCESSING_FOR_APP_STORE", "READY_FOR_SALE",
}


def b64url(raw):
    return base64.urlsafe_b64encode(raw).rstrip(b"=").decode()


def der_to_raw(der):
    """openssl が出す DER の ECDSA 署名を、JWT が求める r||s (各 32 バイト) にする。"""
    if len(der) < 8 or der[0] != 0x30:
        raise ValueError("ECDSA の署名の形ではない")
    pos = 2 if der[1] < 0x80 else 2 + (der[1] & 0x7F)
    out = b""
    for _ in range(2):
        if der[pos] != 0x02:
            raise ValueError("ECDSA の署名の形ではない")
        size = der[pos + 1]
        number = int.from_bytes(der[pos + 2:pos + 2 + size], "big")
        out += number.to_bytes(32, "big")
        pos += 2 + size
    return out


def token(key_path, key_id, issuer, now=None):
    now = int(now if now is not None else time.time())
    head = b64url(json.dumps({"alg": "ES256", "kid": key_id, "typ": "JWT"}).encode())
    body = b64url(json.dumps({"iss": issuer, "iat": now, "exp": now + 900,
                              "aud": "appstoreconnect-v1"}).encode())
    signed = f"{head}.{body}"
    der = subprocess.run(["openssl", "dgst", "-sha256", "-sign", key_path],
                         input=signed.encode(), capture_output=True, check=True).stdout
    return f"{signed}.{b64url(der_to_raw(der))}"


def api(path, **query):
    url = BASE + path + ("?" + urllib.parse.urlencode(query) if query else "")
    jwt = token(os.environ["ASC_KEY_PATH"], os.environ["ASC_KEY_ID"], os.environ["ASC_ISSUER_ID"])
    request = urllib.request.Request(url, headers={"Authorization": f"Bearer {jwt}"})
    with urllib.request.urlopen(request, timeout=30) as response:
        return json.load(response)


def next_build(repo_build, builds):
    """リポジトリの番号と、上がっている最大の番号 + 1 の大きいほう。"""
    uploaded = [int(b["attributes"]["version"]) for b in builds
                if str(b["attributes"].get("version", "")).isdigit()]
    return max([int(repo_build)] + [n + 1 for n in uploaded])


def closed_state(versions):
    for version in versions:
        for key in ("appVersionState", "appStoreState"):
            state = version["attributes"].get(key)
            if state in CLOSED:
                return state
    return None


def resolve_entitlements(entitlements, bundle_id, team_id=TEAM_ID):
    """Xcode のビルド変数を実際の値にする。知らない変数が残っていたら止める。"""
    values = {
        "$(TeamIdentifierPrefix)": team_id + ".",
        "$(AppIdentifierPrefix)": team_id + ".",
        "$(CFBundleIdentifier)": bundle_id,
        "$(PRODUCT_BUNDLE_IDENTIFIER)": bundle_id,
        "$(DEVELOPMENT_TEAM)": team_id,
    }

    def walk(value):
        if isinstance(value, str):
            for name, real in values.items():
                value = value.replace(name, real)
            if "$(" in value or "${" in value:
                raise ValueError(f"展開できない変数が残っている: {value}")
            return value
        if isinstance(value, list):
            return [walk(v) for v in value]
        if isinstance(value, dict):
            return {k: walk(v) for k, v in value.items()}
        return value

    return walk(entitlements)


def missing_entitlements(want, got):
    """want にあって got に無い (または中身が足りない) 項目の名前。"""
    missing = []
    for key, value in want.items():
        have = got.get(key)
        if isinstance(value, list):
            ok = isinstance(have, list) and all(v in have for v in value)
        else:
            ok = have == value
        if not ok:
            missing.append(key)
    return missing


def main(argv):
    if len(argv) == 3 and argv[0] == "next-build" and argv[2].isdigit():
        app = api("/v1/apps", **{"filter[bundleId]": BUNDLE_ID})["data"][0]["id"]
        versions = api(f"/v1/apps/{app}/appStoreVersions",
                       **{"filter[versionString]": argv[1], "filter[platform]": "IOS"})["data"]
        state = closed_state(versions)
        if state:
            print(f"error: {argv[1]} は App Store Connect で {state}。ビルドを足せないので、"
                  "project.yml の MARKETING_VERSION を上げる", file=sys.stderr)
            return 1
        builds = api("/v1/builds", **{"filter[app]": app, "sort": "-uploadedDate", "limit": 200})["data"]
        print(next_build(argv[2], builds))
        return 0
    if len(argv) == 4 and argv[0] == "entitlements":
        with open(argv[1], "rb") as f:
            resolved = resolve_entitlements(plistlib.load(f), argv[2])
        with open(argv[3], "wb") as f:
            plistlib.dump(resolved, f)
        return 0
    if len(argv) == 3 and argv[0] == "check-entitlements":
        with open(argv[1], "rb") as f:
            want = plistlib.load(f)
        with open(argv[2], "rb") as f:
            got = plistlib.load(f)
        missing = missing_entitlements(want, got)
        if missing:
            print("error: 署名に入っていない entitlements: " + ", ".join(missing), file=sys.stderr)
            return 1
        print(f"entitlements {len(want)} 項目がそろっている")
        return 0
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
