#!/usr/bin/env python3
"""Print the versionCode an .aab carries.

`flutter build appbundle` does not write `output-metadata.json`: that file is
an APK-output artefact, so the release workflow used to `cat` a path that only
exists for APKs and fail after a successful build.

An .aab is a zip whose `base/manifest/AndroidManifest.xml` is the manifest in
protobuf form (Resources.proto, `XmlNode`). The root element is a `Package`
message: field 1 is the package name (string), field 2 the versionCode
(varint), field 3 the versionName (string). This reads those three fields and
nothing else — no protobuf library, no Android SDK.

    python3 scripts/aab_version_code.py app-release.aab          # "132 1.1.0"
    python3 scripts/aab_version_code.py --selftest               # exit 0

Exit status is 1 when the file is not a readable .aab or the fields are not
there, so a caller can decide what to do instead of reading a wrong number.
"""

import sys
import zipfile

MANIFEST = "base/manifest/AndroidManifest.xml"


def read_varint(data, pos):
    value = 0
    shift = 0
    while pos < len(data):
        byte = data[pos]
        pos += 1
        value |= (byte & 0x7F) << shift
        if not byte & 0x80:
            return value, pos
        shift += 7
        if shift > 63:
            break
    raise ValueError("truncated varint")


def top_level_fields(data):
    """Yield (field number, wire type, value) for one protobuf message."""
    pos = 0
    while pos < len(data):
        key, pos = read_varint(data, pos)
        field, wire = key >> 3, key & 0x07
        if wire == 0:
            value, pos = read_varint(data, pos)
        elif wire == 2:
            length, pos = read_varint(data, pos)
            value = data[pos:pos + length]
            pos += length
        elif wire == 5:
            value = data[pos:pos + 4]
            pos += 4
        elif wire == 1:
            value = data[pos:pos + 8]
            pos += 8
        else:
            raise ValueError(f"unsupported wire type {wire}")
        yield field, wire, value


def package_fields(path):
    with zipfile.ZipFile(path) as bundle:
        raw = bundle.read(MANIFEST)
    # The document wraps the root element: a string pool, then the node whose
    # body is the Package message. The Package message is the first
    # length-delimited field that parses as one, so walk the outer fields.
    for field, wire, value in top_level_fields(raw):
        if wire != 2 or not isinstance(value, bytes):
            continue
        found = {}
        try:
            for inner_field, inner_wire, inner_value in top_level_fields(value):
                if inner_field in (1, 2, 3) and inner_wire in (0, 2):
                    found.setdefault(inner_field, inner_value)
        except ValueError:
            continue
        if 1 in found and 2 in found:
            name = found[1].decode("utf-8", "replace")
            version = found.get(3, b"").decode("utf-8", "replace")
            return name, found[2], version
    raise ValueError("no package element in the bundle manifest")


def selftest():
    def varint(n):
        out = bytearray()
        while True:
            byte = n & 0x7F
            n >>= 7
            out.append(byte | (0x80 if n else 0))
            if not n:
                return bytes(out)

    def field(num, wire, payload):
        key = varint((num << 3) | wire)
        if wire == 0:
            return key + varint(payload)
        return key + varint(len(payload)) + payload

    package = (
        field(1, 2, b"com.example.app")
        + field(2, 0, 132)
        + field(3, 2, b"1.1.0")
    )
    node = field(1, 2, b"") + field(2, 2, package)
    with zipfile.ZipFile("/tmp/_aab_selftest.aab", "w") as bundle:
        bundle.writestr(MANIFEST, node)
    name, code, version = package_fields("/tmp/_aab_selftest.aab")
    assert name == "com.example.app", name
    assert code == 132, code
    assert version == "1.1.0", version
    print("selftest ok: com.example.app 132 1.1.0")


def main(argv):
    if argv and argv[0] == "--selftest":
        selftest()
        return 0
    if len(argv) != 1:
        sys.exit(__doc__)
    try:
        name, code, version = package_fields(argv[0])
    except (OSError, KeyError, ValueError, zipfile.BadZipFile) as error:
        print(f"could not read the version code: {error}", file=sys.stderr)
        return 1
    print(f"{code} {version} {name}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
