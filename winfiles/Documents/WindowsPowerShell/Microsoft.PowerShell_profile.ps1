# VERSION: 1.1.0
# Copyright (c) 2025 Faisal Shaik
# All rights reserved.
#
#
# =============================================================
# ======================== environment ========================

# where python venvs live. set it once for every program with: setx envdir D:/your/envs
# (see the readme). empty means ~/.envs , same default as .bashrc
$envdir = if ($env:envdir) { $env:envdir } else { "$HOME\.envs" }

# ~/.local/bin is on the windows PATH (claude code's installer adds it) and .dotfiles links
# its bash scripts there. they have no extension , so powershell can't run them , and the
# nvim one comes before the real nvim.exe on PATH. point nvim at the real one
Set-Alias nvim nvim.exe

# where uv installs pythons and keeps its cache , like .bashrc does. unset means uv's own
# folders
if ($env:uv_python_dir) { $env:UV_PYTHON_INSTALL_DIR = $env:uv_python_dir }
if ($env:uv_cache_dir) { $env:UV_CACHE_DIR = $env:uv_cache_dir }

# =============================================================
# ========================== general ==========================

function als {
    Write-Host "General:" -ForegroundColor Green
    Write-Output @"
    als : list custom alias and functions
    welcome : run fastfetch (if installed)
    hide_prompt : hide path in prompt
    show_prompt : show path in prompt
    touch -file : create a new file <file> or update its timestamp
    mv : move one or more sources to a destination (mv <src1> [src2] ... <dest>)
    rm [-r] [-f] [-rf] : linux-style remove
    exp -path : open <path> in Explorer (opens the parent folder if <path> is a file)
    np : alias for notepad
    get_lnk_path -shortcutFile : return the path a shortcut (.lnk) file points to
    sizeof -path [-mb] : returns the size of the file or directory in GB (or MB with -mb)
    e : zoxide jump (cd replacement)
"@

    Write-Host "Path:" -ForegroundColor Cyan
    Write-Output @"
    Add-ToPath -Dir [-Scope User|Machine] : add <Dir> to PATH (persistent and current session)
"@

    Write-Host "Git:" -ForegroundColor Yellow
    Write-Output @"
    bash : open Git Bash as an interactive login shell
    pullall : pull master from all git remotes
    pushall : push master to all git remotes
"@

    Write-Host "Python:" -ForegroundColor Blue
    Write-Output @"
    ppath -v : returns the path to the given pyenv python version <v>
    mkenv -n [-v] : creates a virtual environment <n> in $envdir, with python version <v> (defaults to current)
    actenv -n : activate the specified virtual environment with name <n>. it must be in $envdir to work
    inenv : check if currently in a virtual environment
"@

    Write-Host "Vim:" -ForegroundColor Magenta
    Write-Output @"
    vi : alias for vim
"@
}

# main windows shell
function msys { & C:\msys64\msys2_shell.cmd -ucrt64 -defterm -no-start -here @args }

# otherwise have to call curl.exe
Remove-Item Alias:curl -ErrorAction SilentlyContinue

function touch { # linux touch
param (
        [Parameter(Mandatory=$true)]
        [string]$file
    )

    if (-Not (Test-Path $file)) {
        New-Item -Path $file -ItemType File
    }

    Set-ItemProperty -Path $file -Name LastWriteTime -Value (Get-Date)
}

function hide_prompt {
    clear
    function global:prompt {
        # call zoxide hook first
        if (Get-Command __zoxide_hook -ErrorAction SilentlyContinue) {
            $null = __zoxide_hook
        }

        Write-Host ("> ") `
        -ForegroundColor Cyan -NoNewline
        return " `b" # returns an empty string and preventts defaulting to 'PS> ' (would happen if  we just returned "")
    }
    # note the reason i want to return an empty string is because of how virtual environments affect the prompt when activated.
    # before i had Write-Host(">") and return " " but that would make the prompt look like ">(env)  " instead of "> (env) ".
}

function show_prompt {
    # show the full path in prompt
    function global:prompt {
        "$(if (Test-Path variable:/PSDebugContext) { '[DBG]: ' } else { '' })$(Get-Location)> "
    }
}


function get_lnk_path {
    # return the path a shortcut (.lnk) file points to
param (
        [Parameter(Mandatory=$true)]
        [string]$shortcutFile
    )

    # check if the shortcut file exists
    if (-Not (Test-Path $shortcutFile)) {
        Write-Host "Shortcut file not found: $shortcutFile" -ForegroundColor Red
        return
    }

    # check if the shortcut file is a .lnk file
    if ($shortcutFile -notlike "*.lnk") {
        Write-Host "File is not a .lnk shortcut: $shortcutFile" -ForegroundColor Red
        return
    }

    # create a WScript.Shell COM object
    $shell = New-Object -ComObject WScript.Shell
    $shortcut = $shell.CreateShortcut((Resolve-Path $shortcutFile).Path)

    # check if the shortcut object was created successfully
    if ($null -eq $shortcut) {
        Write-Host "Failed to create shortcut object for: $shortcutFile" -ForegroundColor Red
        return
    }

    # get the target path of the shortcut
    $targetPath = $shortcut.TargetPath

    # check if the target path was retrieved successfully
    if ([string]::IsNullOrEmpty($targetPath)) {
        Write-Host "Failed to retrieve target path for: $shortcutFile" -ForegroundColor Red

        # debug
        Write-Host "DEBUG INFO:" -ForegroundColor Red
        $shortcut | Get-Member -MemberType Properties | ForEach-Object {
            $property = $_.Name
            $value = $shortcut.$property
            Write-Host "${property}: ${value}" -ForegroundColor Yellow
        }

        return
    }

    # output the target path
    return $targetPath
}

function sizeof() {
    # returns the size of the file or directory
param (
        [Parameter(Mandatory=$true)]
        [string]$path,

        [switch]$mb
    )

    $file = Get-Item $path | Select-Object -First 1

    if ($mb) {
        $sizeInMB = [math]::Round($file.Length / 1MB, 2)
        echo "$($file.Name) size: $sizeInMB MB"
        return
    }
    $sizeInGB = [math]::Round($file.Length / 1GB, 2)
    echo "$($file.Name) size: $sizeInGB GB"
}

Set-Alias np notepad.exe

Remove-Item Alias:\mv -ErrorAction SilentlyContinue
function mv { # linux mv (allows multiple sources)
param(
        [Parameter(ValueFromRemainingArguments = $true)]
        [string[]]$Arguments
    )

    if ($Arguments.Count -lt 2) {
        Write-Error "usage: mv <source1> [source2] ... <destination>"
        return
    }

    # all but last are sources
    $destination = $Arguments[-1]
    $sources = $Arguments[0..($Arguments.Count - 2)]

    # move each source to destination
    foreach ($source in $sources) {
        Move-Item $source $destination
    }
}

Remove-Item Alias:\rm -ErrorAction SilentlyContinue
function rm { # linux rm (allows -rf flags)
param(
        [Parameter(Mandatory=$true, Position=0, ValueFromRemainingArguments=$true)]
        [string[]]$Path,

        [Alias('r')]
        [switch]$Recursive,

        [Alias('f')]
        [switch]$Force,

        [Alias('rf')]
        [switch]$RecursiveForce
    )

    if ($RecursiveForce) {
        $Recursive = $true
        $Force = $true
    }

    foreach ($item in $Path) {
        # skip flag-like arguments that might have been passed
        if ($item.StartsWith('-')) {
            continue
        }

        try {
            # with -f flag: silently ignore non-existent files (like linux)
            if (-not (Test-Path $item)) {
                if (-not $Force) {
                    Write-Error "rm: cannot remove '$item': No such file or directory"
                }
                continue
            }

            # get item info to determine if it's a directory
            $itemInfo = Get-Item $item -ErrorAction SilentlyContinue

            if ($itemInfo.PSIsContainer) {
                # it's a directory
                if ($Recursive) {
                    # force removes write-protected files without prompting
                    Remove-Item $item -Recurse -Force -ErrorAction $(if ($Force) { 'SilentlyContinue' } else { 'Stop' })
                } else {
                    if (-not $Force) {
                        Write-Error "rm: cannot remove '$item': Is a directory (use -r to remove directories)"
                    }
                }
            } else {
                # it's a file - force handles write-protected files and suppresses prompts
                Remove-Item $item -Force -ErrorAction $(if ($Force) { 'SilentlyContinue' } else { 'Stop' })
            }
        }
        catch {
            # with -f flag: suppress error messages (fail silently like linux rm -f)
            if (-not $Force) {
                Write-Error "rm: cannot remove '$item': $($_.Exception.Message)"
            }
        }
    }
}

# start but open explorer even if the path is a file
function exp {
param(
        [Parameter(Mandatory=$true)]
        [string]$Path
    )

    if (-not (Test-Path $Path)) {
        start "Path does not exist: $Path"
        return
    }

    if (Test-Path $Path -PathType Container) {
        start $Path
    } else {
        Start-Process (Split-Path $Path -Parent)
    }
}

function welcome {
    if(Get-Command fastfetch -ErrorAction SilentlyContinue) {
        fastfetch
    }
}

# ========================== general ==========================
# =============================================================
#
#
#
# =============================================================
# =========================== path ============================

function Add-ToPath {
param(
        [Parameter(Mandatory)][string]$Dir,
        [ValidateSet("User","Machine")][string]$Scope = "User"
    )
    $Dir = $Dir.TrimEnd('\')
    $current = [string][Environment]::GetEnvironmentVariable("Path", $Scope)
    $entries = $current -split ';' | Where-Object { $_ } | ForEach-Object { $_.TrimEnd('\') }

    if ($entries -notcontains $Dir) {
        $new = (($current.TrimEnd(';'), $Dir) | Where-Object { $_ }) -join ';'
        [Environment]::SetEnvironmentVariable("Path", $new, $Scope)
    }
    if (($env:Path -split ';' | ForEach-Object { $_.TrimEnd('\') }) -notcontains $Dir) {
        $env:Path += ";$Dir"
    }
}

Add-ToPath "C:\Users\Admin\.local\bin"

# =============================================================
# =========================== path ============================
#
#
#
# =============================================================
# ========================== utility ==========================

# zoxide
if(Get-Command zoxide -ErrorAction SilentlyContinue) {
    Invoke-Expression (& { (zoxide init powershell --cmd e | Out-String) })
}

# ========================== utility ==========================
# =============================================================
#
#
# =============================================================
# ============================ git ============================

function bash {
    & ~\AppData\Local\Programs\Git\bin\bash.exe -i -l
}
function Push-AllRemotes {
    git remote | ForEach-Object { git push $_ master }
}

function Pull-AllRemotes {
    git remote | ForEach-Object { git pull $_ master }
}

Set-Alias pushall Push-AllRemotes
Set-Alias pullall Pull-AllRemotes

# ============================ git ============================
# =============================================================
#
#
# =============================================================
# ========================== python ===========================

function ppath {
    # returns the path to the python executable of the specified version
    # assumes you are using .pyenv setup.
param(
        [Parameter(Mandatory=$true)]
        [string]$v
    )
    return "${HOME}\.pyenv\pyenv-win\versions\$v\python.exe"
}

function actenv {
    # activate the specified virtual environment
param(
        [Parameter(Mandatory=$true)]
        [string]$n
    )
    $path = "$envdir\$n\Scripts\activate.ps1"
    if (Test-Path $path) {
        $command = ". `"$path`""
        Invoke-Expression $command
        Write-Host "activated virtual environment $n" -ForegroundColor Green
    } else {
        Write-Host "virtual environment $n not found" -ForegroundColor Red
    }
}

function mkenv {
    # creates a virtual environment with the specified python version in $envdir
param(
        [Parameter(Mandatory=$true)]
        [string]$n,
        [Parameter(Mandatory=$false)]
        [string]$v
    )

    # need virtualenv
    if (!(Get-Command virtualenv -ErrorAction SilentlyContinue)) {
        Write-Host "need to install virtualenv" -ForegroundColor Red
        return
    }
    if (Test-Path "$envdir\$n") {
        Write-Host "env $n already exists in $envdir" -ForegroundColor Red
        return
    }

    $curr_py = (python --version).Substring(7)

    if (!$v) {
        $response = Read-Host "no python version specified, use current: $curr_py (y) ?"
        if ($response -ne "y") {
            Write-Host "rejected confirm" -ForegroundColor Red
            return
        }
        $interpreter_path="none"
        $v = $curr_py
    } else {
        $interpreter_path = ppath -v $v
    }

    $response = Read-Host "make a python env `"$n`" with version $v in $envdir (y) ?"
    if ($response -ne "y") {
        Write-Host "rejected confirm" -ForegroundColor Red
        return
    }

    try {
        if ($interpreter_path -eq "none") {
            try {
                virtualenv "$envdir\$n"
                Write-Host "virtual environment `"$n`" created with current python version $curr_py" -ForegroundColor Green
            } catch {
                Write-Host "error creating virtual environment: $($_.Exception.Message)" -ForegroundColor Red
                return
            }
            return
        }
        if (!(Test-Path $interpreter_path)) {
            $response = Read-Host "python version $v not found, install (y) ?"
            if ($response -ne "y") {
                Write-Host "rejected confirm" -ForegroundColor Red
                return
            }
            if (Get-Command pyenv -ErrorAction SilentlyContinue) {
                Write-Host "need to install pyenv to install interpreters" -ForegroundColor Red
                return
            }
            try {
                pyenv install $v
            } catch {
                Write-Host "error installing python version ${v}: $($_.Exception.Message)" -ForegroundColor Red
                return
            }
        }
        virtualenv -p $interpreter_path $n
        Write-Host "virtual environment `"$n`" created with version $v" -ForegroundColor Green
    } catch {
        Write-Host "error creating virtual environment: $($_.Exception.Message)" -ForegroundColor Red
    }
}

function inenv {
    if ($env:VIRTUAL_ENV) { $env:VIRTUAL_ENV } else { "not in a virtual environment" }
}

# ========================== python ===========================
# =============================================================
#
#
# =============================================================
# =========================== vim =============================

Set-PSReadLineOption -EditMode Vi
Set-Alias vi vim

# =========================== vim =============================
# =============================================================
#
#
#
# =============================================================
# ========================== nvim =============================

# function Notify-Nvim {
#     $pwd = Get-Location
#     Write-Host "`e]51;$pwd`a" -NoNewline
# }
#
# function Set-LocationWithNotify {
#     param(
#         [Parameter(ValueFromRemainingArguments = $true)]
#         [string[]]$Path
#     )
#
#     # call the original set-location cmdlet
#     if ($Path) {
#         Set-Location @Path
#     } else {
#         Set-Location
#     }
#
#     # check if we're inside neovim and send osc sequence
#     if ($env:NVIM) {
#         Notify-Nvim
#     }
# }

# create an alias to override the default 'cd' behavior
# Set-Alias -Name cd -Value Set-LocationWithNotify -Force

# ========================== nvim =============================
# =============================================================
#
#
#
# //=========================================================//
# //========================= SCRIPT ========================//
hide_prompt
welcome
