# SOULLESS | Highland Haven

The place starts in a single hub. Expedition maps, enemies and the old test stand are excluded. The earlier branch retains the original prototype.

## Desktop controls

- Move with WASD, hold Shift to sprint, use Alt to dash and Space to jump or mantle at a ledge. Hold either mouse button with an empty hand to reach for a grip.
- Open the backpack with Tab. H takes you to storage. E interacts nearby. Ctrl releases the cursor.
- Click an item in storage mode to move it to the other panel. In the backpack alone, left or right click to equip and click a held item to put it away. Delete requires a second press within 2.5 seconds.
- Drag items to Quick keys. Click Left or Right under a key to switch its hand. Press 1–4 to swap the item with the one held in that hand. Drag back to the grid to unassign. The grid automatically lays out carried items.
- T opens trade and P opens party.

## Expedition backpack

Open Tab → Pack layout to arrange the same inventory before departure. Grid returns to the hub view. Drag inside the ring or use Auto-pack. Each item's full footprint must fit. Quick keys sit on the sides. The hub grid hides the saved coordinates.

A run snapshot automatically selects the ring. Green outlines indicate fully protected items and gold labels show the protected fraction. Storage keeps its grid. The run snapshot was simulated in Studio. Expedition entry remains disabled.

## Assets

The local Haven-Art.blend scene is the source for 114 components. Haven-Art.py exports the Blender transforms, dimensions and colors. ImportedArt in Server reconstructs them as native parts. The interface reuses the resulting geometry. Other scenery still uses procedural placeholders.

## Verification and release

Lune passed 142 checks including repeated quick swaps, invalid moves and mocked profile leases. Studio smoke checks covered sprint speed, camera field of view, a ledge mantle and the storage interface. Studio data is in memory and resets when the server stops.

Before publishing, test rejoining, simultaneous logins and shutdown saves in an isolated experience. Verify trading with two clients including disconnects. Saves across two profiles are not atomic during a server crash. Touch and controller controls are outside this desktop pass.
