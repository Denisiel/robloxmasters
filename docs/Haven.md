# SOULLESS | Highland Haven

The place starts in a single hub. Expedition maps, enemies and the old test stand are excluded. The earlier branch retains the original prototype.

## Desktop controls

- Move with WASD, hold Shift to sprint, use Alt to dash and Space to jump or mantle at a ledge. Hold either mouse button with an empty hand to reach for a grip.
- Open the backpack with Tab. H takes you to storage. E interacts nearby. Ctrl releases the cursor.
- Drag items to arrange them or use Auto-pack. Shift-click transfers between storage and backpack. Left and right clicks equip to the corresponding hand. Keys 1–4 swap the assigned item with the item already held in that hand.
- T opens trade and P opens party.

## Assets

The local Haven-Art.blend scene is the source for 114 components. Haven-Art.py exports the Blender transforms, dimensions and colors. ImportedArt in Server reconstructs them as native parts. The interface reuses the resulting geometry. Other scenery still uses procedural placeholders.

## Verification and release

Lune passed 142 checks including repeated quick swaps, invalid moves and mocked profile leases. Studio smoke checks covered sprint speed, camera field of view, a ledge mantle and the storage interface. Studio data is in memory and resets when the server stops.

Before publishing, test rejoining, simultaneous logins and shutdown saves in an isolated experience. Verify trading with two clients including disconnects. Saves across two profiles are not atomic during a server crash. Touch and controller controls are outside this desktop pass.
