import base64
import binascii
import configparser
import json
import pathlib
import sys
import urllib.parse


def to_sri(hash: str):
    raw = binascii.unhexlify(hash)
    b64 = base64.b64encode(raw).decode()
    return f"sha256-{b64}"


def main(dir: str):
    result = []
    for file in (pathlib.Path(dir) / "subprojects").glob("*.wrap"):
        parser = configparser.ConfigParser()
        _ = parser.read(file)
        sections = parser.sections()
        if "wrap-file" not in sections:
            continue

        url = parser.get("wrap-file", "source_url")
        if "crates.io" not in url:
            continue

        parsed = urllib.parse.urlparse(url)
        # crates.io/api/v1/crates/<name>/<version>/download or
        # static.crates.io/crates/<name>/<version>/download.
        # Wrap files may be named differently from the crate (e.g. syn-2-rs).
        path = parsed.path.split("/")
        i = path.index("crates")
        name, version = path[i + 1], path[i + 2]
        assert parser.get("wrap-file", "source_filename") == f"{name}-{version}.tar.gz"

        hash = to_sri(parser.get("wrap-file", "source_hash"))

        result.append({
            "pname": name,
            "version": version,
            "hash": hash,
        })

    here = pathlib.Path(__file__).parent
    with (here / "wraps.json").open("w") as fd:
        json.dump(result, fd, indent=4)
        _ = fd.write("\n")


if __name__ == '__main__':
    main(*sys.argv[1:])
