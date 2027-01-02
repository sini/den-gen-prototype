# Native batteries

Import this directory with the host library, the author's aspect declarations and Gen's path renderer. Register the returned aspects beside the author's own declarations. The binding of each key must be unique.

```nix
let
  b = import ./batteries { inherit lib aspects; inherit (r.aspects) pathKey; };
in (b.define-user "account") // {
  inherit (b) hostname primary-user mutual-provider user-aspects;
  shell = b.user-shell "fish";
  login = b.tty-autologin "tux";
}
```

The account constructor returns three ordinary named aspects. The two branches need separate names because the older ordering walk leaves anonymous Home Manager occurrences without a terminal. Use the registered account name in an includes list. The host and user forms use the existing class routes. The filtered form is `b.userAspects { users = [ "tux" ]; }`.

## Current limits

These are opt-ins. The declarations here add no default, receiver, transition or exclusion semantics. The named host fan for mutual-provider reaches direct offers on the member aspect. It cannot deliver an indirectly included offer or give the user a host offer. The user-aspects fan lacks the member-scope exclusion and policy admission checks. A member's shell reaches its account and Home Manager but cannot enable the host program or set Darwin's environment.shells. Member-side primary-user cannot set Darwin's primary user or WSL's default. Those reads need policy support. Do not count a partial result as a working template.

## Comparing contents

Import `harness/batteries/score.nix` with the harness record h and Den source denSrc. The result keeps both projections and names differing fields for each order. An empty difference must also have sameOrder true. The fixture uses light terminals with explicit package and getty arguments. It checks battery content, not system builds or external maid integration. Use `harness/batteries/default.nix` for individual reads such as `forward.shell.native` and `forward.shell.today`. The anonymous arm deliberately reproduces the old ordering failure.
