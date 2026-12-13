# Smaller-model tooling preparation

13 December 2026. These checks prepare Step 3; they are not model observations.

- `NativeSmallModelCheck.Tests.ps1` passes: syntax, official immutable source
  identities, exact configuration hashes, independent KV/recurrent arithmetic,
  prospective manifest/source identity, inconsistent dimensions, file size/hash
  rejection and continued cleanup after injected disposal failures.
- `Invoke-NativeSmallModelCheck.ps1 -Action Validate` passes on the target
  laptop: the staged CPU runtime closure, captured argument identity and pinned
  helper sources match. The Windows idle sleep request is acquired/released.
  No models are loaded and no run record is created by this action.
- The checker is added to the model-free CI suite list using isolated child
  PowerShell processes. Preparation work is separate from PR #14.

At the initial preparation stage, not yet exercised: actual 1B/350M GGUF loading, tokenizer/short-request behaviour,
actual buffer reports and target-device runtime cleanup with either candidate.
Those are the purpose of planned checks 018 and 019. The model files have not
been downloaded during tooling preparation. No inference, app rebuild,
installation, release or admission-policy change was performed.

Subsequently, formal checks 018 and 019 completed and were reviewed. Both
matched the predicted KV/base recurrent components and completed a nonempty
chat request. Their manifests and raw folders contain the observed evidence.
Chat request/count/response contract tests also pass, including malformed
counts, empty responses and unsupported finish reasons. Full-app, quality and
repeatability evaluation remain outside these checks.
