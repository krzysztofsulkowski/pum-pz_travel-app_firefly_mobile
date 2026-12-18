"""Build display-only boundaries from the backend's pinned Natural Earth dataset.

Requires Python 3 and shapely==2.1.2 (build tooling only, not a Flutter dependency).
Usage: python scripts/build-country-boundaries.py path/to/backend/countries.geojson.gz
"""
import gzip
import hashlib
import json
from pathlib import Path
import sys

from shapely.geometry import mapping, shape

SOURCE_SHA256 = "9eb0d84cd13c11c2d8bd933491641e9e20e5746b71799aeaf584da5a53cb791f"
ROOT = Path(__file__).resolve().parents[1]


def rounded(value):
    if isinstance(value, (tuple, list)):
        return [rounded(child) for child in value]
    return round(value, 6)


def build(source):
    raw = Path(source).read_bytes()
    if hashlib.sha256(raw).hexdigest() != SOURCE_SHA256:
        raise ValueError("Backend boundaries checksum mismatch")
    original = json.loads(gzip.decompress(raw))
    features = []
    before = after = 0
    for index, feature in enumerate(original["features"]):
        geometry = shape(feature["geometry"])
        if not geometry.is_valid:
            geometry = geometry.buffer(0)  # Matches the backend's polygon repair.
        simple = geometry.simplify(0.01, preserve_topology=True)
        if simple.is_empty or not simple.is_valid:
            raise ValueError("Invalid simplified geometry")
        reduced = dict(mapping(simple))
        reduced["coordinates"] = rounded(reduced["coordinates"])
        # Rounding must not destroy tiny islands or holes.
        if not shape(reduced).is_valid or shape(reduced).area == 0:
            reduced = mapping(simple)
        code = feature["properties"]["code"]
        features.append({"type": "Feature", "id": f"{code}:{index}",
                         "properties": {"code": code}, "geometry": reduced})
        before += len(json.dumps(feature["geometry"]))
        after += len(json.dumps(reduced))
    result = {"type": "FeatureCollection", "version": "Natural Earth 5.1.2",
              "features": features}
    content = json.dumps(result, separators=(",", ":")).encode()
    target = ROOT / "assets/maps/countries.geojson.gz"
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(gzip.compress(content, mtime=0))
    assert {f["properties"]["code"] for f in features} == {
        f["properties"]["code"] for f in original["features"]}
    print(f"{len(features)} features, {len(content)} decoded bytes, "
          f"{target.stat().st_size} gzip bytes; geometry JSON {before} -> {after}")
    print("Asset SHA256:", hashlib.sha256(target.read_bytes()).hexdigest())


if __name__ == "__main__":
    build(sys.argv[1])
