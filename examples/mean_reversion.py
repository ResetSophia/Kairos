"""Mean Reversion Lab - a strategy import example for Kairos.

This file is only used to preview the .py import flow.
The current prototype reads and displays source code; it does not execute it.
"""

from lumen.strategy import Strategy


class MeanReversionLab(Strategy):
    symbol = "SOL/USDT"
    timeframe = "30m"
    entry_z_score = -1.8
    exit_z_score = 0.4
    max_position = 0.25

    def on_bar(self, bar, history):
        z_score = history.z_score(bar.close, window=48)

        if z_score <= self.entry_z_score:
            self.signal("ACCUMULATE", confidence=0.68)
        elif z_score >= self.exit_z_score:
            self.signal("REDUCE", size=self.max_position)
        else:
            self.signal("HOLD")
