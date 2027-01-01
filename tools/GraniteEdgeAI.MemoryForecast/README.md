# Memory forecast

A small command-line tool. It forecasts how much memory the llama.cpp engine needs for
IBM Granite 4.0 hybrid models (H-Micro, H-1B and H-350M). It reads only the start of each
model file. It does not load the model, start the engine or use the network.

```powershell
dotnet run --project tools/GraniteEdgeAI.MemoryForecast -c Release -- MODEL_OR_FOLDER
```

```text
Context 4,096, micro-batch 128, flash attention off, second copy on, at most 32 checkpoints. Sizes in MiB.

File                             Private   In RAM   Needed  Any chat
granite-4.0-h-micro-Q3_K_M.gguf      654    1,994    1,782    +1,213
```

| Column | Meaning |
| --- | --- |
| Private | Memory that belongs to the engine only |
| In RAM | In use just after loading, when no other program needs the memory |
| Needed | Private memory and the weights that are still read |
| This chat | What the chat given with `--chat` adds |
| Any chat | The most that a chat can add |

All values are calculated and need a margin. The rules, their checks and their limits are
in the [estimator library](../../shared/GraniteEdgeAI.ModelHardwareCompatibility.Core/README.md#engine-memory-for-granite-40-hybrid-models-version-2).
They cover one engine build (`519f0c59`) with an F16 cache, on a processor with AVX2 and
without AVX-512. The tool does not check the processor. The engine must also be started as
the app does it: one chat at a time (one slot), `--batch-size 128` and `--cache-ram 0`.
Other values can need much more memory.

## Options

`--help` lists them. The engine settings have the names of the engine's own options, and
their defaults are the settings that the app uses today. `--ctx-checkpoints 1` gives the
forecast for the checkpoint limit that is planned for the app.

- `--chat 38,300:200,50:120` describes a chat in tokens: 38 before the first message, then
  a message of 300 with an answer of 200, then 50 and 120. A message includes the tokens
  that the chat template adds around it, and an answer includes its end token. Add 1 to an
  answer that was cut or cancelled, because the template adds the end token later. The
  tool assumes that nothing else is sent to the engine in between. The app also asks for a
  chat title, so use *Any chat* for the app.
- `--csv NEW_FILE` saves every part of the forecast. It never replaces a file.
- `--header-only` accepts files that were cut after the header. Without it, a file that is
  not complete gets no forecast.

A file, model size or setting outside the supported range gives `Not sure` with the reason.
Not every supported combination was measured, see
[how it was checked](../../shared/GraniteEdgeAI.ModelHardwareCompatibility.Core/README.md#how-it-was-checked).
Files with the same name are shown with their path. The exit code is 0 when every file has a forecast, 1 when one has none and 2 when
the command is wrong or the CSV cannot be saved.

## Results tables

The [saved forecasts](../../experiments/processed-results/8gb-windows-laptop/native-memory-forecast/README.md)
for 11 published files can be made again from the first 4 MB of each file, with one command
per table. The steps are given there.

## Tests

```powershell
dotnet run --project tools/GraniteEdgeAI.MemoryForecast.Tests -c Release
```

They build the headers of four published files from their recorded block lists, so no
model is needed.
