# Machines

Registry of the computers Divvy spans. The owner addresses a machine by its
friendly name ("on my laptop, …"). The **Mac mini is the default** and the hub.

| Friendly name | Machine id / hostname | Role | Notes |
|---------------|-----------------------|------|-------|
| mac mini      | <hostname>            | hub + executor | always-on; holds the one Discord bot; default target |
| laptop        | <hostname>            | executor | runs when awake; dormant tasks wait in queue.md |

Rules:
- An unknown name or an unaddressed task defaults to **mac mini** — never
  broadcast, never error.
- Exactly one machine is active at a time (see DIVVY_OPERATIONS.md → Federation).
