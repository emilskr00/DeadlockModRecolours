# Deadlock skin recolors

Personal skin mods for Valve's *Deadlock*, plus the small toolchain I wrote to build them. Texture work needs no Valve SDK: the tools read and write Source 2's packed formats directly. Material and model changes are recompiled with CS2 Workshop Tools.

| Skin | Look |
|---|---|
| **Nebula Archmage** (`nebula_rem/`) | Royal-blue robe repainted as a procedural nebula (violet, magenta and teal, with scattered stars and four-point sparkles); gold trim turned silver, red accents cyan, wand star tips a vivid violet-cyan glow. |
| **Rem the White** (`white_rem/`) | Ivory robes with gold trim, a champagne hat, an ivory wand with warm white-gold glowing tips, deep purple fur with lilac markings, and glowing crimson eyes. |
| **Goth Mina** (`goth_mina/`) | Mina's schoolgirl outfit made goth: black blouse, black tartan with a deep accent and bright pinstripes, accent tie, porcelain skin with no blush, dark lipstick and smoky eyeshadow, black hair with accent streaks, near-black umbrella. Two palettes (crimson, violet), each with her original hair or long hair. |
| **Violet Mina** (`violet_mina/`) | Original Mina with long hair (from a *Long Hair Mina* mod), recolored violet: indigo-violet outfit, violet umbrella, bag, charm, eyes and lips, black hair with violet streaks, and violet ability effects (particles and summoned bats). |

The Rem skins are built on top of the *Wizard Rem* skin from GameBanana (mod 706878, "Rem & Relaxation Skin" by CrackheadJones). Goth Mina is built on a *Schoolgirl Mina* skin (GameBanana mod 647462); its long-hair variants reuse the hair mesh from a *Long Hair Mina* mod (GameBanana mod 657299). None of those mods or any game assets are included here: the build reads them from your own Deadlock install.

## How it works

```
installed mod VPK ──► extract (Vpk.cs) ──► .vtex_c ──► DDS (VtexTools.ToDds) ──► PNG (texconv)
                                                                                    │
         single-file VPK ◄── pack (vpkpack.ps1) ◄── splice BC7 mips (VtexTools.Patch) ◄── BC7 DDS (texconv) ◄── recolor (C#)
```

- **`tools/Vpk.cs`** reads Valve VPK v1/v2 directories, including multi-part archives (`pak01_dir.vpk` + `pak01_NNN.vpk`).
- **`tools/vpkpack.ps1`** writes a single-file VPK v2 with CRC32s (the layout Deadlock addons use). Round-trip tested byte-for-byte.
- **`tools/VtexTools.cs`** parses the Source 2 resource header and `DATA` block of a compiled texture, checks that the pixel data is an uncompressed BC7 mip chain, and swaps that chain for a new one. Valve stores mips smallest-first and DDS stores them largest-first, so the order is reversed when splicing. The original header is kept, so no resource compiler is needed. Verified by decoding a spliced texture and comparing it with Source 2 Viewer's decode (identical).
- **`nebula_rem/Nebula.cs` and `white_rem/White.cs`** are the recolors. Each pixel is put into a soft class (royal blue, gold, red, pale lining, iridescent) by hue, saturation and value, with smoothstep weights so anti-aliased edges blend instead of fringing. The original shading is carried through via value. Nebula adds fBm value noise and hashed per-cell stars. Alpha (metalness) is left untouched.
- **`tools/build-skin.ps1`** runs the whole pipeline from a list of `(texture path, mode)` jobs.
- **`white_rem/compile-eyes.ps1`** handles Rem's glowing eyes, which get their color from a constant inside the material (`g_vSelfIllumTint1`), not from a texture. It decompiles the material with Source 2 Viewer CLI, swaps the tint, and recompiles it with CS2 Workshop Tools' `resourcecompiler`. CS2 doesn't ship Deadlock's `pbr` shader, so the script copies Deadlock's own `pbr_*.vcs` files into a CS2 addon for the compiler to use.
- **`goth_mina/Goth.cs`** recolors Mina by texture region. The face uses UV-space ellipses for the lips and eyes, since its layout is fixed. The tartan pinstripes are told apart from the white blouse by a blurred "nearby red" map.
- **`goth_mina/compile-models.ps1`** rebuilds the schoolgirl model for the current game. `tools/sync-from-game.ps1` copies the game model's current attachments and hero game data into it, since the mod predates an update that added camera attachments, and without them the camera zooms into the hero. It is then compiled as is, and again with long hair from `merge-longhair.ps1`.
- **`violet_mina/compile-fx.ps1`** recolors Mina's abilities. Ability colors live in particle systems (`.vpcf`), not textures. The script decompiles all of her particle systems, hue-shifts every saturated red color (`tools/recolor-vpcf.ps1`), and recompiles the 72 that changed with CS2's `resourcecompiler`. A round trip through the decompiler confirms the operators are untouched. The summoned bats' materials get the same treatment.
- **`merge-longhair.ps1`** gives the schoolgirl model long hair. Both models are decompiled to ModelDoc source (`.vmdl` + `.dmx`), and the long-hair mesh is added to the schoolgirl model. Its 9 extra hair bones are grafted into the skeleton under their original parent, the cloth `Softbody` node that swings them is copied over, and the hair is added to both head bodygroups. The result is then recompiled with `resourcecompiler`.

## Building

Requirements: Windows PowerShell 5.1, a Deadlock install with the Wizard Rem mod downloaded through Deadlock Mod Manager, and [`texconv.exe`](https://github.com/microsoft/DirectXTex/releases) placed at `tools/texconv/texconv.exe`.

```powershell
./white_rem/compile-eyes.ps1   # optional: crimson eyes (needs CS2 Workshop Tools + Source 2 Viewer CLI in tools/vrf)
./white_rem/build.ps1      # -> white_rem/release/{mustache,no-mustache}/pak04_dir.vpk
./nebula_rem/build.ps1     # -> nebula_rem/release/{mustache,no-mustache}/pak04_dir.vpk
./goth_mina/compile-models.ps1   # rebuilds Mina's model for the current game + long hair (needs CS2 Workshop Tools, run compile-eyes.ps1 once first)
./violet_mina/compile-model.ps1; ./violet_mina/compile-fx.ps1; ./violet_mina/build.ps1   # -> violet_mina/release/pak06_dir.vpk
./goth_mina/build.ps1      # -> goth_mina/release/{crimson,violet}-{short,long}/pak05_dir.vpk
```

Add the resulting VPK to Deadlock Mod Manager as a local mod and disable the original skin it's built on.

## Limitations

- Ability effects are only recolored for Violet Mina. The Rem skins keep their original ability colors.
- The nebula noise is generated in texture space, so faint seams can appear where UV islands meet on the model.
- Only uncompressed BC7 textures are supported, which covers every texture these skins touch.
- The Schoolgirl Mina mod ships its own AG2 skeleton (`vampirebat.vnmskel_c`) from before a game update reordered Mina's bones, which tears the mesh apart in-game. The Goth Mina build leaves it out, so the game's current skeleton is used.
- Goth Mina's long-hair variants are experimental. The long-hair mesh was rigged for Mina's original body, so on the schoolgirl model it sits too bulky and doesn't attach properly. Fitting it would need manual work in Blender. Violet Mina gets long hair by using the original model instead.
