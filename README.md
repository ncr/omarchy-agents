<img src="docs/bar.png" alt="Bar widget: Claude 8%, Codex 0%, Antigravity 40%, each with seven dots under it for the days left until its weekly limit resets" width="274">

Omarchy's own agents panel, with a different bar button: instead of the icon, the bar shows how much of each
weekly limit I have used. The seven dots under a percentage are the days left until that limit resets.

- The panel, its collectors and its icons are the ones your Omarchy ships: `stock` links to them, so the
  widget keeps up with Omarchy instead of carrying a copy.
- **Weekly limits on the bar** in the widget's settings turns this on and off; off, the bar shows Omarchy's icon.
- Pick the providers and their order (**On the bar**); Claude, Codex and Antigravity when nothing is picked.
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

- Tested on Omarchy 4.5. The next version (the `quattro` branch) was checked against its code, not run.
- Omarchy 4.5's panel itself still shows Antigravity's weekly limit as 0%; only the bar has the real figure.

The bar button is written to go into Omarchy itself: [docs/upstreaming.md](docs/upstreaming.md).

MIT, like Omarchy ([LICENSE](LICENSE)).
