"""Verify the published E11 evidence without launching the model (Python 3.10+)."""
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CAMPAIGN = "8gb-windows-laptop"


def read(path):
    return json.loads(path.read_bytes())


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest().upper()


def checksums(path):
    return dict(line.split("  ", 1)[::-1] for line in path.read_text().splitlines())


def verify(number):
    manifests = ROOT / "manifests" / CAMPAIGN / "runs"
    path, = manifests.glob(f"*CHAT*{number:03}.run-manifest.json")
    record = read(path)
    folder = ROOT / "raw-results" / CAMPAIGN / record["run_id"]
    hashes = checksums(folder / "SHA256SUMS.txt")
    originals = checksums(folder / "provenance/original-sha256.txt")
    assert len(originals) == record["evidence"]["original_file_count"]
    assert hashes.keys() == originals.keys() | {"provenance/original-sha256.txt"}
    for name, sha in hashes.items():
        assert digest(folder / name) == sha, name
    assert {k for k in originals if originals[k] != hashes[k]} == {
        "environment.json", "Q3-4096/command.json", "Q3-4096/stderr.log",
        "provenance/captured-arguments.json",
    }
    guard = read(folder / "power-guard.json")
    assert guard["released"] and guard["sessionId"] == record["run_id"]
    assert guard["manifestSha256"] == hashes["provenance/planned-run-manifest.json"]
    assert guard["scriptSha256"] == hashes["provenance/runner.ps1"] == record["tool_sha256"]
    assert record["capture_sha256"] == originals["provenance/captured-arguments.json"]
    raw = folder / "Q3-4096"
    summary = read(raw / "summary.json")
    assert summary == record["observations"]
    late = 109 <= number <= 114
    stopped = number == 111
    assert summary["outcome"] == record["status"] == ("stopped-low-memory" if stopped else "completed")
    samples = [json.loads(line) for line in (raw / "samples.jsonl").read_bytes().splitlines()]
    minimum = min(row["availableBytes"] for row in samples)
    assert minimum == summary["minimumSampledAvailableBytes"]
    assert (minimum < 512 * 2**20) == stopped
    if late:
        assert record["protocol_sha256"] == hashes["provenance/protocol.md"]
        assert summary["checkpointLimit"] == record["checkpoint_limit"]
        assert summary["titleAfterTurn"] == record["title_after_turn"] == 4
        assert guard["acLineStatus"] == 1 and not summary["cleanupFailures"]
        if stopped:
            assert samples[-1]["phase"] == "chat_12" and len(summary["turns"]) == 11
            assert (raw / "turn-12-request.json").exists() and not (raw / "turn-12.sse").exists()
        else:
            assert summary["turns"][-2]["inputTokens"] < 3000 <= summary["turns"][-1]["inputTokens"]
    answers, pairs = [], []
    cached = evaluated = milliseconds = 0
    order = list(range(1, len(summary["turns"]) + 1))
    if number >= 33:
        order.insert(4 if late else 1, "title")
    for turn in order:
        title = turn == "title"
        request = read(raw / f"turn-{turn}-request.json")
        result = read(raw / f"turn-{turn}.json")
        # The safety stop precedes the summary's timing aggregation in 111.
        if not stopped:
            metrics = summary["titleMetrics"] if title else summary["metrics"][turn - 1]
        assert result == (summary["title"] if title else summary["turns"][turn - 1])
        sample, = [row for row in samples if row["phase"] == f"after_{turn}"]
        for key in ("privateBytes", "workingSetBytes", "availableBytes"):
            assert result[key] == sample[key]
        events = [json.loads(line[5:]) for line in (raw / f"turn-{turn}.sse").read_bytes().splitlines()
                  if line.startswith(b"data: {")]
        text = "".join(event["choices"][0]["delta"].get("content") or "" for event in events)
        assert text and events[-1]["choices"][0]["finish_reason"] == "stop"
        timing = events[-1]["timings"]
        assert timing["cache_n"] + timing["prompt_n"] == result["inputTokens"]
        if not stopped:
            assert timing["prompt_n"] == metrics["processed"]
            assert abs(timing["prompt_ms"] - metrics["prefillMs"]) < 0.006
        if late:
            assert "cache_prompt" not in request
            if title:
                assert timing["prompt_n"] == (286 if record["checkpoint_limit"] == 1 else 248)
            elif turn == 5:
                assert timing["prompt_n"] == 686
        pairs.append((request, text))
        if title:
            assert len(request["messages"]) == 2 and request["max_tokens"] == 32
            continue
        history = [msg["content"] for msg in request["messages"] if msg["role"] == "assistant"]
        # Only the fixed replay in 031 diverged from its own previous replies.
        assert (history == answers) == (number != 31 or turn < 3)
        answers.append(text)
        if turn > 1:
            cached += timing["cache_n"]
            evaluated += timing["prompt_n"]
            milliseconds += timing["prompt_ms"]
    print(f"{number:03} {cached:6} {evaluated:6} {milliseconds/1000:8.2f} "
          f"{result['privateBytes']/2**20:9.2f}")
    return pairs


if __name__ == "__main__":
    if not __debug__:
        raise RuntimeError("Use Python without -O to run the checks.")
    print("Run Cached   Read  Read(s) Final MiB")
    runs = {n: verify(n) for n in range(28, 36)}
    assert runs[28] == runs[29] == runs[30]
    assert [r for r, _ in runs[31]] == [r for r, _ in runs[28]]
    assert runs[31][:2] == runs[32][:2]
    assert runs[33] == runs[35]
    assert runs[33][:2] == runs[34][:2]
    assert all(runs[n][2 if n >= 33 else 1][0] == runs[28][1][0] for n in runs)
    late_runs = {n: verify(n) for n in range(109, 115)}
    runs_for_comparison = late_runs[109]
    for pairs in late_runs.values():
        assert pairs == runs_for_comparison[:len(pairs)]
