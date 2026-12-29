# Chat requests logged by the engine

29 December 2026. `requests.csv` lists every chat request in the 80 saved native
sessions that log token counts (runs 004-084). It is taken from the saved engine logs.
No new inference. It holds token counts only and no message text. The other sessions
only loaded a model.

The [chat forecast](../../../../shared/GraniteEdgeAI.ModelHardwareCompatibility.Core/README.md#growth-during-a-chat)
is tested against it. The forecast gets the first group of columns. It must give the
second group, as the engine logged it.

| Column | Meaning |
| --- | --- |
| `run`, `profile`, `ubatch`, `flash` | As in the [session table](../native-memory-formula-check/README.md) |
| `limit` | Most checkpoints kept, 0 when they are turned off |
| `before` | Tokens before the last user message, 0 when the engine did not know |
| `input` | Tokens in the whole input |
| `shared` | Tokens at the start that match what the engine still held, worked out from the similarity that it logs |
| `answer` | Tokens in the answer |

| Column | Meaning |
| --- | --- |
| `restored` | Checkpoint that the engine went back to |
| `erased` | Checkpoints that no longer matched |
| `dropped` | Oldest checkpoints, removed because of the limit |
| `saved` | New checkpoints |
| `read` | Input tokens that the engine read |

## Result

- **Checkpoints:** the forecast gives the same five values as the log for all 161
  requests.
- **Growth:** measured private memory grew by 1.2 to 4.2 MiB more than the forecast
  (median 2.5) in the 80 sessions. The gap is larger for longer inputs. Nothing was
  fitted to close it.

## Limits

- The sessions repeat a lot. They have only 11 different series of inputs, and 31 of the
  80 are the same single request. 50 have one request, 22 have two, and 8 have eight or
  nine.
- 119 requests save a checkpoint, 22 erase, 9 drop and only 4 restore one. In all 22 the
  engine started again from nothing, so no log shows it erasing only some checkpoints.
- The rules come from the engine's source, but these logs were known when the forecast
  was written. It is not a test on new chats.
- `shared` comes from the log. Before a real chat, the app has to work it out itself.
- Growth has been measured only at up to 5 checkpoints.

## Repeat

Run `extract_chat_requests.py --output NEW_CSV`. See the
[script notes](../../../scripts/8gb-windows-laptop/README.md#comparison-with-other-memory-estimates).
