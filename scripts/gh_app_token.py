#!/usr/bin/env python3
import os
import sys
import time
import base64
import json
import subprocess
import urllib.request
import urllib.error

def b64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b'=').decode('utf-8')

def main():
    app_id = os.environ.get("CHILLEAST_APP_ID")
    priv_key_b64 = os.environ.get("CHILLEAST_APP_PRIVATE_KEY_B64")

    if not app_id or not priv_key_b64:
        print("Error: CHILLEAST_APP_ID or CHILLEAST_APP_PRIVATE_KEY_B64 not set", file=sys.stderr)
        sys.exit(1)

    pem_data = base64.b64decode(priv_key_b64)
    pem_path = "/tmp/app_private_key.pem"
    with open(pem_path, "wb") as f:
        f.write(pem_data)
    os.chmod(pem_path, 0o600)

    now = int(time.time())
    header = {"alg": "RS256", "typ": "JWT"}
    payload = {
        "iat": now - 60,
        "exp": now + 600,
        "iss": app_id
    }

    h_enc = b64url(json.dumps(header, separators=(',', ':')).encode('utf-8'))
    p_enc = b64url(json.dumps(payload, separators=(',', ':')).encode('utf-8'))
    signing_input = f"{h_enc}.{p_enc}".encode('utf-8')

    # Sign using openssl
    p = subprocess.run(
        ["openssl", "dgst", "-sha256", "-sign", pem_path],
        input=signing_input,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE
    )
    if p.returncode != 0:
        print(f"Openssl error: {p.stderr.decode()}", file=sys.stderr)
        sys.exit(1)

    sig_enc = b64url(p.stdout)
    jwt = f"{h_enc}.{p_enc}.{sig_enc}"

    # Get installation ID for SoilZhu/chilleast-cli
    req = urllib.request.Request(
        "https://api.github.com/repos/SoilZhu/chilleast-cli/installation",
        headers={
            "Authorization": f"Bearer {jwt}",
            "Accept": "application/vnd.github+json",
            "User-Agent": "ChilleastCLI-Agent"
        }
    )
    try:
        with urllib.request.urlopen(req) as resp:
            data = json.loads(resp.read().decode())
            installation_id = data["id"]
    except urllib.error.HTTPError as e:
        print(f"GitHub API Error getting installation: {e.code} {e.read().decode()}", file=sys.stderr)
        sys.exit(1)

    # Get access token
    req_token = urllib.request.Request(
        f"https://api.github.com/app/installations/{installation_id}/access_tokens",
        data=b"",
        headers={
            "Authorization": f"Bearer {jwt}",
            "Accept": "application/vnd.github+json",
            "User-Agent": "ChilleastCLI-Agent"
        },
        method="POST"
    )
    try:
        with urllib.request.urlopen(req_token) as resp:
            data = json.loads(resp.read().decode())
            token = data["token"]
            print(token)
    except urllib.error.HTTPError as e:
        print(f"GitHub API Error getting token: {e.code} {e.read().decode()}", file=sys.stderr)
        sys.exit(1)

if __name__ == "__main__":
    main()
