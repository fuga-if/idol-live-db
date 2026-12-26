import base64
import importlib.util
import json
import os
import shutil
import subprocess
import tempfile
import unittest

_spec = importlib.util.spec_from_file_location(
    "testflight", os.path.join(os.path.dirname(__file__), "..", "testflight.py"))
testflight = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(testflight)


def build(version):
    return {"attributes": {"version": version}}


class NextBuildTests(unittest.TestCase):
    def test_uses_repo_number_when_it_is_ahead(self):
        self.assertEqual(testflight.next_build("82", [build("80"), build("81")]), 82)

    def test_moves_past_the_highest_uploaded_number(self):
        self.assertEqual(testflight.next_build("80", [build("9"), build("81"), build("1.2")]), 82)

    def test_no_builds_yet(self):
        self.assertEqual(testflight.next_build("1", []), 1)


class ClosedVersionTests(unittest.TestCase):
    def test_released_version_is_closed(self):
        self.assertEqual(testflight.closed_state([{"attributes": {"appVersionState": "READY_FOR_DISTRIBUTION"}}]),
                         "READY_FOR_DISTRIBUTION")

    def test_version_in_preparation_or_missing_is_open(self):
        self.assertIsNone(testflight.closed_state([{"attributes": {"appVersionState": "PREPARE_FOR_SUBMISSION"}}]))
        self.assertIsNone(testflight.closed_state([]))


class EntitlementsTests(unittest.TestCase):
    def test_resolves_build_variables(self):
        resolved = testflight.resolve_entitlements(
            {"kv": "$(TeamIdentifierPrefix)$(CFBundleIdentifier)", "groups": ["group.x"]}, "com.example", "TEAM")
        self.assertEqual(resolved, {"kv": "TEAM.com.example", "groups": ["group.x"]})

    def test_unknown_variable_stops(self):
        with self.assertRaises(ValueError):
            testflight.resolve_entitlements({"a": "$(SOMETHING)"}, "com.example")

    def test_reports_dropped_items(self):
        want = {"icloud": ["CloudKit"], "env": "Production", "signin": ["Default"]}
        self.assertEqual(testflight.missing_entitlements(want, {"icloud": ["CloudKit", "x"], "env": "Development"}),
                         ["env", "signin"])
        self.assertEqual(testflight.missing_entitlements(want, dict(want, extra=True)), [])


@unittest.skipUnless(shutil.which("openssl"), "openssl が無い")
class TokenTests(unittest.TestCase):
    def test_signature_verifies_with_the_public_key(self):
        with tempfile.TemporaryDirectory() as work:
            key, pub, sig = (os.path.join(work, n) for n in ("key.pem", "pub.pem", "sig.der"))
            run = lambda *a, **k: subprocess.run(a, check=True, capture_output=True, **k)
            run("openssl", "genpkey", "-algorithm", "EC", "-pkeyopt", "ec_paramgen_curve:P-256", "-out", key)
            run("openssl", "pkey", "-in", key, "-pubout", "-out", pub)
            for now in range(1_800_000_000, 1_800_000_008):
                head, body, signature = testflight.token(key, "KID", "ISS", now).split(".")
                raw = base64.urlsafe_b64decode(signature + "==")
                self.assertEqual(len(raw), 64)

                def der_int(b):
                    b = b.lstrip(b"\0") or b"\0"
                    b = b"\0" + b if b[0] & 0x80 else b
                    return b"\x02" + bytes([len(b)]) + b
                inner = der_int(raw[:32]) + der_int(raw[32:])
                with open(sig, "wb") as f:
                    f.write(b"\x30" + bytes([len(inner)]) + inner)
                run("openssl", "dgst", "-sha256", "-verify", pub, "-signature", sig,
                    input=f"{head}.{body}".encode())
                claims = json.loads(base64.urlsafe_b64decode(body + "=="))
                self.assertEqual(claims["exp"] - claims["iat"], 900)


if __name__ == "__main__":
    unittest.main()
