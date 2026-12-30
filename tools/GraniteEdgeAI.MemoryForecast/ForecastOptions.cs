using System.Globalization;
using GraniteEdgeAI.ModelHardwareCompatibility.Core.Domain;
using GraniteEdgeAI.ModelHardwareCompatibility.Core.Routes.Gguf;
using GraniteEdgeAI.ModelHardwareCompatibility.Core.Routes.Gguf.Hybrid;

namespace GraniteEdgeAI.MemoryForecast;

/// <summary>The command line. Engine settings have the names of the engine's own options.</summary>
internal sealed record ForecastOptions
{
    internal const string Usage = """
        Forecasts the memory of the llama.cpp engine for Granite 4.0 hybrid models.
        It reads only the start of each file and does not start the engine.

        MemoryForecast MODEL_OR_FOLDER... [options]

          --ctx-size N            context in tokens (4096)
          --ubatch-size N         micro-batch, 64 or 128 (128)
          --flash-attn on|off     flash attention (off)
          --no-repack             no second copy of the weights
          --ctx-checkpoints N     most checkpoints kept, 0 to 32 (32)
          --chat SYSTEM,MESSAGE:ANSWER[,MESSAGE:ANSWER...]
                                  lengths of a known chat in tokens
          --header-only           accept files that were cut after the header
          --csv NEW_FILE          also save every part of the forecast
          --help                  show this text

        The forecast is for one chat at a time, --batch-size 128 and --cache-ram 0, on a
        processor with AVX2 and without AVX-512. The tool does not check the processor.
        """;

    /// <summary>Each turn takes at least 3 tokens, so more do not fit in 8,192 tokens.</summary>
    private const int MostTurns = 3_000;

    /// <summary>Far above any supported value, but small enough for the sums of a chat.</summary>
    private const int LargestNumber = 100_000;

    internal List<string> Paths { get; } = [];

    internal int Context { get; private set; } = 4_096;

    internal int MicroBatch { get; private set; } = 128;

    internal bool FlashAttention { get; private set; }

    internal bool SecondCopy { get; private set; } = true;

    internal int CheckpointLimit { get; private set; } = 32;

    internal IReadOnlyList<HybridChatRequest> Chat { get; private set; } = [];

    /// <summary>The chat as it was given, or an empty text.</summary>
    internal string ChatText { get; private set; } = string.Empty;

    internal bool HeaderOnly { get; private set; }

    internal string? CsvPath { get; private set; }

    internal HybridEngineSettings Settings => new()
    {
        Platform = HybridPlatform.AtomicBot519f0c59Avx2,
        Context = ContextTokenCount.FromTokens(Context),
        MicroBatch = MicroBatch,
        KvCache = GgufKvCacheFormat.F16,
        FlashAttention = FlashAttention,
        SecondCopy = SecondCopy,
    };

    /// <exception cref="FormatException">An option is unknown, incomplete or not valid.</exception>
    internal static ForecastOptions Parse(IReadOnlyList<string> arguments)
    {
        ForecastOptions options = new();
        for (int index = 0; index < arguments.Count; index++)
        {
            string name = arguments[index];
            switch (name)
            {
                case "--ctx-size":
                    options.Context = Number(Value());
                    break;
                case "--ubatch-size":
                    options.MicroBatch = Number(Value());
                    break;
                case "--flash-attn":
                    options.FlashAttention = Value() switch
                    {
                        "on" => true,
                        "off" => false,
                        _ => throw new FormatException("--flash-attn must be on or off.")
                    };
                    break;
                case "--no-repack":
                    options.SecondCopy = false;
                    break;
                case "--ctx-checkpoints":
                    options.CheckpointLimit = Number(Value(), smallest: 0);
                    break;
                case "--chat":
                    options.ChatText = Value();
                    options.Chat = ReadChat(options.ChatText);
                    break;
                case "--header-only":
                    options.HeaderOnly = true;
                    break;
                case "--csv":
                    options.CsvPath = Value();
                    break;
                default:
                    if (name.StartsWith('-'))
                    {
                        throw new FormatException($"{name} is not an option.");
                    }

                    options.Paths.Add(!string.IsNullOrWhiteSpace(name)
                        ? name
                        : throw new FormatException("A path is empty."));
                    break;
            }

            string Value() => ++index < arguments.Count
                && !string.IsNullOrWhiteSpace(arguments[index])
                && !arguments[index].StartsWith("--", StringComparison.Ordinal)
                ? arguments[index]
                : throw new FormatException($"{name} needs a value.");
        }

        return options.Paths.Count > 0 ? options : throw new FormatException("Name at least one model file or folder.");
    }

    private static List<HybridChatRequest> ReadChat(string text)
    {
        string[] parts = text.Split(',');
        if (parts.Length < 2)
        {
            throw new FormatException("--chat needs the system length and at least one MESSAGE:ANSWER.");
        }

        if (parts.Length - 1 > MostTurns)
        {
            throw new FormatException($"--chat has more than {MostTurns} messages.");
        }

        List<HybridChatRequest> chat = [];
        foreach (string turn in parts.Skip(1))
        {
            string[] lengths = turn.Split(':');
            if (lengths.Length != 2)
            {
                throw new FormatException($"\"{turn}\" in --chat is not MESSAGE:ANSWER.");
            }

            int message = Number(lengths[0]);
            int answer = Number(lengths[1]);
            chat.Add(chat.Count == 0
                ? HybridChatRequest.First(Number(parts[0], smallest: 0), message, answer)
                : chat[^1].Next(message, answer));
        }

        return chat[0].Input > 1
            ? chat
            : throw new FormatException("The first input in --chat needs at least 2 tokens.");
    }

    private static int Number(string text, int smallest = 1) =>
        int.TryParse(text, NumberStyles.None, CultureInfo.InvariantCulture, out int number)
        && number >= smallest
        && number <= LargestNumber
            ? number
            : throw new FormatException($"\"{text}\" is not a whole number from {smallest} to {LargestNumber}.");
}
