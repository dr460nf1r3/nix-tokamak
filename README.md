<p align="center">
  <a href="https://tokam.ac/"><img src="https://tokam.ac/source/assets/icon.svg" alt="Tokamak logo" height="120"></a>
</p>

<h1 align="center">nix-tokamak</h1>

<p align="center">
  <a href="https://public.gradient.ci/project/nix-tokamak"><img src="https://public.gradient.ci/api/v1/tasks/nix-tokamak/nix-tokamak/badge" alt="Build status"></a>
  <a href="https://github.com/NixOS/nixpkgs/tree/nixos-unstable"><img src="https://img.shields.io/badge/nixpkgs-unstable-5277C3?logo=nixos&amp;logoColor=white" alt="nixpkgs unstable"></a>
  <a href="https://github.com/dr460nf1r3/nix-tokamak/commits/main"><img src="https://img.shields.io/github/last-commit/dr460nf1r3/nix-tokamak" alt="Last commit"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/dr460nf1r3/nix-tokamak" alt="License"></a>
</p>

A Nix flake that builds [Tokamak](https://tokam.ac/), a fork of KDE Plasma by Niccolò Venerandi, from source. It contains an overlay, a NixOS module and an installer ISO. This is not an official Tokamak project.

The overlay replaces KDE Frameworks, Plasma and parts of KDE Gear in `kdePackages` with the KDE commits that Tokamak is based on, and applies the Tokamak patches to them. It also patches _qtbase_, _qtdeclarative_ and Mesa.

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
> - Patched Qt changes every package that uses Qt 6, including QtWebEngine. Without the [binary cache](#binary-cache), your system compiles all of them.

### Binary cache

The cache contains the patched packages. Add it to your system configuration and switch to it before you enable Tokamak:

```nix
{
  nix.settings = {
    extra-substituters = [ "https://public.gradient.ci/cache/dr460nf1r3" ];
    extra-trusted-public-keys = [
      "public.gradient.ci-dr460nf1r3:wi7zM1kLtyeSSg7jyrHIHdnQJY4ZKuYTcySWfhTOnk8="
    ];
  };
}
```

## Configuration

| Option | Default | Description |
| --- | --- | --- |
| `services.desktopManager.tokamak.enable` | `false` | Enables Plasma with the Tokamak patches |
| `services.desktopManager.tokamak.style.enable` | `true` | Makes the Tokamak theme, fonts and Union style the default for new users |
| `services.desktopManager.tokamak.specialisation.enable` | `false` | Adds a separate boot entry with Tokamak and leaves the normal system unchanged |
| `services.desktopManager.tokamak.specialisation.user` | `null` | Name of an additional user that exists only in this boot entry |

The module also creates the PAM services `kde-pin` and `kde-pattern`, which the lock screen needs to unlock with a PIN or a pattern.

### Trying Tokamak next to another desktop

To keep your current desktop, leave `services.desktopManager.tokamak.enable` off and use a [specialisation](https://wiki.nixos.org/wiki/Specialisation) with its own user, so Tokamak does not change the settings in your home directory:

```nix
{
  services.desktopManager.tokamak.specialisation = {
    enable = true;
    user = "tokamak";
  };

  specialisation.tokamak.configuration.users.users.tokamak.hashedPassword = "<hashed_password>";
}
```

where `<hashed_password>` is the output of `mkpasswd`. Then choose the entry with "tokamak" in the boot menu and log in as this user.

> [!NOTE]
> - Set the password in the configuration. NixOS forgets a password set with `passwd` when the normal system starts.
> - The user is not an administrator. Add `"wheel"` to its `extraGroups` to allow `sudo`.

## Usage

### Building the ISO

There is no ISO to download. Build it on an `x86_64-linux` system with [Nix](https://nixos.org/download/):

```console
# nix build github:dr460nf1r3/nix-tokamak#iso \
    --extra-experimental-features "nix-command flakes" \
    --extra-substituters https://public.gradient.ci/cache/dr460nf1r3 \
    --extra-trusted-public-keys public.gradient.ci-dr460nf1r3:wi7zM1kLtyeSSg7jyrHIHdnQJY4ZKuYTcySWfhTOnk8=
```

The image is in the `result/iso/` directory. See [Booting from a USB flash drive](https://nixos.org/manual/nixos/stable/#sec-booting-from-usb) in the NixOS manual for how to write it to a drive.

> [!NOTE]
> Nix ignores the cache options for users that are not in `trusted-users`, and then compiles everything, including QtWebEngine. Run the command as root, or add the [binary cache](#binary-cache) to your system first.

## Known issues

- Tokamak Office and Plasma Studio are on the ISO, but the module does not install them. Add `kdePackages.tokamak-office` or `kdePackages.plasma-studio` to `environment.systemPackages` to get them on your system.
- Tokamak Office needs LibreOffice 26.2, which no longer gets security fixes.

## License

The Nix files and scripts in this repository are licensed under the GNU General Public License, version 3 or later. See `LICENSE`.

The files in `patches/` are changes to KDE and Qt and keep the licenses of the files they change. See [the patches README](patches/README.md#license).

The recipe in `pkgs/libreoffice/` comes from [nixpkgs](https://github.com/NixOS/nixpkgs/tree/nixos-26.05/pkgs/applications/office/libreoffice) and keeps its MIT license.

## See also

- [Tokamak source code](https://tokam.ac/source/repositories.html)
- [KDE Invent](https://invent.kde.org)
