# Non-flake entry point: callable as `(import ./. { })` (pinned fallback from `./flake.lock`)
# or `(import ./. { inherit gen nixpkgs; })` / `(import ./. { inherit inputs; })`.
import ./entry.nix
