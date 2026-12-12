"""Write the connector token without returning it to the Ansible controller."""

import argparse
import os
import re
import tempfile
from pathlib import Path

import boto3


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("region")
    parser.add_argument("secret_id")
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()

    client = boto3.client("secretsmanager", region_name=args.region)
    secret = client.get_secret_value(SecretId=args.secret_id)
    token = secret.get("SecretString", "").strip()
    if not re.fullmatch(r"[A-Za-z0-9+/_-]+={0,2}", token):
        raise ValueError("The tunnel secret must contain the raw Cloudflare connector token.")

    if args.destination.exists() and args.destination.read_text() == token:
        return

    with tempfile.NamedTemporaryFile(
        mode="w", dir=args.destination.parent, delete=False
    ) as token_file:
        temporary_path = Path(token_file.name)
        try:
            token_file.write(token)
            token_file.close()
            os.replace(temporary_path, args.destination)
        finally:
            temporary_path.unlink(missing_ok=True)

    print("updated")


if __name__ == "__main__":
    main()
