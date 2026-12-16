# dc

PowerShell module that wraps `docker compose` with an interactive mode, tab completion and
first-class support for the Windows containers engine.

| Command | Engine |
| --- | --- |
| `dc`  | your current docker engine/context |
| `dcw` | Windows containers engine (without switching your default context) |

## Requirements

- PowerShell 7.2+
- Docker with the compose plugin (`docker compose`)
- [powershell-yaml](https://www.powershellgallery.com/packages/powershell-yaml) – fast YAML parsing (YamlDotNet)
- [gum](https://github.com/charmbracelet/gum) – interactive pickers

```powershell
Install-Module powershell-yaml -Scope CurrentUser
winget install charmbracelet.gum      # or: scoop install charm-gum
```

## Install

```powershell
$modules = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'PowerShell\Modules'
git clone https://github.com/evg4b/dc.git (Join-Path $modules 'dc')
Import-Module dc        # add to $PROFILE to load it in every session
```

`MyDocuments` is used instead of `$HOME\Documents` because Documents is often redirected
(e.g. to OneDrive). If `Import-Module dc` still can't find the module, check that the folder is
listed in `$env:PSModulePath -split ';'`, or import it by path:
`Import-Module <clone>\dc.psd1`.

## Usage

With arguments `dc` is plain `docker compose`:

```powershell
dc up -d
dc logs -f web
dcw build --no-cache
```

Interactive mode starts when there is something to choose:

| You type | What happens |
| --- | --- |
| `dc` | pick a command → its flags (sensible defaults preselected) → services |
| `dc <command> --pick` | pick services for that command, e.g. `dc restart --pick` |
| `dc exec` / `dc run` | pick a service, then type the command (`sh` by default, `powershell` for `dcw`) |

Only services that make sense are offered: running ones for `exec`, `stop`, `restart`, `kill`, `top`;
buildable ones for `build`; ones with `image:` for `pull`. Selecting no services means *all*.
Esc / Ctrl+C cancels.

The resolved command is printed and added to PSReadLine history, so the next time it is one
Up-arrow away.

### Tab completion

`dc` and `dcw` complete compose subcommands, flags, service names (with image / build / profile
hints) and `--profile` values, all read from your compose files.

### Compose files

Files are resolved the same way as `docker compose`: `-f/--file`, then `COMPOSE_FILE`, then
`compose.yaml` / `docker-compose.yml` in the current directory or any parent, together with the
matching `*.override.yaml`. `include:` is followed when listing services.

## Configuration

| Variable | Purpose |
| --- | --- |
| `DCW_CONTEXT` | docker context to use for `dcw` |
| `DCW_HOST` | docker host for `dcw` when no context is used (default `npipe:////./pipe/docker_engine_windows`) |
| `DC_DEBUG` | print the full `docker` command line before running it |

Without `DCW_CONTEXT`, `dcw` uses the `desktop-windows` context if it exists, otherwise the
Windows engine named pipe.

## Development

```powershell
Install-Module Pester -MinimumVersion 5.0 -Scope CurrentUser
Invoke-Pester ./tests
```
