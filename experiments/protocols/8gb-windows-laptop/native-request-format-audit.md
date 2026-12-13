# Native request format and application behaviour

Code review on 13 December 2026 against fork commit
`7efedc436170df6ea77caf59d2f93c9a700dbff7`. This is a tooling audit, not a
model benchmark or a diagnosis established by experiment.

Subsequent local diagnostic review: the same-server plain/user-chat/system-chat/
plain sequence returned empty/nonempty/nonempty/empty responses. The user-only
chat input counted 41 tokens and produced 100, with matching usage and count
evidence. This supports request formatting as an explanation for this question
on this model/runtime. It does not establish all prompt behaviour or complete
app equivalence. User-only chat is selected for formal checks; the diagnostic
remains separate from the planned benchmark records.

## Confirmed code differences

`runtime/GraniteEdgeAI.GgufRuntime.NativeAdapter/AtomicBotInferenceEngine.cs`
counts chat input through `v1/chat/completions/input_tokens` and generates through
`v1/chat/completions`. The engine comment specifies that the count endpoint uses
the same chat template and tokenizer as generation.

`AtomicBotChatRequest.cs` builds structured system/user/history messages. It
uses the app's assistant instruction, streaming, temperature 0.2 and seed 42.
The server applies the model's chat template. `AtomicBotServerArguments.cs`
builds the CPU/context/cache arguments preserved in the live settings capture.

The earlier native Q2/Q3 collector instead uses plain `/completion` requests
and `/tokenize` counts, with temperature 0, no streaming and no chat history.
That is a supported native completion workflow. Its completed answers and
memory observations remain observations of that workflow. They do not establish
equivalence to the app's complete chat path. No historical Q2/Q3 measurements
are relabelled or discarded by this audit.

Plain completion supplies text for continuation; it does not by itself apply
the chat roles and assistant-generation prefix. A response to an unformatted
question is model-dependent. An immediate EOS alone cannot establish whether
formatting, system instructions or a model/runtime issue caused that response.

[IBM's pinned 1B usage example](https://huggingface.co/ibm-granite/granite-4.0-h-1b/blob/d18cca4c121edb87d022116d281ce212c9136f57/README.md)
uses `apply_chat_template` with an assistant-generation prompt. This supports
testing formatted requests; it does not prove the cause of any particular EOS.

## Local diagnosis before formal measurements

Use the same verified 1B weights, pinned engine, 4K context and fixed CPU/cache
arguments. In one owned server session, send the same synthetic question as:

1. Plain completion.
2. User-only structured chat.
3. Structured chat with the app's exact system instruction.
4. Plain completion again, to check whether its initial behaviour repeats.

Keep temperature 0, seed 42, non-streaming, 128 output cap, cache disabled and
normal EOS for all probes. This isolates role/template and system-message
effects without also changing sampling temperature or response transport.
It does not reproduce the app's streaming UI or its temperature 0.2 behaviour.

Use the existing approximately one-second sampler, 512 MiB memory floor,
30-second startup/tokenizer and 120-second request bounds, owned-process
cleanup and idle sleep request. A Restart is not required for this behaviour
diagnostic; it must not be used for startup-time or minimum-RAM comparisons.
Close optional applications and keep AC power connected.

The local diagnostic saves requests, complete synthetic responses, native logs,
samples and a concise result outside the formal campaign evidence paths.
These private response files are for troubleshooting and are not app telemetry.
Review the actual payloads and token counts before deciding the next change:

- Repeated empty plain responses with a nonempty user-chat response support
  request formatting as an explanation on this engine/model.
- A difference only after adding the system instruction identifies another
  request-content factor; do not attribute that to formatting alone.
- Empty formatted responses require further inspection of token/stop settings,
  template rendering and runtime/model compatibility.
- Non-reproduced behaviour remains unresolved; do not label a hypothesis fixed.

After diagnosis, freeze the supported request, source hash and planned manifest.
Prepare existing weights again under the new source-specific preparation file,
then use Windows Restart for formal 018. The 350M check remains gated on that
review. No model download, application rebuild or release is needed for this work.
