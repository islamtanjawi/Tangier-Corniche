V46 — Asset compatibility audit
47 archived GLB sources require EXT_meshopt_compression, KHR_mesh_quantization and KHR_texture_basisu. Their fallback geometry buffers are placeholders, not usable uncompressed geometry. Do not remove extension declarations or rename .source files to .glb.
Conversion requires a Meshopt decoder and KTX2/Basis transcoder, then export of ordinary glTF geometry and PNG/JPEG textures. Neither decoder toolchain nor Godot was available in this environment. No assets activated or converted.
Run python tools/audit_assets.py from the project to repeat the header audit.
