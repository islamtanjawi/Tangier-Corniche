import json, struct, pathlib, sys
root = pathlib.Path(__file__).resolve().parents[1]
for p in sorted((root / "asset_library").rglob("*.glb.source")):
    with p.open("rb") as f:
        magic, version, total, size, kind = struct.unpack("<5I", f.read(20))
        assert magic == 0x46546c67 and version == 2 and kind == 0x4e4f534a and total == p.stat().st_size, p
        j = json.loads(f.read(size))
    print(p.relative_to(root), ", ".join(j.get("extensionsRequired", [])))
