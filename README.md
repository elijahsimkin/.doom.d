# Doom Emacs configuration

`config.org` is the source of truth for this literate configuration. Its Emacs
Lisp files are generated and are not tracked by Git.

After cloning or pulling a change that removes the previously tracked generated
files, generate them before starting Doom Emacs or running `doom sync`:

```sh
./bootstrap
```

This requires Emacs with Org mode and overwrites files tangled from `config.org`,
including `init.el`, `config.el`, `packages.el`, and `cli.el`. Then run `doom
sync` to install packages and update Doom's generated files. Edit `config.org`
rather than the generated files. Doom's literate module can re-tangle it after
changes; run `doom sync` when changing modules or package declarations.
