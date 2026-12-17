# ardia-flake

[Ardia](https://ardia.dev) for NixOS (x86_64), with its `ardia` command-line
interface. This is an unofficial package of upstream's stable Linux build.

```sh
nix run github:Costeer/ardia-flake
```

```nix
inputs.ardia = {
  url = "github:Costeer/ardia-flake";
  inputs.nixpkgs.follows = "nixpkgs";
};

environment.systemPackages = [ inputs.ardia.packages.x86_64-linux.default ];
```

Install it through `environment.systemPackages`, not only for a user: polkit
reads the action Ardia uses to confirm your password from there.

## Updates

A GitHub workflow checks for a new stable release every six hours. It verifies
the release's signature with Ardia's own update key, builds the package, loads
a page with it, and then pushes the new version here. To get it:

```sh
nix flake update ardia
```

Ardia's built-in updater is turned off because it cannot write to the Nix store.

## Development

- `./update.sh` moves `sources.json` to the latest stable release.
- `./smoke-test.sh "$(nix build --print-out-paths)"` loads a page headlessly.
