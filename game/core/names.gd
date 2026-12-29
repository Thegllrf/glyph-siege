extends RefCounted
## What the game is called, in one place. The export settings repeat it (core/tests/test_names.gd compares them).
## The folder of the player, the files and the bundle keep their old names: see project.godot and save/store.gd.

const TITLE := "汉字机甲" # Its letters are drawn: core/title.png, made by store/capsule.gd (size=title).
const SUBTITLE := "出战"
const FULL := "汉字机甲 出战" # Written out, because the translations look for it: Say.of(Names.FULL).
const ENGLISH := "CINNABAR SIEGE" # Not decided yet.
