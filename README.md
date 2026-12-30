# Mistral 5 Nano on an RX 9060 XT 16 GB: a leaner Strata engine

Patches, an expert mask and a build script for [Strata](https://github.com/Niko1221/Strata) that make Mistral 5 Nano
(NemoChonk 95B-A7B, IQ2_XS) need less RAM and return edited files faster on a 16 GB AMD card. Unofficial, not affiliated with Strata, Mistral or AMD.

## Results

Measured on one PC on 2026-12-29: RX 9060 XT 16 GB (gfx1200), Ryzen 7 5800X, 48 GB DDR4, Windows 11, 128K context, `--kv q8_0`.

| | Official engine 0.1.96 | This build |
|---|---:|---:|
| Hard tasks solved (of 87) | 70 | 72 |
| Time for them | 7071 s | 6715 s |
| New text | 59 tok/s | 63 tok/s |
| Return a whole file with small edits | 95-125 tok/s | 131-229 tok/s |
| Lowest free RAM during the runs | 5.0-5.6 GiB | 8.8-10.0 GiB |
| Peak VRAM, whole adapter | 14419 MiB | 14470 MiB, once 14634 |

> **Warning (2026-12-30): the shipped mask is for English, German and code only.** We counted no other languages when we made it, and it hurts them clearly.
> KL divergence from the unmasked model per word (0 = the same model, German destroyed by an early mask = 1.06):
> code 0.03, tool calls 0.02, German 0.05, maths 0.05, **knowledge questions 0.24, French/Spanish/Italian/Polish/Turkish/Japanese 0.73, Catalan and Galician 1.19**.
> For other languages leave out `NCX_EXPERT_MASK`. Copy windows work without it, but the RAM saving is gone.
> Two broader masks (13 % and 9 % off) removed most of that damage but solved only 62 and 64 of our 87 hard tasks, so we do not ship them.

How to read this:
- 70 against 72 is **within the noise**. The claim is "not measurably worse", not "smarter". The tasks are our own, mostly code.
- German text was compared blind on 8 texts: 3 better, 3 worse, 2 equal. **Other languages are damaged by the shipped mask, see the warning above.**
- Edit speed: 170-229 tok/s in the first test, 131-216 in the repeat with a build made exactly as described below, all files exact. The speed depends on how much of the answer repeats the request.

## What is in it

1. **Copy windows on AMD.** `--copy-window 256` from Strata PR 11637, enabled here for HIP: when an answer repeats text of the request, up to 256 tokens are checked at once.
2. **Expert mask.** `NCX_EXPERT_MASK=file` switches experts off. The router never picks them and they are not loaded into RAM. `masks/experts-off.txt` drops 18 % of the 14336 experts.
3. **Expert counts.** `NCX_EXPERT_STATS=file` counts which experts your own requests use.
4. Other open Strata pull requests, listed below. On this card they did not change the speed of new text beyond the noise.

## Build (Windows)

Needs Git, Python 3, CMake, Ninja, Visual Studio 2022 Build Tools with C++, and about 6 GB for the ROCm packages the script downloads from AMD.

```bat
git clone https://github.com/finnmeessen-cyber/strata-rx9060xt C:\strata-rx9060xt
git clone -c core.autocrlf=false https://github.com/Niko1221/Strata C:\strata-src
cd /d C:\strata-src
git checkout 464a7bde8c67caf98a65a971fa8bc9856720941c
for %f in (C:\strata-rx9060xt\patches\*.patch) do git apply --whitespace=nowarn "%f"
C:\strata-rx9060xt\build_9060.bat build
```

- `core.autocrlf=false` matters: with Windows line endings no patch applies.
- The `for` line is for `cmd`. In a `.bat` file write `%%f`.
- The script builds for gfx1200 only. Another card needs another `NC_HIP_ARCH`, which we did not test.

## Use

1. Install Strata 0.2.44 and the model the normal way and check that it runs.
2. Copy the folder `components\shapes\nemochonk\engine\0.1.96-windows-x86_64-hip` from your Strata folder to a new place, for example `C:\strata-lean`,
   and replace `strata-nemochonk.exe` in the copy with the one you built. The official files stay untouched.
3. Make a copy of your run config (`install\strata-nemochonk-*.json`) and change:

```json
"exe": "C:/strata-lean/strata-nemochonk.exe",
"user_args": ["--ctx", "131072", "--kv", "q8_0", "--vram-gib", "13.2", "--ram-gib", "17.5", "--spec", "1", "--cpu-experts", "12", "--copy-window", "256"],
"env": {"NCX_SPEC_SAMPLED": "1", "NCX_SERVE_SUPER": "1", "NCX_EXPERT_MASK": "C:/strata-rx9060xt/masks/experts-off.txt"}
```

4. Start it from the Strata folder `terminal\0.1.96`: `python\python.exe strata.py serve --profile C:\path\to\your-copy.json --host 127.0.0.1 --port 8080`

The engine log then shows `expert mask: slot 27, 84 experts off` and `copy windows: up to 256 drafts`. To go back, use the original config.
We started with at least 29.5 GiB of free RAM; the engine used up to 27.1 GiB.

## Make your own mask

The shipped mask fits code, German and tool calls. If you use it for something else, count first:

1. Run your typical requests with `NCX_EXPERT_STATS=C:/my-counts.txt` and without a mask.
2. `python masks/make_mask.py` with that file, see the text at the top of the script.

**Count every kind of use, each language on its own, and also long answers with thinking.** Our first mask came from code and logic only and dropped 44 %. It still solved 31 of 42 hard tasks (official engine: 32),
but its German was destroyed. A coding benchmark alone would have passed it. In our tests, copied files contained errors from 56 % off.

## Tried without gain

- Starting with the user's most used experts (`NCX_EXPERT_PRIOR`): 59.7 against 59.8 tok/s.
- `NCX_STABLE_SPEC=1`: the same prompt at temperature 0 still gave different texts.
- `NCX_WIDE_STEP=1`, `--cpu-experts 8`, `--tmax 512`, `--ram-gib 20.5`: slower or equal.
- With 98 % of the experts found in VRAM, new text still ran at about 60-75 tok/s, so VRAM hits are not the limit there.

## Credits

Strata is by Niko1221 and contributors (MIT, `LICENSE-STRATA`). Most patches are their open pull requests, some merged by hand. Errors in the merging are ours.

| Author | Pull requests |
|---|---|
| Alon-W | [11932](https://github.com/Niko1221/Strata/pull/11932), [12032](https://github.com/Niko1221/Strata/pull/12032), [12031](https://github.com/Niko1221/Strata/pull/12031), [11934](https://github.com/Niko1221/Strata/pull/11934), [11923](https://github.com/Niko1221/Strata/pull/11923), [11699](https://github.com/Niko1221/Strata/pull/11699), [11698](https://github.com/Niko1221/Strata/pull/11698), [11941](https://github.com/Niko1221/Strata/pull/11941), [11696](https://github.com/Niko1221/Strata/pull/11696) |
| abenzerps | [11838](https://github.com/Niko1221/Strata/pull/11838), [11836](https://github.com/Niko1221/Strata/pull/11836), [11835](https://github.com/Niko1221/Strata/pull/11835) |
| ShualYearot | [11637](https://github.com/Niko1221/Strata/pull/11637) (copy windows) |
| TsarSecurity | [12029](https://github.com/Niko1221/Strata/pull/12029) |
| sankerXD | [11778](https://github.com/Niko1221/Strata/pull/11778) |
| alcantaraw | [11639](https://github.com/Niko1221/Strata/pull/11639) |

Patches 0005, 0006 and 0017 are our own. Engine work, measurements and this text were made with AI help (Claude).
No model weights and no binaries are included.
