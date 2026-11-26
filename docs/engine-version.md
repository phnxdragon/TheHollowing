# Engine version pin

| Item | Value |
|---|---|
| Engine | Godot **4.7.2-stable** (standard build, GDScript only; not .NET/mono) |
| Version string | `4.7.2.stable.official.ed1daf0bf` |
| Release date | 2026-08-18 (GitHub release `4.7.2-stable`) |
| Pinned on | 2026-11-25 (M0-04). Verified latest stable tag on github.com/godotengine/godot that day (tags 4.7, 4.7.1, 4.7.2; 4.8 not stable). |
| Source | https://github.com/godotengine/godot/releases/tag/4.7.2-stable |
| `project.godot` | `config/features=PackedStringArray("4.7", "GL Compatibility")` |
| Renderer | GL Compatibility (desktop + mobile). Widest device reach (iPhone 11 class, 2015 iGPU, 2020 mid-range Android); 2D-only game. |

## Checksums (SHA512, verified against the release's `SHA512-SUMS.txt`)
| File | SHA512 |
|---|---|
| `Godot_v4.7.2-stable_linux.x86_64.zip` (headless editor/CI) | `9aa00f7a605200940bce3027a567b782f49bd8e940dd06ae9e987bd65aee1b1467edd56ed84fcdcbdd44354bf613bdbb4e5d2913e925850368e150c59ed54c65` |
| `Godot_v4.7.2-stable_export_templates.tpz` | `ca4d71c4d7b81dfc15d1a98baa07534aa95b03fdda78a0075b06672e1648d2e5f40980c9adc28d23e1b92e732ee7bf3461997aa804af74ec2fcd7a93ccb84079` |

The same values are pinned in `.github/workflows/ci.yml`; CI fails on mismatch.
Note: the sums file is from the same GitHub release as the binaries (no independent signature check yet).

## Install locations (shared box)
- Editor: `/home/box/tools/godot-4.7.2/godot` → `Godot_v4.7.2-stable_linux.x86_64`
- Templates: `~/.local/share/godot/export_templates/4.7.2.stable/`
- `tools/ci.sh` refuses to run if `godot --version` ≠ the pinned string.

## Upgrade policy
- Every build (PC, iOS, later Android) uses exactly this version: editor, CI image, export templates.
- An upgrade is a **proposal to JP** with the reason, the release notes reviewed, and a full CI + device test pass on a `feat/` branch. Patch releases (4.7.x) are still proposals.
- **No upgrades after Alpha without Brad's OK** (console porting partners lock versions).
- On upgrade: update this file, `project.godot` features, `tools/ci.sh` PIN, `ci.yml` URLs + SHA512s, and the box install, in one commit.
