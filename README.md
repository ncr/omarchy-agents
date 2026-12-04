<img src="docs/bar.png" alt="Bar widget: Claude 7%, Codex 0%, Antigravity 0%, with dots under Claude and Codex for the days left until each weekly limit resets" width="250">

My copy of Omarchy's own **agents** bar plugin. Instead of the stock icon, the bar shows how much of each
weekly limit I have used: Claude (all models), Codex and Antigravity. The seven dots under a percentage are
the days left until that limit resets. The panel behind it is Omarchy's, unchanged.

## Install

Needs Omarchy 4.5.

```bash
git clone https://github.com/ncr/omarchy-agents ~/.config/omarchy/plugins/ncr.agents
```

Then restart the shell (`omarchy-restart-shell`) and put **My Agents** on the bar in place of the stock agents
widget (its id in `~/.config/omarchy/shell.json` is `ncr.agents`).

## What is missing

- Antigravity shows no dots: Omarchy 4.5 does not report when its weekly limit resets.
- The providers on the bar are fixed in `Panel.qml`; there is no setting for them.
- It follows Omarchy 4.5. Newer Omarchy rebuilds this panel, so this copy will need porting.

## More

- [docs/upstream-agents.md](docs/upstream-agents.md): Omarchy's documentation of the plugin, collectors and panel.
- MIT, like Omarchy ([LICENSE](LICENSE)).
