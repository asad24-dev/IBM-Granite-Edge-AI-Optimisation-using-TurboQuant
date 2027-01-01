using GraniteEdgeAI.ModelHardwareCompatibility.Core.Domain;
using GraniteEdgeAI.ModelHardwareCompatibility.Core.Routes.Gguf.Hybrid;
using static GraniteEdgeAI.ModelHardwareCompatibility.Tests.Routes.Gguf.Hybrid.HybridEvidence;

namespace GraniteEdgeAI.ModelHardwareCompatibility.Tests.Routes.Gguf.Hybrid;

[TestClass]
public sealed class HybridChatForecastTests
{
    /// <summary>
    /// Each saved run is followed from its token counts and shared starts only. The log
    /// says what the engine really restored, erased, dropped, saved and read. The later runs
    /// were made after this forecast was written.
    /// </summary>
    [TestMethod]
    [DataRow("requests.csv", "sessions.csv", 80, 161)]
    [DataRow("later-requests.csv", "later-sessions.csv", 38, 139)]
    public void TryForecast_SavedRuns_MatchesTheEngineLogAndMeasuredGrowth(
        string requestFile, string sessionFile, int runs, int count)
    {
        ILookup<string, Dictionary<string, string>> requests =
            LoadRows(requestFile).ToLookup(row => $"{row["run"]} {row["profile"]}");
        Dictionary<string, Dictionary<string, string>> sessions =
            LoadRows(sessionFile).ToDictionary(row => $"{row["run"]} {row["profile"]}");

        foreach (IGrouping<string, Dictionary<string, string>> run in requests)
        {
            Dictionary<string, string> session = sessions[run.Key];
            HybridChatForecast forecast = Forecast(
                [.. run.Select(ReadRequest)],
                SettingsOf(session),
                (int)Number(run.First()["limit"]),
                FileOf(session));

            foreach ((Dictionary<string, string> logged, HybridChatStep step) in run.Zip(forecast.Steps))
            {
                string request = $"run {run.Key} input {logged["input"]}";
                Assert.AreEqual(logged["restored"], $"{step.Restored}", $"{request} restored");
                Assert.AreEqual(logged["erased"], string.Join(' ', step.Erased), $"{request} erased");
                Assert.AreEqual(logged["dropped"], string.Join(' ', step.Dropped), $"{request} dropped");
                Assert.AreEqual(logged["saved"], string.Join(' ', step.Saved), $"{request} saved");

                // The safety stop ended run 111 before the engine logged this for its last request.
                if (logged["run"] != "111" || logged != run.Last())
                {
                    Assert.AreEqual(logged["read"], $"{step.Read}", $"{request} read");
                }
            }

            Assert.AreEqual(Number(session["growth_measured"]), Mib(forecast.Growth), 5, run.Key);
            Assert.IsLessThanOrEqualTo(forecast.LargestPossibleGrowth.Bytes, forecast.Growth.Bytes, run.Key);
        }

        Assert.HasCount(runs, requests);
        Assert.AreEqual(count, requests.Sum(run => run.Count()));
    }

    [TestMethod]
    [DataRow("requests.csv", 47)]
    [DataRow("later-requests.csv", 65)]
    public void Next_ContinuedSavedChats_GivesTheLoggedRequest(string requestFile, int count)
    {
        int continued = 0;
        foreach (var run in LoadRows(requestFile).GroupBy(row => $"{row["run"]} {row["profile"]}"))
        {
            HybridChatRequest[] requests = [.. run.Select(ReadRequest)];
            HybridChatRequest first = requests[0];
            Assert.AreEqual(
                first,
                HybridChatRequest.First(first.BeforeLastMessage, first.Input - first.BeforeLastMessage, first.Answer));

            // In the other requests the chat was changed or interrupted.
            foreach ((HybridChatRequest previous, HybridChatRequest next) in requests.Zip(requests.Skip(1))
                .Where(pair => pair.Second.Shared == pair.First.Held))
            {
                Assert.AreEqual(next, previous.Next(next.Input - next.BeforeLastMessage, next.Answer), run.Key);
                continued++;
            }
        }

        Assert.AreEqual(count, continued);
    }

    [TestMethod]
    public void Next_AnswerCutAtTheLimit_StartsAfterTheAddedEndToken()
    {
        // The engine holds 149 + 127 tokens of a cut answer of 128. Its last token, the
        // end token that the template adds and a new line come before the next message.
        HybridChatRequest next = HybridChatRequest.First(38, 111, 128 + 1).Next(20, 5);

        Assert.AreEqual(149 + 127 + 3, next.BeforeLastMessage);
        Assert.AreEqual(next.BeforeLastMessage + 20, next.Input);
    }

    [TestMethod]
    public void Follow_LongInput_SavesAtTheMessageAndNearTheEnd()
    {
        // The second position is a batch, or 4 + micro-batch when that is less, before the end.
        CollectionAssert.AreEqual(new[] { 38, 3_148 }, Saved(new HybridChatRequest(3_276, 38, 0, 1)));
        CollectionAssert.AreEqual(
            new[] { 38, 3_208 }, Saved(new HybridChatRequest(3_276, 38, 0, 1), Settings(microBatch: 64)));

        // Without a known message, only the positions near the end are left.
        CollectionAssert.AreEqual(new[] { 3_148 }, Saved(new HybridChatRequest(3_276, 0, 0, 1)));
    }

    [TestMethod]
    [DataRow(356, 1)]
    [DataRow(357, 2)]
    public void Follow_NextMessage_NeedsMoreThan256NewTokens(int beforeLastMessage, int checkpoints)
    {
        HybridChatForecast forecast = Forecast(
            [new(103, 100, 0, 200), new(beforeLastMessage + 3, beforeLastMessage, 302, 1)]);

        Assert.AreEqual(checkpoints, forecast.Steps.Sum(step => step.Saved.Count));
    }

    [TestMethod]
    public void Follow_ContinuedChat_ReadsOnlyTheNewTokens()
    {
        HybridChatStep step = Forecast([new(100, 38, 0, 101), new(230, 202, 200, 1)]).Steps[1];

        Assert.AreEqual(30, step.Read);
        Assert.IsNull(step.Restored);
        Assert.IsEmpty(step.Erased);
    }

    [TestMethod]
    public void Follow_ChangedChat_GoesBackToTheLastMatchingCheckpoint()
    {
        HybridChatRequest first = new(3_000, 500, 0, 10);
        HybridChatStep changed = Forecast([first, new(3_000, 600, 700, 1)]).Steps[1];
        Assert.AreEqual(500, changed.Restored);
        Assert.AreEqual(2_500, changed.Read);
        CollectionAssert.AreEqual(new[] { 2_872 }, changed.Erased.ToArray());

        // A checkpoint still matches when the chat changes right after it.
        Assert.AreEqual(500, Forecast([first, new(3_000, 500, 500, 1)]).Steps[1].Restored);

        // Nothing matches before token 500, so the engine starts again.
        HybridChatStep restarted = Forecast([first, new(3_000, 400, 499, 1)]).Steps[1];
        Assert.IsNull(restarted.Restored);
        Assert.AreEqual(3_000, restarted.Read);
        CollectionAssert.AreEqual(new[] { 500, 2_872 }, restarted.Erased.ToArray());
    }

    [TestMethod]
    public void Follow_SameInputAgain_StillReadsFromACheckpoint()
    {
        HybridChatRequest request = new(3_000, 500, 0, 10);
        HybridChatStep step = Forecast([request, request with { Shared = 3_000 }]).Steps[1];

        Assert.AreEqual(2_872, step.Restored);
        Assert.AreEqual(128, step.Read);
        Assert.IsEmpty(step.Saved);

        // The checkpoint at 500 would leave nothing to read, so the engine starts again.
        HybridChatStep shorter = Forecast([request, new(500, 0, 500, 1)]).Steps[1];
        Assert.IsNull(shorter.Restored);
        Assert.AreEqual(500, shorter.Read);
    }

    [TestMethod]
    public void Follow_CheckpointAfterOneToken_IsKeptWhenTheChatRestarts()
    {
        // The engine erases a checkpoint when the token before it is past the new start.
        // That token is number 0 here, so this one stays and blocks the next.
        HybridChatStep step = Forecast([new(2, 1, 0, 1), new(261, 0, 0, 1)]).Steps[1];

        Assert.IsEmpty(step.Erased);
        Assert.IsEmpty(step.Saved);
    }

    [TestMethod]
    public void TryForecast_ShorterChatAfterwards_KeepsThePeak()
    {
        HybridChatRequest longChat = new(3_000, 500, 0, 10);

        Assert.AreEqual(Forecast([longChat]).Growth, Forecast([longChat, new(100, 38, 0, 1)]).Growth);
    }

    [TestMethod]
    public void TryForecast_CheckpointLimit_KeepsTheNewest()
    {
        HybridChatRequest[] chat = [new(3_276, 38, 0, 1)];
        HybridChatForecast one = Forecast(chat, limit: 1);
        HybridChatForecast none = Forecast(chat, limit: 0);

        CollectionAssert.AreEqual(new[] { 38 }, one.Steps[0].Dropped.ToArray());
        CollectionAssert.AreEqual(new[] { 38, 3_148 }, one.Steps[0].Saved.ToArray());
        Assert.IsEmpty(none.Steps[0].Saved);
        Assert.AreEqual(one.Loaded.RecurrentState, one.Growth.Subtract(none.Growth));

        // With room for two, the oldest goes first each time.
        HybridChatForecast two = Forecast(
            [chat[0] with { Input = 1_000 }, new(1_300, 1_290, 1_000, 1), new(1_600, 1_590, 1_300, 1)], limit: 2);
        CollectionAssert.AreEqual(new[] { 38, 872 }, two.Steps.SelectMany(step => step.Dropped).ToArray());

        // 32 heads, 128 new tokens and 3,276 tokens rounded up to 3,328, two bytes each.
        Assert.AreEqual(26, Mib(none.Growth), 0);
    }

    [TestMethod]
    public void TryForecast_WithoutCheckpoints_ReadsWholeBatches()
    {
        // The engine then stops only before the last message, so it reads the last 64
        // tokens and the 128 before them at once. With checkpoints it stops in between.
        HybridChatRequest[] chat = [new(40, 0, 0, 3_757), new(3_988, 3_924, 3_796, 1)];

        Assert.AreEqual(32, Mib(Forecast(chat, limit: 0).Growth), 0);
        Assert.AreEqual(100UL * 256 * 64, Forecast([new(100, 0, 0, 1)], limit: 0).Growth.Bytes);
        Assert.AreEqual(128UL * 256 * 64, Forecast([new(256, 0, 0, 1)], limit: 0).Growth.Bytes);
    }

    [TestMethod]
    public void TryForecast_FlashAttention_LeavesOnlyTheCheckpoints()
    {
        HybridChatForecast forecast = Forecast([new(3_276, 38, 0, 1)], Settings(flash: true));

        Assert.AreEqual(2 * forecast.Loaded.RecurrentState.Bytes, forecast.Growth.Bytes);
        Assert.AreEqual(16 * forecast.Loaded.RecurrentState.Bytes, forecast.LargestPossibleGrowth.Bytes);
    }

    [TestMethod]
    [DataRow(2_048, 128, 32, 8)]
    [DataRow(4_096, 128, 32, 16)]
    [DataRow(4_096, 64, 32, 16)]
    [DataRow(8_192, 128, 32, 32)]
    [DataRow(4_096, 128, 4, 4)]
    [DataRow(4_096, 128, 0, 0)]
    public void TryForecast_NoRequests_GivesTheLargestPossibleGrowth(
        int context, int microBatch, int limit, int checkpoints)
    {
        HybridChatForecast forecast = Forecast([], Settings(context, microBatch), limit);

        ulong work = 2UL * 32 * (ulong)microBatch * (ulong)context;
        Assert.AreEqual(ByteCount.Zero, forecast.Growth);
        Assert.AreEqual(
            ((ulong)checkpoints * forecast.Loaded.RecurrentState.Bytes) + work, forecast.LargestPossibleGrowth.Bytes);
    }

    [TestMethod]
    public void TryForecast_MessagesEvery257Tokens_ReachesTheLargestPossibleGrowth()
    {
        List<HybridChatRequest> chat = [];
        for (int before = 1; before < 4_095; before += 257)
        {
            chat.Add(new(before + 1, before, chat.Count == 0 ? 0 : before, 257));
        }

        HybridChatForecast forecast = Forecast([.. chat[..^1], chat[^1] with { Answer = 1 }], Settings(flash: true));

        Assert.AreEqual(forecast.LargestPossibleGrowth, forecast.Growth);
    }

    [TestMethod]
    public void TryForecast_AnyChat_StaysWithinTheLargestPossibleGrowth()
    {
        Random random = new(4);
        for (int chat = 0; chat < 2_000; chat++)
        {
            int context = 256 * random.Next(8, 33);
            List<HybridChatRequest> requests = [];
            long held = 0;
            for (int count = random.Next(1, 30); count > 0; count--)
            {
                int input = random.Next(2, context);
                requests.Add(new(
                    input,
                    random.Next(0, input),
                    random.Next(0, (int)Math.Min(input, held) + 1),
                    random.Next(1, context - input + 1)));
                held = requests[^1].Held;
            }

            HybridEngineSettings settings = Settings(context, random.Next(2) == 0 ? 64 : 128, random.Next(2) == 0);
            HybridChatForecast forecast = Forecast(requests, settings, random.Next(0, 33));
            Assert.IsLessThanOrEqualTo(forecast.LargestPossibleGrowth.Bytes, forecast.Growth.Bytes, $"chat {chat}");
        }
    }

    [TestMethod]
    public void TryForecast_ImpossibleRequests_AreRefused()
    {
        HybridChatRequest first = new(100, 38, 0, 10);
        HybridChatRequest[][] chats =
        [
            [first with { Input = 1, BeforeLastMessage = 0 }],
            [first with { Input = 4_096, Answer = 1 }],
            [first with { Answer = 0 }],
            [first with { Answer = 3_997 }],
            [first with { Answer = int.MaxValue }],
            [first with { BeforeLastMessage = -1 }],
            [first with { BeforeLastMessage = 100 }],
            [first with { Shared = 1 }],
            [first, first with { Shared = -1 }],
            [first, first with { Input = 200, Shared = 110 }],
            [first with { Answer = 50 }, first with { Shared = 101 }],
        ];

        foreach (HybridChatRequest[] chat in chats)
        {
            AssertRefused(HybridMemoryProblem.ImpossibleChat, chat);
        }

        // The longest answer and the most shared tokens that are still possible.
        Forecast([first with { Answer = 3_996 }]);
        Forecast([first, first with { Input = 200, Shared = 109 }]);
    }

    [TestMethod]
    public void TryForecast_UncheckedSettings_AreRefused()
    {
        AssertRefused(HybridMemoryProblem.UncheckedSettings, [], limit: -1);
        AssertRefused(HybridMemoryProblem.UncheckedSettings, [], limit: 33);
        AssertRefused(HybridMemoryProblem.UncheckedSettings, [], settings: Settings(1_024));
        AssertRefused(
            HybridMemoryProblem.UncheckedPlatform, [], settings: Settings() with { Platform = HybridPlatform.Unspecified });
    }

    private static HybridChatRequest ReadRequest(Dictionary<string, string> row) => new(
        (int)Number(row["input"]), (int)Number(row["before"]), (int)Number(row["shared"]), (int)Number(row["answer"]));

    private static int[] Saved(HybridChatRequest request, HybridEngineSettings? settings = null) =>
        [.. Forecast([request], settings).Steps[0].Saved];

    private static HybridChatForecast Forecast(
        IReadOnlyList<HybridChatRequest> requests,
        HybridEngineSettings? settings = null,
        int limit = 32,
        string fileName = MicroQ3)
    {
        Assert.IsTrue(
            HybridChatForecaster.TryForecast(
                Facts(fileName),
                Weights(fileName),
                settings ?? Settings(),
                limit,
                requests,
                out HybridChatForecast? forecast,
                out HybridMemoryProblem problem),
            $"{problem}");
        return forecast;
    }

    private static void AssertRefused(
        HybridMemoryProblem expected,
        IReadOnlyList<HybridChatRequest> requests,
        HybridEngineSettings? settings = null,
        int limit = 32)
    {
        Assert.IsFalse(HybridChatForecaster.TryForecast(
            Facts(MicroQ3),
            Weights(MicroQ3),
            settings ?? Settings(),
            limit,
            requests,
            out HybridChatForecast? forecast,
            out HybridMemoryProblem problem));
        Assert.IsNull(forecast);
        Assert.AreEqual(expected, problem);
    }
}
