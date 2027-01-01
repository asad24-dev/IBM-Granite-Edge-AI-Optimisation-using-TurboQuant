"""Check the archived E6 evidence and reproduce the comparison without inference."""
import hashlib
import json
from pathlib import Path

EXPERIMENTS = Path(__file__).resolve().parents[2]
CAMPAIGN = "8gb-windows-laptop"
MIB = 1024 ** 2


def read(path):
    return json.loads(path.read_bytes())


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest().upper()


def checksums(path):
    return dict(line.split("  ", 1)[::-1] for line in path.read_text().splitlines())


def verify(number):
    manifests = EXPERIMENTS / "manifests" / CAMPAIGN / "runs"
    manifest, = manifests.glob(f"NATIVE-8GB-E6-*-{number}.run-manifest.json")
    record = read(manifest)
    folder = EXPERIMENTS / "raw-results" / CAMPAIGN / record["run_id"]
    raw = folder / record["profile"]
    hashes = checksums(folder / "SHA256SUMS.txt")
    originals = checksums(folder / "provenance/original-sha256.txt")
    assert len(originals) == record["evidence"]["original_file_count"]
    assert hashes.keys() == originals.keys() | {"provenance/original-sha256.txt"}
    for name, expected in hashes.items():
        assert digest(folder / name) == expected, name
    for name in ("stdout.log", "stderr.log"):
        assert f"{record['profile']}/{name}" in hashes
    guard = read(folder / "power-guard.json")
    assert guard["released"] and guard["acLineStatus"] == 1
    assert guard["manifestSha256"] == hashes["provenance/planned-run-manifest.json"]
    assert guard["scriptSha256"] == hashes["provenance/runner.ps1"] == record["tool_sha256"]
    assert record["protocol_sha256"] == hashes["provenance/protocol.md"]
    assert record["predictions_sha256"] == hashes["provenance/memory-predictions.md"]
    assert record["catalog_sha256"] == hashes["provenance/memory-tool-files.json"]
    assert record["capture_sha256"] == originals["provenance/captured-arguments.json"]
    plan = read(folder / "provenance/planned-run-manifest.json")
    assert plan["status"] == "planned-not-run"
    assert all(record[k] == v for k, v in plan.items() if k != "status")
    assert read(folder / "provenance/prepared-model.json")["modelSha256"] == plan["model_sha256"]
    summary = read(raw / "summary.json")
    assert summary == record["observations"]
    assert summary["outcome"] == record["status"] == "completed"
    assert summary["e6Result"] == read(folder / "session-end.json")["e6Result"] == "finished"
    assert summary["threadSettingsVerified"] and not summary["cleanupFailures"]
    assert digest(raw / "request.json") == plan["source_request_sha256"]
    request = read(raw / "request.json")
    assert request["seed"] == 42 and request["max_tokens"] == 128 and not request["cache_prompt"]
    stream = (raw / "response.sse").read_bytes().splitlines()
    assert b"data: [DONE]" in stream
    events = [json.loads(line[6:]) for line in stream if line.startswith(b"data: {")]
    assert events[-1]["timings"] == summary["timings"]
    assert events[-1]["choices"][0]["finish_reason"] == summary["finish"]
    assert summary["inputTokens"] == 3276 and summary["responseNonempty"]
    assert summary["predictedTokens"] == summary["timings"]["predicted_n"] <= 128
    assert "context checkpoints enabled, max = 1," in (raw / "stderr.log").read_text()
    samples = [json.loads(line) for line in (raw / "samples.jsonl").read_bytes().splitlines()]
    start = samples[0]["availableBytes"]
    minimum = min(row["availableBytes"] for row in samples)
    assert minimum == summary["minimumSampledAvailableBytes"] >= 512 * MIB
    prelaunch = read(raw / "prelaunch.json")
    assert start == summary["availableBeforeBytes"] == prelaunch["availableBeforeBytes"]
    verdict = "Tight"
    if start >= plan["fits_from_mib"] * MIB:
        verdict = "Fits"
    elif start < plan["does_not_fit_below_mib"] * MIB:
        verdict = "Does not fit"
    assert verdict == prelaunch["prediction"] == summary["fitForecast"]
    private = summary["afterLoadPrivateBytes"]
    working = summary["afterLoadWorkingSetBytes"]
    assert any(row.get("privateBytes") == private and row.get("workingSetBytes") == working
               for row in samples if row["phase"] == "load")
    peak = max(row.get("privateBytes", 0) for row in samples)
    measured = [private / MIB, working / MIB, (peak - private) / MIB]
    keys = ("private_after_load_mib", "working_set_after_load_mib", "growth_mib")
    errors = [v - plan["forecast"][k] for k, v in zip(keys, measured)]
    assert all(abs(v) <= limit for v, limit in zip(errors, (25, 50, 25)))
    print(f"{number} {verdict:13} {start/MIB:8.2f} {minimum/MIB:8.2f}",
          *(f"{v:+6.2f}" for v in errors))
    return guard["lastBootUtc"], verdict


if __name__ == "__main__":
    if not __debug__:
        raise RuntimeError("Run without -O so all checks execute.")
    print("Run Forecast        Start  Minimum   Private  Working  Growth (errors in MiB)")
    results = [verify(n) for n in range(123, 130)]
    assert len({boot for boot, _ in results}) == 7
    assert [verdict for _, verdict in results] == ["Fits"] * 5 + ["Does not fit", "Tight"]
