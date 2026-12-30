using System.Globalization;
using GraniteEdgeAI.ModelHardwareCompatibility.Core.Routes.Gguf.Hybrid;

namespace GraniteEdgeAI.MemoryForecast;

/// <summary>The result for one file: a forecast, or the reason why there is none.</summary>
internal sealed record ForecastRow(string File, HybridChatForecast? Forecast, string Problem)
{
    /// <summary>One row for each path. Files with the same name are shown with their path.</summary>
    internal static List<ForecastRow> CreateAll(IReadOnlyList<string> paths, ForecastOptions options)
    {
        HashSet<string> repeated = new(
            paths.GroupBy(Path.GetFileName, StringComparer.OrdinalIgnoreCase)
                .Where(group => group.Count() > 1)
                .Select(group => group.Key!),
            StringComparer.OrdinalIgnoreCase);
        return [.. paths.Select(path => Create(path, Name(path), options))];

        string Name(string path)
        {
            string name = Path.GetFileName(path);
            return Printable(name.Length == 0 || repeated.Contains(name) ? path : name);
        }
    }

    /// <summary>A file name can hold characters that change how a terminal shows a line.</summary>
    private static string Printable(string text) => string.Concat(text.Select(character =>
        char.IsControl(character) || char.GetUnicodeCategory(character) == UnicodeCategory.Format ? '?' : character));

    private static ForecastRow Create(string path, string file, ForecastOptions options)
    {
        if (!HybridModelFile.TryRead(path, options.HeaderOnly, out HybridModelFile? model, out string problem))
        {
            return new ForecastRow(file, null, problem);
        }

        return HybridChatForecaster.TryForecast(
            model.Facts,
            model.Weights,
            options.Settings,
            options.CheckpointLimit,
            options.Chat,
            out HybridChatForecast? forecast,
            out HybridMemoryProblem reason)
            ? new ForecastRow(file, forecast, string.Empty)
            : new ForecastRow(file, null, Explain(reason));
    }

    private static string Explain(HybridMemoryProblem reason) => reason switch
    {
        HybridMemoryProblem.UncheckedModel => "a model size that was not checked",
        HybridMemoryProblem.UncheckedSettings => "settings that were not checked",
        HybridMemoryProblem.ImpossibleChat => "the chat does not fit in the context",
        _ => reason.ToString()
    };
}
