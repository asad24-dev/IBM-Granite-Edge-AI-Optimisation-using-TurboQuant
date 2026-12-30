using System.Text;

namespace GraniteEdgeAI.MemoryForecast;

internal static class ForecastCommand
{
    /// <summary>Every file has a forecast.</summary>
    internal const int Success = 0;

    /// <summary>At least one file has no forecast.</summary>
    internal const int NotSure = 1;

    /// <summary>The command line is wrong, a folder has no model, or the CSV cannot be saved.</summary>
    internal const int WrongUse = 2;

    internal static int Run(IReadOnlyList<string> arguments, TextWriter output, TextWriter error)
    {
        if (arguments.Any(argument => argument is "--help" or "-h"))
        {
            output.WriteLine(ForecastOptions.Usage);
            return Success;
        }

        try
        {
            ForecastOptions options = ForecastOptions.Parse(arguments);
            List<ForecastRow> rows = ForecastRow.CreateAll([.. options.Paths.SelectMany(FindFiles)], options);
            if (options.CsvPath is { } csvPath)
            {
                using StringWriter csv = new();
                ForecastTable.WriteCsv(csv, options, rows);
                SaveNew(csvPath, Encoding.UTF8.GetBytes(csv.ToString()));
            }

            ForecastTable.Write(output, options, rows);
            return rows.TrueForAll(row => row.Forecast is not null) ? Success : NotSure;
        }
        catch (FormatException exception)
        {
            error.WriteLine(exception.Message);
            error.WriteLine();
            error.WriteLine(ForecastOptions.Usage);
            return WrongUse;
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            error.WriteLine(exception.Message);
            return WrongUse;
        }
    }

    /// <summary>Never replaces a file, so an old forecast cannot be lost.</summary>
    private static void SaveNew(string path, byte[] content)
    {
        // Reserving the space first means that a full disk leaves no half file.
        using FileStream file = new(path, new FileStreamOptions
        {
            Mode = FileMode.CreateNew,
            Access = FileAccess.Write,
            PreallocationSize = content.Length,
        });
        file.Write(content);
    }

    /// <summary>A folder stands for the model files directly in it, by name.</summary>
    private static IEnumerable<string> FindFiles(string path)
    {
        if (!Directory.Exists(path))
        {
            return [path];
        }

        string[] files = Directory.GetFiles(path, "*.gguf");
        Array.Sort(files, StringComparer.OrdinalIgnoreCase);
        return files.Length > 0 ? files : throw new FormatException($"There is no GGUF file in {path}.");
    }
}
