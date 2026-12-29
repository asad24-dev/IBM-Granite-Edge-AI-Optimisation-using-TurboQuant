using System.Diagnostics.CodeAnalysis;
using GraniteEdgeAI.ModelHardwareCompatibility.Core.Domain;

namespace GraniteEdgeAI.ModelHardwareCompatibility.Core.Routes.Gguf.Hybrid;

/// <summary>
/// Forecasts how much memory a chat adds, for the models and settings that
/// <see cref="HybridMemoryEstimator"/> accepts. Nothing here is fitted: the rules come
/// from the engine's source. The caller must also leave the smallest step between
/// checkpoints at 256 and the engine's prompt cache off (--cache-ram 0), because that
/// cache keeps whole chats in memory.
/// </summary>
internal static class HybridChatForecaster
{
    /// <summary>The engine's own default for --ctx-checkpoints. Higher limits were not checked.</summary>
    private const int LargestCheckpointLimit = 32;

    /// <param name="facts">Shape of the model.</param>
    /// <param name="weights">Weights of the model.</param>
    /// <param name="settings">Settings of the engine.</param>
    /// <param name="checkpointLimit">Most checkpoints that the engine keeps, from 0 to 32.</param>
    /// <param name="requests">All requests since the engine started, in order. May be empty.</param>
    /// <param name="forecast">The forecast, or null when there is a problem.</param>
    /// <param name="problem">Why there is no forecast.</param>
    internal static bool TryForecast(
        HybridModelFacts facts,
        HybridWeights weights,
        HybridEngineSettings settings,
        int checkpointLimit,
        IReadOnlyList<HybridChatRequest> requests,
        [NotNullWhen(true)] out HybridChatForecast? forecast,
        out HybridMemoryProblem problem)
    {
        ArgumentNullException.ThrowIfNull(requests);

        forecast = null;
        if (!HybridMemoryEstimator.TryEstimate(facts, weights, settings, out HybridMemoryEstimate? loaded, out problem))
        {
            return false;
        }

        if (checkpointLimit is < 0 or > LargestCheckpointLimit)
        {
            problem = HybridMemoryProblem.UncheckedSettings;
            return false;
        }

        // A checkpoint is a copy of the recurrent state. The working space holds a score
        // of two bytes per head, for each new token and each token in the chat.
        ulong checkpoint = loaded.RecurrentState.Bytes;
        ulong work = settings.FlashAttention ? 0 : 2 * (ulong)facts.HeadCount;
        int context = settings.Context.Tokens;

        HybridChatFollower follower = new(settings.MicroBatch, checkpointLimit, checkpoint, work);
        List<HybridChatStep> steps = [];
        foreach (HybridChatRequest request in requests)
        {
            if (!request.IsPossible(context, follower.Held))
            {
                problem = HybridMemoryProblem.ImpossibleChat;
                return false;
            }

            steps.Add(follower.Follow(request));
        }

        ulong mostCheckpoints = (ulong)HybridChatFollower.MostCheckpoints(context, checkpointLimit);
        ulong mostWork = work * (ulong)settings.MicroBatch * (ulong)context;
        forecast = new HybridChatForecast
        {
            Loaded = loaded,
            Steps = steps,
            Growth = ByteCount.FromBytes(follower.LargestGrowth),
            LargestPossibleGrowth = ByteCount.FromBytes((mostCheckpoints * checkpoint) + mostWork),
        };
        return true;
    }
}
