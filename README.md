# Doom Emacs configuration

`config.org` is the source of truth for this literate configuration. Tangling
generates `init.el`, `config.el`, `packages.el`, `cli.el`, and the files under
`modules/my/`. These generated Emacs Lisp files are ignored by Git.

## Select groups for each machine

Create `machine.el` in this directory to select optional groups. This file is
local to each machine and ignored by Git. Without it, only the core configuration
is enabled.

For example, a work laptop can use:

```elisp
;;; machine.el -*- lexical-binding: t; -*-
(doom! :my
       java
       llm-completion
       wci
       claude
       org-scheduler
       org-journal
       ticket-captures
       daily-captures
       meeting-captures)
```

A personal laptop can use:

```elisp
;;; machine.el -*- lexical-binding: t; -*-
(doom! :my
       personal-captures
       org-journal
       music)
```

Available groups are `java`, `typescript`, `llm-completion`, `mail`, `wci`,
`claude`, `org-scheduler`, `org-journal`, `personal-captures`, `ticket-captures`,
`daily-captures`, `meeting-captures`, and `music`. Combine groups as needed; work
and personal captures can both be enabled on the same machine. Optional package
declarations belong to their groups, so disabled groups do not request those
packages. The `wci` group configures the work build tools and calendar sync;
select its capture groups separately.

The core configuration supplies no capture templates. Select the groups whose
destinations belong on that laptop:

| Group | Key | Destination |
| --- | --- | --- |
| `personal-captures` | `t` | `~/org/todo.org` |
| `personal-captures` | `p` | `3D Print` heading in `~/org/projects.org` |
| `personal-captures` | `j` | `Journal` heading in `~/org/journal.org` |
| `ticket-captures` | `w` | `Tickets` heading in `~/org/wci.org` |
| `daily-captures` | `d` | `Tasks` heading in `~/org/wci.org` |
| `meeting-captures` | `m` | A dated entry beneath the current agenda meeting, or `Meetings/Ad hoc` in `~/org/wci.org` |

The personal group also includes Home Improvement (`h`), Car (`c`), Child Rearing
(`k`), General Project (`g`), and Idea (`i`) captures in `~/org/projects.org`.
Edit their definitions in `config.org` to change destinations.

Ticket captures create TODO entries with an `AUTOSCH` tag and an `Effort`
property, making them eligible for the next scheduler run. Capturing a ticket
does not immediately run the scheduler. Daily captures create TODO entries with
a deadline of today.

Meeting capture searches the agenda for a meeting happening now and adds notes
under a dated child heading of that meeting. When meetings overlap, it asks which
one to use. If no meeting matches, it creates an ad hoc entry under `Meetings`
in `~/org/wci.org`.

The `music` group uses an externally installed LilyPond executable and expects
its Emacs mode files at `/opt/homebrew/share/emacs/site-lisp/lilypond`. Enabling
the group does not install LilyPond.

## Generate and sync

After cloning or pulling a change that removes the previously tracked generated
files, generate them before starting Doom Emacs or running `doom sync`:

```sh
./bootstrap
doom sync
```

`./bootstrap` requires Emacs with Org mode and overwrites the tangled files,
including the generated module files. `doom sync` installs selected packages
and updates Doom's generated profile. Restart Emacs after changing the selection
in `machine.el` and syncing.

Edit `config.org` rather than generated files. Doom's literate module can
re-tangle it after changes; run `doom sync` when changing modules or package
declarations. Keep `machine.el` separate: tangling does not generate or overwrite
it.

## Check the configuration

Run the capture and module regression tests:

```sh
./tests/run
```

The capture tests read Doom's Org defaults and `after!` macro from
`~/.config/emacs`; set `DOOM_EMACS_DIR` if Doom is installed elsewhere. They test both
early and delayed Org loading. The module tests check dependency declarations
and package selection without installing packages or changing the active Doom
profile.
