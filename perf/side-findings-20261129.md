# Rendering and save diagnostics

## Resolution and draw count

The tested Series S configuration rendered at 1280×720 and upscaled to 1920×1080 with FidelityFX. Output resolution and internal render scale are separate controls. A test raising the FidelityFX scale to 0.75 crashed at startup. A short comparison with lower LOD and grass settings found no clear change in draw counts at the opening scene.

## Tree flicker

The runtime’s descriptor log counts raw views whose starting offsets are misaligned, including the subset returned as null views. Null views are a plausible cause of flickering geometry. The logs establish that null views occur. Connecting a particular null view to an object requires a rendering capture or an isolated test.

## Save behavior

Save diagnostics distinguish opening a save provider, reading or listing containers, creating an update, and submitting an update. A successful provider open or read establishes access to existing data. A successful update submission provides evidence that a save was written. The save-logging replay described in [the benchmark results](results.md) recorded a successful save.
