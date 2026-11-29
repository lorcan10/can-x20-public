# VIctory benchmark results

These Windows runs used a Ryzen 5 2600, Radeon RX 6800 XT, and 32 GB of RAM. Most used the Series S profile with 1080p output. The target was 66.7 ms per rendered frame (15 FPS).

## Method

The runtime reports frame statistics for short windows. Medians and p95 figures below are calculated across those windows. Compare similar draw counts and cache states. Reported frame times describe rendered frames and exclude frames added by frame generation.

- The exploratory runs use draw-count bands to compare similar scene loads.
- The opening sequence is the repeatable benchmark on the 6700 XT fork. [Bench-Mission1.ps1](Bench-Mission1.ps1) separates its lighter and heavier gameplay stretches.
- [Compare-Settled.ps1](Compare-Settled.ps1) compares world windows with at least 1,000 draws and no pipelines still being created. [Parse-VictoryLog.ps1](Parse-VictoryLog.ps1) summarizes a log by scene class.

## Initial fork comparison

| Runtime and configuration | Workload | Median frame time | Notes |
| --- | --- | ---: | --- |
| Belobug, synchronous submission | Heavy test scene | 285 ms | Submission ahead of the GPU caused device resets in the alternatives tested. |
| ruff-lab, relay enabled and late wait 3 | 38 heavy windows, 3,642 median draws | 225 ms | p95 was 534 ms. This run reached 13.5 minutes without a device reset. |
| VIctory-6700XT, diagnostics build, default list workers | 35 windows with 3,000–4,200 draws | 131 ms | p95 was 279 ms. The best steady stretch was 112–117 ms. |

The initial Belobug runs spent substantial time preparing buffers and textures. Profiling on VIctory-6700XT showed the list workers close to saturation. Runtime translation accounted for about 62% of sampled CPU time on those workers.

## VIctory-6700XT opening benchmark

| Experiment | Result |
| --- | --- |
| Release profile | About 4–6% faster than the diagnostics build in the well-sampled 3,000–5,000 draw bands. |
| Release with mimalloc | Heavy median fell from 113.5 to 104.4 ms. Light median fell from 91.0 to 85.7 ms. |
| CPU-specific code generation or full link-time optimization | Differences were within repeat-run spread. |
| Profile-guided optimization | The trained build did not improve the repeat benchmark. |
| Four list workers, higher list-worker priority, bound-heap caching, and larger submission batches | No consistent speed gain. |

The original release benchmark varied by about 1% in the light band and 5% in the heavy band. The mimalloc comparison uses the light and heavy medians separately to reduce bias from unequal time in each stretch.

## RAZDA4A XEN stability and memory tests

- Raising scratch spare from 16 MB to 256 MB improved estimates by about 2% at 4,000 draws and 9% at 7,000 draws in a single comparison. Separate runs at 256 MB and 512 MB lost the graphics device, so the stability cost remains open.
- The 16 MB configuration completed 48.5 minutes of world time without a graphics fault. Ten of 292 sampled windows reached 250 ms and one reached 500 ms.
- The file-backed memory profile produced inconsistent results across two runs. One ended with a graphics fault at 11.7 minutes. A 52-minute repeat finished without a fault but still had a stretch of hitches.
- ETW traces showed title threads blocked on page-ins during some large hitches. Separate long sessions showed a rise in compressed memory. Both findings are relevant to tail latency.
- The constant-buffer experiment only affected about 7% of measured buffers and produced no clear improvement. Disabling texture rechecks did not improve steady frame time.
- Short tests of Wave 15 and lower LOD settings gave no clear frame-time improvement. A separate save-logging run completed about 50 minutes, recorded a successful save, and had five windows at 250 ms or more.
- KLBF Lab with thin lists showed rendering problems in the tested configuration. The initial Vice-Tay and victory-rhi tests lost the graphics device at world entry, so no steady frame-time comparison was available.

See [rendering and save diagnostics](side-findings-20261129.md) for related observations.
