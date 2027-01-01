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

## Runs 085-122, made after the forecast was written

1 January 2027. `requests-085-122.csv` has the same columns for 139 requests in 38
sessions of 31 December 2026.

| Runs | Requests in each session |
| --- | --- |
| 085-108 | The same 57-token message twice. The request turned reuse off, so `shared` is 0 |
| 109-114 | A chat of up to 13 turns, with a title request after turn four |
| 115-120 | One long request |
| 121-122 | One short request |

- **Checkpoints:** the forecast gives the same values as the log for all 139 requests. With
  limit 32, the title request is the first in these logs to erase one checkpoint and keep
  another.
- **Growth:** measured private memory grew by 1.2 to 4.0 MiB more than the forecast
  (median 1.4), with up to 8 checkpoints.
- **Run 111** was ended by the safety stop during its last answer. There `answer` is the
  last count in the log, and `read` is empty because the engine never logged it.

## Limits

These are about both tables, unless they name one.

- **First table:** the sessions repeat a lot. They have only 11 different series of inputs,
  and 31 of the 80 are the same single request. 50 have one request, 22 have two, and 8 have
  eight or nine. 119 requests save a checkpoint, 22 erase, 9 drop and only 4 restore one. In
  all 22 the engine started again from nothing.
- **Second table:** the six long chats use the same questions, with two checkpoint limits, so
  they are two patterns and not six. Runs 115-122 repeat requests from the first table.
- The rules come from the engine's source. The logs of the first table were known when the
  forecast was written, and those of the second were not.
- `shared` comes from the log. Before a real chat, the app has to work it out itself.
- `shared` is worked out from rounded numbers. In one long turn of each of the six chats two
  values fitted, and the token where the engine started reading decided.
- Growth has been measured only at up to 8 checkpoints.

## Repeat

Run `extract_chat_requests.py --output NEW_CSV`. For the second table, add
`--sessions` with the `sessions.csv` of runs 085-122. See the
[script notes](../../../scripts/8gb-windows-laptop/README.md#comparison-with-other-memory-estimates).
