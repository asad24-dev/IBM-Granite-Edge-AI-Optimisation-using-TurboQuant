using System;
using System.Diagnostics;
using System.IO;
using System.Text.Json;
using System.Threading;
using Windows.ApplicationModel;
using Windows.Storage;

namespace GraniteEdgeAI.Features.Measurement;

// Only the separate experiment package can activate this local recorder.
// The marker is read once so a running app cannot silently change sessions.
internal static class ExperimentTelemetry
{
    private const string ExperimentPackage = "GraniteEdgeAI.Asad.Context2048Experiment";
    private static readonly Lazy<Session?> Active = new(ReadSession, true);
    private static readonly object Gate = new();
    private static long sequence;
    private static int promptNumber;
    private static readonly AsyncLocal<int?> CurrentPromptId = new();

    internal static int? ContextTokens => Active.Value?.ContextTokens;

    internal static int NextPrompt() => Interlocked.Increment(ref promptNumber);
    internal static int? CurrentPrompt => CurrentPromptId.Value;

    internal static IDisposable BeginPrompt()
    {
        int? previous = CurrentPromptId.Value;
        int current = NextPrompt();
        CurrentPromptId.Value = current;
        Record("prompt_accepted", prompt: current);
        return new PromptScope(previous);
    }

    private sealed class PromptScope(int? previous) : IDisposable
    {
        public void Dispose() => CurrentPromptId.Value = previous;
    }

    internal static void Record(string eventName, int? prompt = null, int? contextTokens = null, string? outcome = null,
        ulong? availableBytes = null, string? modelSha256 = null, string? backend = null,
        string? keyCache = null, string? valueCache = null, int? inputTokens = null, int? outputTokens = null)
    {
        try
        {
            Session? session = Active.Value;
            if (session is null) return;
            lock (Gate)
            {
                string line = JsonSerializer.Serialize(new
                {
                    schemaVersion = 1,
                    runId = session.RunId,
                    ownerId = session.OwnerId,
                    sequence = ++sequence,
                    utc = DateTimeOffset.UtcNow,
                    monotonicTicks = Stopwatch.GetTimestamp(),
                    monotonicFrequency = Stopwatch.Frequency,
                    processId = Environment.ProcessId,
                    eventName,
                    prompt,
                    contextTokens,
                    outcome,
                    availableBytes,
                    modelSha256,
                    backend,
                    keyCache,
                    valueCache,
                    inputTokens,
                    outputTokens,
                });
                File.AppendAllText(session.EventsPath, line + Environment.NewLine);
            }
        }
        catch (Exception error) when (error is not OutOfMemoryException and not StackOverflowException and not AccessViolationException)
        {
            // Keep a visible diagnostic where possible, without storing user data.
            try
            {
                Session? session = Active.IsValueCreated ? Active.Value : null;
                if (session is not null)
                    File.WriteAllText(session.ErrorPath, "Event logging failed: " + error.GetType().Name);
            }
            catch { }
            try { Trace.TraceError("Experiment event logging failed: {0}", error.GetType().Name); }
            catch { }
        }
    }

    private static Session? ReadSession()
    {
        try
        {
            if (!string.Equals(Package.Current.Id.Name, ExperimentPackage, StringComparison.Ordinal)) return null;
            string directory = Path.Combine(ApplicationData.Current.LocalFolder.Path, "Granite8gbMeasurement");
            string marker = Path.Combine(directory, "active-session.json");
            if (!File.Exists(marker)) return null;
            using JsonDocument json = JsonDocument.Parse(File.ReadAllText(marker));
            JsonElement root = json.RootElement;
            if (root.GetProperty("schemaVersion").GetInt32() != 1) return null;
            string runId = root.GetProperty("runId").GetString() ?? "";
            string owner = root.GetProperty("ownerId").GetString() ?? "";
            int context = root.GetProperty("contextTokens").GetInt32();
            if (runId.Length is < 1 or > 80 || !Guid.TryParseExact(owner, "D", out Guid id)
                || context is not (2048 or 4096)) return null;
            foreach (char ch in runId)
                if (!(char.IsAsciiLetterOrDigit(ch) || ch is '-' or '_')) return null;
            return new Session(runId, id.ToString("D"), context,
                Path.Combine(directory, $"events-{id:D}.jsonl"),
                Path.Combine(directory, $"logging-error-{id:D}.txt"));
        }
        catch (Exception error) when (error is not OutOfMemoryException and not StackOverflowException and not AccessViolationException)
        {
            try { Trace.TraceError("Experiment session could not be loaded: {0}", error.GetType().Name); }
            catch { }
            return null;
        }
    }

    private sealed record Session(string RunId, string OwnerId, int ContextTokens, string EventsPath, string ErrorPath);
}
