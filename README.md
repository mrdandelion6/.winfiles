# setup

these are my dotfiles for windows. here's how to set up. i use mostly `msys2` , sometimes `powershell`.

## what lives where

i keep two repos:

| repo                                                     | what                                                                              | used by        |
| -------------------------------------------------------- | --------------------------------------------------------------------------------- | -------------- |
| `.winfiles` (this one)                                   | windows only stuff: the powershell profile , `wezterm.lua` , the fastfetch config | windows        |
| [`.dotfiles`](https://github.com/mrdandelion6/.dotfiles) | shell stuff: `.bashrc` , `config.fish` , `.vimrc` , aliases , scripts , starship  | arch and msys2 |

both get linked into the same home (`C:\Users\Admin`) , so each file only comes from one of them. this repo has no `.bashrc` or `.vimrc` on purpose.

if you're on windows without msys2 and still want my vim or bash config , clone `.dotfiles` to `~/.dotfiles` and run its `override_dotfiles.sh` from git bash (see **dotfiles on msys2** below). add anything you don't want to its `ignore.txt`.

## linking scripts

### gsudo

you need `gsudo` for the override and backup scripts to work.

```powershell
# install scoop
set-executionpolicy -executionpolicy remotesigned -scope currentuser
invoke-restmethod -uri https://get.scoop.sh | invoke-expression

# install gsudo
scoop install gsudo
```

you can install `gsudo` any way you like , i use scoop for simplicity.

### override files

```powershell
cd ~/.winfiles

# optionally backup existing winfiles before overriding
./backup_winfiles.ps1

# override existing files
./override_winfiles.ps1
```

you will be prompted by `gsudo` to give admin access , press ok.

### ignoring files

to skip a file , create `ignore.txt` in the root of this repo with one name per line. it matches file names anywhere in the path , so just the name works:

```
wezterm.lua
```

run the override script from `~/.winfiles` , it looks for `ignore.txt` in the current folder.

## powershell

the profile is `winfiles/Documents/WindowsPowerShell/Microsoft.PowerShell_profile.ps1`. run `als` in powershell to list the custom functions.

`msys` opens msys2 inside the current powershell window.

## environment variables

where python venvs and uv's files live is set once with windows environment variables , so powershell , msys2 (bash , fish , the `.dotfiles` scripts) and anything else see the same values. on linux the same variables go in `~/.bash_vars` instead.

```powershell
setx envdir D:/path/to/envs
setx uv_python_dir D:/path/to/envs/.python   # optional , where uv installs pythons
setx uv_cache_dir D:/path/to/envs/.cache/uv  # optional , keep it on the same drive as envdir
```

- use forward slashes , then the same value works in powershell , nvim and msys2
- `setx` only affects new terminals , so open a new one after
- if `envdir` isn't set it defaults to `~/.envs` , both in the powershell profile and in `.bashrc`. same for the uv ones , which default to uv's own folders

## msys2

if you prefer linux shells like bash , then you can use msys2 on windows. it isn't a vm , it's normal windows programs in `C:\msys64` that act like linux through a translation layer (`msys-2.0.dll`). `/c/Users/Admin` in msys2 is just `C:\Users\Admin` , same files.

### installing msys2

```powershell
winget install --id MSYS2.MSYS2
```

or get the installer from [msys2.org](https://www.msys2.org) and keep the default folder `C:\msys64`.

then open **MSYS2 UCRT64** from the start menu and update. it asks you to close the window after the first run , so reopen it and run it again.

```bash
pacman -Syu
```

### share the windows home

by default msys2 uses its own home in `C:\msys64\home`. to use `C:\Users\Admin` instead , so msys2 and windows programs (nvim , git , ssh , wezterm) see the same config , set this in `C:\msys64\etc\nsswitch.conf`:

```
db_home: windows
```

### real symlinks

the `.dotfiles` link scripts need real symlinks , otherwise msys2 quietly makes copies.

1. turn on developer mode: settings -> update & security -> for developers -> developer mode
2. set these in powershell. they're saved for good (like the environment variables window) and only msys2 based programs read them:

```powershell
setx MSYS winsymlinks:nativestrict
setx MSYS2_PATH_TYPE inherit
```

`MSYS` makes `ln -s` make real symlinks , or fail loudly instead of copying. `MSYS2_PATH_TYPE` adds the windows `PATH` to msys2 , so scoop tools work inside it.

close every msys2 window after this , they only read it on start. then check:

```bash
echo $HOME $MSYS                         # /c/Users/Admin winsymlinks:nativestrict
ln -s /etc/fstab /tmp/t && ls -l /tmp/t  # should show -> /etc/fstab
```

don't use `setx` for `PATH` , it cuts values off at 1024 characters. use `Add-ToPath` from the profile instead.

### packages on msys2

here are packages i install with pacman in msys2. these are packages that wouldn't run without a unix layer.

```bash
pacman -S fish tmux
```

everything else comes from scoop (see **scoop**). don't install the same tool with both , you end up with two versions.

### tmux and neovim

don't run neovim inside tmux on msys2 , it glitches badly (broken redraws , cursor in the wrong place , weird colors and keys). tmux is an msys2 (unix style) program , so its panes aren't real windows consoles. neovim is a native windows program , so msys2 has to fake a console for it through windows 10's built in console layer , which is old and can't keep up with a full screen app redrawing.

each one is fine on its own. installing neovim from pacman doesn't help either , msys2's neovim packages (`mingw-w64-ucrt-x86_64-neovim`) are native windows builds too. so on windows the `tn` , `tnt` and `tntc` scripts from `.dotfiles` aren't usable.

if you want sessions that keep running after you close the terminal (the main reason i use tmux) , wezterm's built in multiplexer can do it. it runs tabs and panes in a background wezterm server , so closing the window works like detaching:

```lua
config.unix_domains = { { name = 'unix' } }
config.default_gui_startup_args = { 'connect', 'unix' }
```

not set up yet.

### dotfiles on msys2

after the steps above , set up [`.dotfiles`](https://github.com/mrdandelion6/.dotfiles) from msys2:

```bash
cd ~
git clone git@github.com:mrdandelion6/.dotfiles.git

# keep wezterm and fastfetch from winfiles
printf '.config/wezterm/wezterm.lua\n.config/fastfetch/config.jsonc\n' > ~/.dotfiles/ignore.txt

~/.dotfiles/backup_dotfiles.sh
~/.dotfiles/override_dotfiles.sh
~/.dotfiles/link_scripts.sh
```

`ignore.txt` tells the override and link scripts to skip those paths , so wezterm and fastfetch keep coming from this repo. machine specific stuff goes in `~/.bash_local` (see the `.dotfiles` readme).

some things that are different on windows:

- `.bashrc` sets `is_msys=true` on msys2 , and bash and fish then also load `.config/shell/aliases-msys` (windows only aliases , like `sudo` below).
- python venvs made by windows python use `Scripts/` instead of `bin/`. the venv scripts handle both.
- git on windows doesn't keep the executable bit. when adding a new script to `.dotfiles` , stage it with:

    ```bash
    git add --chmod=+x scripts/<name>
    ```

### opening msys2

- **wezterm** opens msys2 by default , and falls back to powershell if `C:\msys64` doesn't exist. the launch menu still has powershell , cmd , ucrt64 and git bash.
- **powershell**: run `msys` , or the full command:

    ```powershell
    C:\msys64\msys2_shell.cmd -ucrt64 -defterm -no-start -here
    ```

    `-defterm` uses the current window , `-no-start` doesn't open a new one , `-here` starts in the current folder.

### admin in msys2

there is no `sudo` in msys2 , windows has no root user to switch to. use `gsudo` instead , it works in msys2 too. with `.dotfiles` set up , `sudo` is an alias for `gsudo` on msys2 , so either name works. quote commands that have pipes or variables so the elevated shell runs them:

```bash
sudo "cat /etc/hosts | grep foo"
```

## scoop

i install my main tools off scoop instead of pacman in msys2. these tools can also be used from msys2 , and neovim can find them (it can't see pacman's).

here are some nice scoop packages i use.

```powershell
# admin
scoop install gsudo

# finding
scoop install fd ripgrep fzf zoxide

# viewing
scoop install bat jq eza starship

# general
scoop install 7zip unzip

# python (mkvenv and friends)
scoop install uv

# fun
scoop install fastfetch

# edit
scoop install neovim vim
```

scoop's tools are windows programs , so `fd` prints paths with `\`. add `--path-separator /` if that bothers you in msys2.
