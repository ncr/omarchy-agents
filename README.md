<img src="docs/bar.png" alt="Bar widget: the Claude, Codex and Antigravity marks, each lit up to the share of its weekly limit left, with seven dots under it for the days until that limit resets" width="186">

Omarchy's own agents panel, with a different bar button: each agent's mark is a fuel gauge for its weekly
limit, lit up to the share that is left, with seven dots under it for the days until the limit resets.

- No numbers on the bar until the last 5%: then the mark turns red, shows that 5% as a full gauge, and a small
  percentage appears at its top right. The tooltip and the panel have the exact figures.
- The panel, its collectors and its icons are the ones your Omarchy ships: `stock` links to them, so the
  widget keeps up with Omarchy instead of carrying a copy.
- **Weekly limits on the bar** turns this on and off: the button that shows in the panel's header while the
  pointer is over it, or `omarchy bar set ncr.agents weeklyLimitsOnBar false --json`. Off, the bar shows
  Omarchy's icon. Switching keeps the open panel where it is.
- A provider you aren't signed in to stays off the bar until it has a weekly limit; with none left, the bar
  shows Omarchy's icon, so the panel and its sign-in are still a click away.
- Pick the providers and their order with `barProviders` (`'["claude","agy"]'`); Claude, Codex and Antigravity
  when nothing is picked.
- While the panel is open, the dots take the accent colour in place of the bar's underline.
- Antigravity's weekly limit is asked of the `agy` CLI when Omarchy's own record lacks it (Omarchy 4.5 reads it
  as 0%).

## Install

```bash
git clone https://github.com/ncr/omarchy-agents ~/.config/omarchy/plugins/ncr.agents
```

Then restart the shell (`omarchy-restart-shell`) and put **My Agents** on the bar in place of the stock agents
widget. Left click opens the panel, right click starts an agent, middle click refreshes.

## What is missing

- Tested on Omarchy 4.5 and 4.6 (`panels` links to the panels Omarchy's own agents panel loads from 4.6 on). The next version (the `quattro` branch) was checked against its code, not run.
- Omarchy 4.5's panel itself still shows Antigravity's weekly limit as 0%; only the bar has the real figure.

The bar button is written to go into Omarchy itself: [docs/upstreaming.md](docs/upstreaming.md).

MIT, like Omarchy ([LICENSE](LICENSE)).
