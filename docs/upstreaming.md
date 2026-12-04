# Moving the weekly limits into Omarchy

For a pull request to `basecamp/omarchy`, on a branch from `quattro` (its default branch).

- `WeeklyLimitsBar.qml` goes into `shell/plugins/agents/` unchanged.
- In that plugin's `Panel.qml`, the `BarIconButton` stays as it is when `weeklyLimitsOnBar` is off; when it is on,
  `WeeklyLimitsBar` takes its place, with `records` from `usage` (`Main.qml` already loads every record) and the
  same press handling. No `overrides`: the `quattro` Antigravity collector reads the weekly quota through `agy`.
- `manifest.json`: the `weeklyLimitsOnBar` (default `false` there) and `barProviders` settings from this one.
- `default/i18n/en/shell.json`: `agents.weeklyBarLeft`, `agents.weeklyBarResets` and `agents.weeklyBarUnknown` (the tooltip);
  the other languages are filled by the translation bot.
- The open-panel mark: instead of the off-screen item, give `Bar.qml` a way for a widget to leave it out (for
  example `openPanelIndicatorHidden`), and set it while the weekly limits show.
- A Claude mark in one colour (`marks/claude.svg` here) as `assets/claude-mono.svg`, or recolour `claude.svg`.

Not part of the pull request: the `stock` link, the record `FileView`s, and the `agy` probe in this `Panel.qml`;
they exist only because this is a plugin outside Omarchy running on 4.5.

A before and after video of the bar belongs in the pull request.
