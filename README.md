# VIctory performance experiments

Windows benchmarking scripts, launcher profiles, and experimental patches from tests of VIctory-family Xbox compatibility layers. The tests look at frame time, rendering stability, and memory pressure across several forks and configurations.

## Start here

- [Benchmark results](perf/results.md) summarizes the configurations, measurements, and outcomes. Compare runs with similar draw counts and cache state. The reported medians and p95 values are based on log windows.
- [Side findings](perf/side-findings-20261129.md) covers render settings, tree flicker, and save behavior.
- [perf/](perf/) contains PowerShell log parsers, benchmark helpers, and Event Tracing for Windows (ETW) tools. [patches/](patches/) contains experimental changes for specific upstream revisions.
- The top-level Windows batch launchers record the configurations used for particular runs.

## Analyze a log

From the repository root in PowerShell, pass an existing VIctory log to the parser.

```powershell
& .\perf\Parse-VictoryLog.ps1 -Path 'C:\path\to\victory.log' -Markdown
```

For a launcher run, build the corresponding VIctory fork separately using its upstream instructions. Check the launcher's comments for its expected build and directory layout. Most profiles expect builds in a sibling `work` directory. Set `CAN_X20_GAME_DIR` in the terminal that launches the script to the directory containing your own game executable.

```powershell
$env:CAN_X20_GAME_DIR = 'C:\path\to\game'
```

Some experimental launchers temporarily replace a runtime executable or copy save data. Review the launcher and use a separate test build and a backed-up save before running it.

Use your own runtime build, game files, and logs for new tests.
