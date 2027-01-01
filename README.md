# nix-tokamak

A Nix flake that builds [Tokamak](https://tokam.ac/), a fork of KDE Plasma by Niccolò Venerandi, from source. It contains an overlay, a NixOS module and an installer ISO. This is not an official Tokamak project.

The overlay replaces KDE Frameworks, Plasma and parts of KDE Gear in `kdePackages` with the KDE commits that Tokamak is based on, and applies the Tokamak patches to them. It also patches _qtbase_ and _qtdeclarative_.

> [!WARNING]
> The full build is still in progress and the ISO has not been booted yet. Do not install it on a system you depend on.

## Installation

Add the flake to the inputs of your system configuration and import the module:

```nix
{
  inputs.tokamak.url = "github:dr460nf1r3/nix-tokamak";

  outputs =
    { nixpkgs, tokamak, ... }:
    {
      nixosConfigurations.<hostname> = nixpkgs.lib.nixosSystem {
        modules = [
          tokamak.nixosModules.default
          { services.desktopManager.tokamak.enable = true; }
        ];
      };
    };
}
```

where `<hostname>` is the name of your system.

> [!NOTE]
> - The patches are made for the nixpkgs revision in `flake.lock`. Another revision can have a different Qt version, for which the Qt patches may not apply.
> - Patched Qt changes every package that uses Qt 6, including QtWebEngine. Without a binary cache, your system compiles all of them.

## Configuration

| Option | Default | Description |
| --- | --- | --- |
| `services.desktopManager.tokamak.enable` | `false` | Enables Plasma with the Tokamak patches |
| `services.desktopManager.tokamak.style.enable` | `true` | Makes the Tokamak theme, fonts and Union style the default for new users |

The module also creates the PAM services `kde-pin` and `kde-pattern`, which the lock screen needs to unlock with a PIN or a pattern.

## Usage

### Building the ISO

Build the `iso` package:

```console
$ nix build github:dr460nf1r3/nix-tokamak#iso
```

The image is in the `result/iso/` directory.

### Updating

Run the update script in a clone of this repository:

```console
$ nix run .#update
```

It updates the nixpkgs input, downloads the current patches and writes the KDE commits to `pins.json`. To update single packages and keep the nixpkgs revision, give their names:

```console
$ nix run .#update -- kwin plasma-workspace
```

If a patch from nixpkgs no longer applies to the new KDE commit, adapt it in `fixes.nix`.

### Gradient

[Gradient](https://wavelens.github.io/gradient) builds the flake on GitHub Actions through `.github/workflows/gradient-worker.yml`. The Gradient server starts this workflow, it does not run on a push.

Set the wildcard of the Gradient task to `hydraJobs.x86_64-linux.*`. It selects the packages that the ISO installs, but not the ISO image or the system configuration.

GitHub ends a job after 6 hours, which is probably too short for QtWebEngine. The workflow therefore does not offer the `big-parallel` system feature, and packages that require it need a [remote worker](https://wavelens.github.io/gradient/guides/remote-worker/) that does.

## Known issues

- Tokamak Office and Plasma Studio are packaged as `kdePackages.tokamak-office` and `kdePackages.plasma-studio`, but have not been built yet.

## License

The Nix files and scripts in this repository are licensed under the GNU General Public License, version 3 or later. See `LICENSE`.

The files in `patches/` are changes to KDE and Qt and keep the licenses of the files they change. See [the patches README](patches/README.md#license).

## See also

- [Tokamak source code](https://tokam.ac/source/repositories.html)
- [KDE Invent](https://invent.kde.org)
