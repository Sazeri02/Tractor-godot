# The run: parts, rivals, money, unlocks

Everything here is in `scripts/career/` and touches no pull code. Tests: `godot --headless --path . -s tests/test_run.gd`.

## Wiring it up
```gdscript
var profile := RunProfile.new()
profile.load_saved()
var run := profile.new_run()          # RunState
var screen := PickScreen.new(); add_child(screen)
screen.picked.connect(start_pull)
screen.show_run(run)                  # also between pulls
# start_pull: drive with run.stats(); run.rival() has name, color, number, mark, strength, trick.
match run.finish_pull(feet, banked_dollars, blown):   # RunState.Result
    RunState.Result.NEXT: screen.show_run(run)
    RunState.Result.LOST, RunState.Result.WON:
        var won := <result is WON>
        var opened := profile.record(8 if won else run.round_index, won)
        end_screen.show_end(profile, run, won, opened)   # RunEndScreen, emits again
```

## What the pull has to act out
`stats()` returns every key in `Parts.DEFAULTS`: multipliers (pull, top, lift, steer, grip, ram, sled, heat, cool, cash), `heat_limit`, and traits that are 0 when off (wheelie_bars, plough, nose_cash, redline_cash, ram_cash, second_wind, cool_burst, launch, last_gasp, bale_cooling). The comment beside each says what it means. Call `run.use_second_wind()` when duct tape saves the engine. Rival `trick` is one of: bolts, mud, smoke, ram, heavy, launch, block, champion.

Marks, prices and part strengths are first guesses until the pull can be played.
