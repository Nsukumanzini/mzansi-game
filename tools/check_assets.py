"""Check vendor digests, glTF references and the structure of original GLBs."""
import hashlib
import json
from pathlib import Path
import struct

ASSETS = Path(__file__).resolve().parents[1] / "assets"
VENDOR = ASSETS / "vendor"
digests = json.loads((VENDOR / "sha256.json").read_text())
for name, expected in digests.items():
    data = (VENDOR / name).read_bytes()
    assert hashlib.sha256(data).hexdigest() == expected, name
    if name.endswith(".gltf"):
        model = json.loads(data)
        for resource in model.get("buffers", []) + model.get("images", []):
            target = (Path(name).parent / resource["uri"]).as_posix()
            assert target in digests, target

models = sorted((ASSETS / "original").glob("*.glb"))
assert len(models) == 10, "Expected 10 original GLBs"
for path in models:
    data = path.read_bytes()
    magic, version, size, json_size, kind = struct.unpack_from("<4sII I4s", data)
    assert (magic, version, size, kind) == (b"glTF", 2, len(data), b"JSON"), path
    document = json.loads(data[20:20 + json_size])
    assert document["meshes"] and document["materials"], path
    assert all("uri" not in buffer for buffer in document["buffers"]), path
print(f"Verified {len(digests)} vendor files and {len(models)} original GLBs")
