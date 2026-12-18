# Homebrew apps in ~/Applications

Set `~/Applications` as the default destination for Homebrew casks that install Mac app bundles. Run the script as your normal macOS user with Homebrew and Ruby on your PATH.

```sh
git clone https://github.com/NajiNasimi-AIYou/homebrew-user-applications.git
cd homebrew-user-applications
ruby setup.rb
```

The script creates `~/Applications` if needed, sets `--appdir` in `HOMEBREW_CASK_OPTS`, and checks the result with `brew config`. It keeps other cask options and unrelated settings. Run `ruby setup.rb` again at any time. A matching configuration skips the file write.

Homebrew reads the setting on its next invocation. The script writes the absolute path to `~/.homebrew/brew.env`, or to `homebrew/brew.env` under `XDG_CONFIG_HOME` or `HOMEBREW_XDG_CONFIG_HOME` when set, in that order.

The setting applies to future installs. Casks that run their own package installers can choose a different destination. [Homebrew cask options](https://docs.brew.sh/Manpage#global-cask-options)

## Undo

Open the configuration file printed by the script. Remove the `--appdir=…` option or restore its previous value. If it was the only option, remove the entire `HOMEBREW_CASK_OPTS` line.
