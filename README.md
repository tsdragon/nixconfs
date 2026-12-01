# Tal's NixOS Configurations

This repository contains the flake-based NixOS and Home Manager configuration for `tal-pc`.

## Layout

- `flake.nix`: flake inputs and outputs.
- `hosts/tal-pc/`: host-specific NixOS and Home Manager entry points.
- `modules/system/`: reusable NixOS modules for base settings, users, desktop, bundles, and services.
- `modules/home-manager/`: reusable Home Manager modules for base user setup, apps, bundles, and themes.
- `overlays/`: local package overrides.
- `secrets/`: sops-nix encrypted secrets plus local-only secret-adjacent configuration.

## Entry Points

- NixOS: `.#tal-pc`
- Home Manager: `.#tal@tal-pc`

## Common Commands

Build and switch the system:

```bash
nh os switch --ask --hostname tal-pc .
```

Switch the Home Manager profile:

```bash
nh home switch --ask --configuration 'tal@tal-pc' .
```

Update inputs and rebuild:

```bash
nix flake update
nh os switch --ask --hostname tal-pc .
nh home switch --ask --configuration 'tal@tal-pc' .
```

NH shows build progress and generation differences, then asks before activation.
Run it as the normal user; it requests elevation for system activation itself.
The Zsh aliases `nrs` and `hms` use these commands from any directory, and
`full_upgrade` updates the inputs before running both. Existing Nix garbage
collection is unchanged; NH's automatic cleanup is not enabled.

Before NH is installed, or if you don't wish to use NH, use:

```bash
nix flake update
sudo nixos-rebuild switch --flake .#tal-pc
home-manager switch --flake .#tal@tal-pc
```

Evaluate checks without building:

```bash
nix flake check --no-build
```

## Carla Audio

Carla loads the writable project `~/.config/carla/output-eq.carxp`. Plugins,
effect settings, and patchbay connections belong in that file, not in Nix.
The project is not managed or overwritten by Home Manager; back it up separately.

- `carla-output`: start the background user service.
- `carla-output edit`: stop background processing, open the project in full Carla,
  and restart background processing when the editor exits, including on failure.
- `carla-output stop`, `carla-output restart`, `carla-output status`: manage the service.

Save the project in Carla before closing the editor. Use its Patchbay to change
connections; rearranging rack entries alone does not rewire audio. GUI and
headless modes use the same JACK multiple-client engine and plugin paths.
If native connection restoration races PipeWire, a startup helper retries the
connections read from the project; no effect names or chain order are hard-coded.
The editor temporarily replaces the background engine, so audio is interrupted
during the transitions. Do not launch another Carla engine alongside it.

Nix provides the packages, a stable DeepFilterNet library symlink, virtual-device
setup, and a user service started with the graphical session. Mic selection and
per-application device choices remain under desktop/application control.
External devices must be connected when the project loads; restart Carla after
reconnecting hardware if saved links are missing. At graphical login the service
loads the saved project, or skips startup if there is no project yet. On a fresh
home directory, use `carla-output edit` to create the project. Save it at the
path above and close the editor to start background processing.

### DeepFilterNet process isolation

WORKAROUND(2026-11-16): Keep `<PreferPluginBridges>true</PreferPluginBridges>`
in the project's `EngineSettings`. DeepFilterNet LADSPA 0.5.6 fails with two
actively processing mono instances in the same Carla 2.5.10 process. Identical
recorded input works with one instance, with separate host processes, and with
Carla's native plugin bridges. Loading both plugins without feeding both inputs
is not a sufficient regression test. The underlying shared-state mechanism has
not been established.

This project-wide option isolates the LSP plugins too. Do not turn it off while
both DeepFilterNet instances are present. It remains a normal Carla project,
with the existing editor and native plugin controls rather than another host.
The editor still replaces the headless engine; persistent show/hide controls
have not been implemented or verified.

Home Manager now deploys the session-prefix-aware link restorer. It matches
plugin names rather than stale `Carla.<number>/` prefixes. The launcher keeps a
manual choice between the two Carla microphones and otherwise defaults to Mic 2,
the Procaster. Mic 1 is the headset.

Verification covered a service restart, all 20 saved connections involving
plugins, and three minutes of repeated recorded speech through both complete
mic chains simultaneously. Both DFN outputs and both virtual sources retained
speech throughout, with no nonfinite samples. Physical microphone and monitoring
links were restored afterward. This does not establish a fresh-login or USB
reconnection test, subjective speech quality, or the GUI close/reopen workflow.
The saved room EQ and Mic 1 gain retain the live settings present before repair.

The project still contains stale links to old Firefox/game streams. Their
startup warnings are separate from the verified processing links. Ordinary
application playback uses the default Carla sink.

## Workaround Tracking

Temporary fixes and compatibility shims use `WORKAROUND(YYYY-MM-DD)`, where
the date is the last review date. Find everything due for periodic re-testing
with:

```bash
rg -n 'WORKAROUND\(' --glob '*.nix'
```

When reviewing a marker, remove the workaround if it is no longer needed or
update the date after confirming that the underlying issue still exists.

## Luciole trial

Luciole is declared in Home Manager from its own pinned upstream flake.
It is the default handler for `inode/directory`. Dolphin remains installed;
application Open/Save portal selection is unchanged. GVfs was already running.

For immediate use without activating unrelated pending Home Manager changes,
Luciole is also installed in the user Nix profile. Remove that extra `luciole`
profile entry after the next normal Home Manager activation supplies the app.
The Home Manager generation was built successfully but not activated.

The live folder default was applied with `xdg-mime` and tested by opening
`/home/tal` through `xdg-open`, which launched Luciole.
To revert, change the declarative folder default to `org.kde.dolphin.desktop`
and run `xdg-mime default org.kde.dolphin.desktop inode/directory`.
Pre-trial source and MIME snapshots are under
`~/.local/state/luciole-trial/20261126T133858/`.
