"""Fetch redistributable Poly Haven assets and verify the upstream MD5s."""
import hashlib
import json
from pathlib import Path
from subprocess import check_output

root = Path(__file__).resolve().parents[1] / "assets/vendor"
manifest = {}

def fetch(meta, destination):
    destination.parent.mkdir(parents=True, exist_ok=True)
    data = check_output(["curl", "-fsSL", "--retry", "2", "--max-time", "90", meta["url"]])
    if hashlib.md5(data).hexdigest() != meta["md5"]:
        raise ValueError(f"Upstream checksum mismatch: {destination}")
    destination.write_bytes(data)
    manifest[destination.relative_to(root).as_posix()] = hashlib.sha256(data).hexdigest()

def metadata(name):
    return json.loads(check_output(["curl", "-fsSL", "--retry", "2", "--max-time", "30", f"https://api.polyhaven.com/files/{name}"]))

for name in ["asphalt_02", "brick_wall_001", "concrete_wall_006"]:
    files = metadata(name)
    for channel, key in [("albedo", "Diffuse"), ("normal", "nor_gl"), ("roughness", "Rough")]:
        fetch(files[key]["1k"]["jpg"], root / name / f"{channel}.jpg")

for name in ["painted_wooden_bench", "street_lamp_01", "quiver_tree_01"]:
    model = metadata(name)["gltf"]["1k"]["gltf"]
    fetch(model, root / name / f"{name}.gltf")
    for path, meta in model["include"].items():
        fetch(meta, root / name / path)

(root / "sha256.json").write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n")
