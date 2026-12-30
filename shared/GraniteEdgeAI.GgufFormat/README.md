# GGUF header reader

**Status:** implemented and tested. The app does not use it yet.
**Last reviewed:** 2026-12-29

## Purpose

This `net8.0` library reads the start of a GGUF model file: the metadata and the
list of weights with their types and sizes. The memory calculation needs that
list, because the engine makes a second copy of some weight types. The file size
alone does not show how large that copy is.

```text
stream  →  GgufHeaderReader  →  GgufHeader  →  GraniteHybridShape  →  memory calculation
```

It takes a stream. The caller opens the file, so this library has no paths and no
file access. It does not read the weights, start an engine or estimate memory. The
[memory forecast tool](../../tools/GraniteEdgeAI.MemoryForecast/README.md) passes the facts
on to the compatibility library, which must not parse files.

The import screen keeps its own `GgufQuickScanner`. That class is internal to the
WinUI app, returns only the fields shown there and stops before the list of
weights. Extending it would tie the memory calculation to the app.

## Use

```csharp
if (GgufHeaderReader.TryRead(stream, out GgufHeader? header, out GgufHeaderProblem problem)
    && GraniteHybridShape.TryCreate(header, out GraniteHybridShape? shape))
{
    // header.Tensors, header.WeightBytes and shape are known.
}
```

Any other result means "not known". Compare `RequiredFileLength` with the real
file length to find a partly downloaded file. Reading is synchronous, so call it
away from the UI thread. Names in the file are untrusted text.

## Damaged files

Model files are not trusted. The reader:

- uses at most 64 MiB, 100,000 metadata entries and 100,000 weight blocks;
- never reserves a large block of memory from a size written in the file, and
  limits how many numbers it keeps;
- refuses repeated names, sizes that overflow, partial blocks and weights that do
  not follow each other, as the pinned engine does;
- refuses names and kept text that are not valid UTF-8;
- returns a problem for damaged content. Only errors of the stream itself,
  cancellation and a missing stream throw.

## Limits

- GGUF versions 2 and 3, little-endian.
- Ten weight types: F32, F16, Q4_0, Q4_1, Q8_0 and Q2_K to Q6_K. Others are refused,
  including the Q5_0, Q5_1 and BF16 files that IBM also publishes.
- `GraniteHybridShape` accepts Granite 4.0 hybrid models in one file. It refuses
  mixture-of-experts models such as H-Tiny, because the memory calculation has not
  been checked on them.

## Tests

`tests/UnitTests/GraniteEdgeAI.GgufFormat.Tests` builds small files in memory,
including every possible single-byte change of a valid file.

One test compares the reader with the
[Python reader](../../experiments/scripts/8gb-windows-laptop/README.md) on 11
published Granite files. It passed on 29 December 2026, and the calculated file
length was equal to the published size of every file. CI does not have these files.
Without the variable below, this test is skipped. The folder needs the files or
their first 4,000,000 bytes.

```powershell
$env:GRANITE_GGUF_HEADERS = 'PATH_TO_HEADERS'
dotnet run --project tests/UnitTests/GraniteEdgeAI.GgufFormat.Tests -c Release
```
