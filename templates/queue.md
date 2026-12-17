# Queue (hub-owned)

Dormant tasks waiting for their target machine to become active. **Only the hub
writes this file.** Tasks for the currently active machine are NOT listed here —
they run immediately. A task here runs when its machine becomes active (FIFO);
an offline machine's tasks simply wait until it wakes.

| # | Task id | Target machine | Arrived (UTC) | Status |
|---|---------|----------------|---------------|--------|
| 1 | <id>    | laptop         | <timestamp>   | dormant |
| 2 | <id>    | desktop        | <timestamp>   | dormant |

Active machine is recorded in the sibling `active-machine` file.
Statuses: dormant → released → running → done (then removed).
