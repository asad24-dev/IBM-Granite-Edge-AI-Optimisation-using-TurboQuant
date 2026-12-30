using System.Globalization;
using GraniteEdgeAI.ModelHardwareCompatibility.Core.Domain;
using GraniteEdgeAI.ModelHardwareCompatibility.Core.Routes.Gguf.Hybrid;

namespace GraniteEdgeAI.MemoryForecast;

/// <summary>Writes the forecasts as a table for people and as CSV with every part.</summary>
internal static class ForecastTable
{
    private const string CsvHeader =
        "file,context,ubatch,flash,repack,checkpoint_limit,weights,second_copy,attention_cache,recurrent_state,"
        + "compute,output,bookkeeping,other_private,other_in_ram,private_after_load,ram_after_load,"
        + "needed_after_load,chat,chat_growth,largest_growth,problem";

    internal static void Write(TextWriter output, ForecastOptions options, IReadOnlyList<ForecastRow> rows)
    {
        string flash = options.FlashAttention ? "on" : "off";
        string copy = options.SecondCopy ? "on" : "off";
        output.WriteLine(Invariant(
            $"Context {options.Context:N0}, micro-batch {options.MicroBatch}, flash attention {flash}, second copy {copy}, at most {options.CheckpointLimit} checkpoints. Sizes in MiB."));
        output.WriteLine();

        int width = rows.Max(row => row.File.Length);
        bool chat = options.Chat.Count > 0;
        string chatTitle = chat ? $"{"This chat",11}" : string.Empty;
        output.WriteLine($"{"File".PadRight(width)}{"Private",9}{"In RAM",9}{"Needed",9}{chatTitle}{"Any chat",10}");
        foreach (ForecastRow row in rows)
        {
            output.Write(row.File.PadRight(width));
            if (row.Forecast is not { } forecast)
            {
                output.WriteLine($"  Not sure: {row.Problem}");
                continue;
            }

            HybridMemoryEstimate loaded = forecast.Loaded;
            string growth = chat ? Invariant($"{"+" + Whole(forecast.Growth),11}") : string.Empty;
            output.WriteLine(Invariant(
                $"{Whole(loaded.PrivateMemory),9}{Whole(loaded.RamAfterLoading),9}{Whole(loaded.NeededMemory),9}{growth}{"+" + Whole(forecast.LargestPossibleGrowth),10}"));
        }

        output.WriteLine();
        output.WriteLine("Private: memory of the engine only. In RAM: in use after loading, on a quiet computer.");
        output.WriteLine("Needed: private memory and the weights that are still read. All before the first message.");
        output.WriteLine("Any chat: the most that a chat can add. The chat columns come on top of the others.");
        output.WriteLine("All values are calculated and need a margin.");
    }

    internal static void WriteCsv(TextWriter output, ForecastOptions options, IReadOnlyList<ForecastRow> rows)
    {
        output.Write(CsvHeader + "\n");
        foreach (ForecastRow row in rows)
        {
            output.Write(string.Join(',', Fields(options, row)) + "\n");
        }
    }

    private static IEnumerable<string> Fields(ForecastOptions options, ForecastRow row)
    {
        yield return Quote(row.File);
        yield return Invariant($"{options.Context}");
        yield return Invariant($"{options.MicroBatch}");
        yield return options.FlashAttention.ToString();
        yield return options.SecondCopy.ToString();
        yield return Invariant($"{options.CheckpointLimit}");

        HybridMemoryEstimate? loaded = row.Forecast?.Loaded;
        ByteCount?[] sizes =
        [
            loaded?.Weights,
            loaded?.SecondCopy,
            loaded?.AttentionCache,
            loaded?.RecurrentState,
            loaded?.ComputeBuffer,
            loaded?.OutputBuffer,
            loaded?.Bookkeeping,
            loaded?.OtherPrivate,
            loaded?.OtherInRam,
            loaded?.PrivateMemory,
            loaded?.RamAfterLoading,
            loaded?.NeededMemory,
        ];
        foreach (ByteCount? size in sizes)
        {
            yield return Exact(size);
        }

        yield return Quote(options.ChatText);
        yield return Exact(options.Chat.Count > 0 ? row.Forecast?.Growth : null);
        yield return Exact(row.Forecast?.LargestPossibleGrowth);
        yield return Quote(row.Problem);
    }

    private static string Whole(ByteCount size) => Invariant($"{Mebibytes(size):N0}");

    private static string Exact(ByteCount? size) =>
        size is { } known ? Invariant($"{Mebibytes(known):F2}") : string.Empty;

    private static decimal Mebibytes(ByteCount size) => (decimal)size.Bytes / (1024 * 1024);

    private static string Quote(string text)
    {
        // A spreadsheet would run a name that starts like a formula.
        string safe = text.Length > 0 && "=+-@".Contains(text[0]) ? "'" + text : text;
        return safe.AsSpan().ContainsAny(",\"\r\n")
            ? $"\"{safe.Replace("\"", "\"\"", StringComparison.Ordinal)}\""
            : safe;
    }

    private static string Invariant(FormattableString text) => text.ToString(CultureInfo.InvariantCulture);
}
