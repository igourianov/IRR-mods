# Solution docs

Solution docs live in `docs/solutions/`. The solarch skill writes them, one per piece of work. Each holds the design of that work as settled at the time: intent, constraints, scope, solution and tradeoffs. The solarch skill maintains this file and overwrites manual edits.

* A solution doc belongs to its own piece of work. It is not living documentation of the project, and later work that changes or supersedes it doesn't update it by default. Edit one only when the user asks for it.
* New work gets a new solution doc. Creating and resuming them is the solarch skill's workflow, invoked with `/solarch`.
* Other solution docs are not default context for the current work. Read one when the user points at it or the project instructions reference it for the task at hand.
* The code may have moved on since a solution doc was written. Verify against the code before relying on it.
