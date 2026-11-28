# V110 — pedestrian recovery and fallback animation
- Both fallback knees use the same airborne bend, independent of walk phase.
- Active impact reactions cannot be restarted even if the cooldown expires.
- A minimum 0.8 s recovery cooldown begins after the actual reaction ends.
- Reset travel speed history at recovery to avoid stale acceleration estimates.
- No new models; Godot runtime not tested.
