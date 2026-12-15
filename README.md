# Deadlock skin recolors

Personal texture mods for Rem in Valve's *Deadlock*, plus the small toolchain I wrote to build them. There's no Valve SDK involved: the tools read and write Source 2's packed formats directly.

| Skin | Look |
|---|---|
| **Nebula Archmage** (`nebula_rem/`) | Royal-blue robe repainted as a procedural nebula (violet, magenta and teal, with scattered stars and four-point sparkles); gold trim turned silver, red accents cyan, wand star tips a vivid violet-cyan glow. |
| **Rem the White** (`white_rem/`) | Ivory robes with gold trim, a champagne hat, an ivory wand with warm white-gold glowing tips, and Rem's charcoal fur lifted to white with soft moonlight markings. |

Both are built on top of the *Wizard Rem* skin from GameBanana (mod 706878, "Rem & Relaxation Skin" by CrackheadJones). That mod and all game assets are **not** included here: the build reads them from your own Deadlock install.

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

## Building

Requirements: Windows PowerShell 5.1, a Deadlock install with the Wizard Rem mod downloaded through Deadlock Mod Manager, and [`texconv.exe`](https://github.com/microsoft/DirectXTex/releases) placed at `tools/texconv/texconv.exe`.

```powershell
./white_rem/build.ps1      # -> white_rem/release/{mustache,no-mustache}/pak04_dir.vpk
./nebula_rem/build.ps1     # -> nebula_rem/release/{mustache,no-mustache}/pak04_dir.vpk
```

Add the resulting VPK to Deadlock Mod Manager as a local mod and disable the original Wizard Rem skin.

## Limitations

- Ability effect colors come from particle definitions (`.vpcf_c`), not textures, so they're unchanged. Recoloring them needs Valve's resource compiler (CS2 Workshop Tools).
- The nebula noise is generated in texture space, so faint seams can appear where UV islands meet on the model.
- Only uncompressed BC7 textures are supported, which covers every texture these skins touch.
