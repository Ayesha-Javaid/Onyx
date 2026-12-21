Look at the VDD! region again.

Its height is only:
\[
38.825\ \mu m
\]
Your observed VPWR stripe pitch is:
\[
175.120-125.120=50\ \mu m
\]
The VPWR stripe pitch is larger than the VDD! pin height.

This means that an arbitrary vertical SRAM placement could result in a power stripe missing the VDD! region entirely.

Our current placement works because the VPWR stripe at 125.12 µm intersects the supply region.

For the final dual-engine floorplan, I recommend initially placing both SRAMs at the same Y coordinate.
┌──────────────────────────────────────────────────┐
│                                                  │
│                                                  │
│    ┌──────────────┐        ┌──────────────┐      │
│    │   SRAM 0     │        │    SRAM 1    │      │
│════╪══════════════╪════════╪══════════════╪══════│
│    │              │        │              │      │
│════╪══════════════╪════════╪══════════════╪══════│
│    └──────────────┘        └──────────────┘      │
│                                                  │
│       Engine 0                 Engine 1          │
│                                                  │
└──────────────────────────────────────────────────┘
We'll recalculate alignment using the actual Tiny Tapeout power grid when integrating the final design.

Keep this observation documented in docs/memory.md. It could save us considerable debugging time later.