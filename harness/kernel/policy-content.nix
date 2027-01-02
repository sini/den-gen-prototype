# What policies bring to a BUILT host, to a user's home on it and to the user's account, for every kind of effect at every place it can be
# written (kernel.nix `delivered`). The values are Den 614dec5e's, read by harness/twins/resolve-delivers.nix. Each `arm-*` is
# one seeded defect and must read otherwise.
{ h }:
let
  np = h.np;
  b = builtins;
  p = (import (h.root + "/core/policy-api.nix") { lib = np; }).policy;
  mark = s: { says.${s} = true; };
  # `user` content is the account's own: its attributes are the marks
  all = s: {
    nixos = mark "${s}-nixos";
    homeManager = mark "${s}-hm";
    user."${s}-user" = true;
    os = mark "${s}-os";
  };
  effects = {
    include = _: [ (p.include (all "e")) ];
    nixos = _: [ (p.provide { class = "nixos"; module = mark "e"; }) ];
    homeManager = _: [ (p.provide { class = "homeManager"; module = mark "e"; }) ];
    user = _: [ (p.provide { class = "user"; module.e = true; }) ];
    os = _: [ (p.provide { class = "os"; module = mark "e"; }) ];
    nested = _: [ (p.include { includes = [ (all "e") ({ host, ... }: all "f-${host.name}") ]; }) ];
    route = _: [ (p.route { fromClass = "darwin"; intoClass = "nixos"; }) ];
  };
  den614 = {
    host-include = { built = [ "e-nixos" "e-os" "igloo" ]; builtHm = [ "tux" ]; builtUser = [ ]; };
    host-nixos = { built = [ "e" "igloo" ]; builtHm = [ "tux" ]; builtUser = [ ]; };
    host-homeManager = { built = [ "igloo" ]; builtHm = [ "tux" ]; builtUser = [ ]; };
    host-user = { built = [ "igloo" ]; builtHm = [ "tux" ]; builtUser = [ ]; };
    host-os = { built = [ "igloo" ]; builtHm = [ "tux" ]; builtUser = [ ]; };
    host-nested = { built = [ "e-nixos" "e-os" "f-igloo-nixos" "f-igloo-os" "igloo" ]; builtHm = [ "tux" ]; builtUser = [ ]; };
    hostKind-include = { built = [ "e-nixos" "e-os" "igloo" ]; builtHm = [ "tux" ]; builtUser = [ ]; };
    hostKind-nixos = { built = [ "e" "igloo" ]; builtHm = [ "tux" ]; builtUser = [ ]; };
    hostKind-homeManager = { built = [ "igloo" ]; builtHm = [ "tux" ]; builtUser = [ ]; };
    hostKind-user = { built = [ "igloo" ]; builtHm = [ "tux" ]; builtUser = [ ]; };
    hostKind-os = { built = [ "igloo" ]; builtHm = [ "tux" ]; builtUser = [ ]; };
    hostKind-nested = { built = [ "e-nixos" "e-os" "f-igloo-nixos" "f-igloo-os" "igloo" ]; builtHm = [ "tux" ]; builtUser = [ ]; };
    user-include = { built = [ "igloo" ]; builtHm = [ "e-hm" "tux" ]; builtUser = [ "e-user" ]; };
    user-nixos = { built = [ "igloo" ]; builtHm = [ "tux" ]; builtUser = [ ]; };
    user-homeManager = { built = [ "igloo" ]; builtHm = [ "e" "tux" ]; builtUser = [ ]; };
    user-user = { built = [ "igloo" ]; builtHm = [ "tux" ]; builtUser = [ "e" ]; };
    user-os = { built = [ "igloo" ]; builtHm = [ "tux" ]; builtUser = [ ]; };
    user-nested = { built = [ "igloo" ]; builtHm = [ "e-hm" "f-igloo-hm" "tux" ]; builtUser = [ "e-user" "f-igloo-user" ]; };
    userKind-include = { built = [ "igloo" ]; builtHm = [ "e-hm" "tux" ]; builtUser = [ "e-user" ]; };
    userKind-nixos = { built = [ "igloo" ]; builtHm = [ "tux" ]; builtUser = [ ]; };
    userKind-homeManager = { built = [ "igloo" ]; builtHm = [ "e" "tux" ]; builtUser = [ ]; };
    userKind-user = { built = [ "igloo" ]; builtHm = [ "tux" ]; builtUser = [ "e" ]; };
    userKind-os = { built = [ "igloo" ]; builtHm = [ "tux" ]; builtUser = [ ]; };
    userKind-nested = { built = [ "igloo" ]; builtHm = [ "e-hm" "f-igloo-hm" "tux" ]; builtUser = [ "e-user" "f-igloo-user" ]; };
    default-include = { built = [ "e-nixos" "e-os" "igloo" ]; builtHm = [ "e-hm" "tux" ]; builtUser = [ "e-user" ]; };
    default-nixos = { built = [ "e" "igloo" ]; builtHm = [ "tux" ]; builtUser = [ ]; };
    default-homeManager = { built = [ "igloo" ]; builtHm = [ "tux" ]; builtUser = [ ]; };
    default-user = { built = [ "igloo" ]; builtHm = [ "tux" ]; builtUser = [ ]; };
    default-os = { built = [ "igloo" ]; builtHm = [ "tux" ]; builtUser = [ ]; };
    default-nested = { built = [ "e-nixos" "e-os" "f-igloo-nixos" "f-igloo-os" "igloo" ]; builtHm = [ "e-hm" "f-igloo-hm" "tux" ]; builtUser = [ "e-user" "f-igloo-user" ]; };
    record-include = { built = [ "e-nixos" "e-os" "igloo" ]; builtHm = [ "tux" ]; builtUser = [ ]; };
    record-nixos = { built = [ "e" "igloo" ]; builtHm = [ "tux" ]; builtUser = [ ]; };
    record-homeManager = { built = [ "igloo" ]; builtHm = [ "tux" ]; builtUser = [ ]; };
    record-user = { built = [ "igloo" ]; builtHm = [ "tux" ]; builtUser = [ ]; };
    record-os = { built = [ "igloo" ]; builtHm = [ "tux" ]; builtUser = [ ]; };
    record-nested = { built = [ "e-nixos" "e-os" "f-igloo-nixos" "f-igloo-os" "igloo" ]; builtHm = [ "tux" ]; builtUser = [ ]; };
    # a user's route into its host's class stays with a user the host does not take content from
    user-route = { built = [ "igloo" ]; builtHm = [ "tux" ]; builtUser = [ ]; };
  };
  program = kernel: name:
    let
      place = b.head (np.splitString "-" name);
      body = effects.${np.last (np.splitString "-" name)};
      policy = p.mkPolicy "effect" (if place == "user" || place == "userKind" then ({ host, user, ... }@c: body c) else ({ host, ... }@c: body c));
      at = q: np.optional (place == q) policy;
      d = (import ../membership/fleet.nix { inherit h kernel; }) {
        hosts.igloo = [ "tux" ];
        hostExtra = _: { igloo = np.optionalAttrs (place == "record") { includes = [ policy ]; }; };
        schema = _: { host.includes = at "hostKind"; user.includes = at "userKind"; };
        transition = false;
        default = { includes = at "default"; };
        aspects = _: {
          igloo = { nixos = mark "igloo"; homeManager = mark "igloo-hm"; includes = at "host"; };
          tux = { nixos = mark "tux"; darwin = mark "routed"; homeManager = mark "tux"; includes = at "user"; };
        };
      };
      c = d.config.igloo;
    in
    {
      built = b.attrNames c.says;
      builtHm = b.attrNames c.home-manager.users.tux.says;
      builtUser = b.attrNames c.users.users.tux;
    };
  cells = kernel: np.mapAttrs (name: expected: { expr = program kernel name; inherit expected; }) den614;
  arm = file: cell: from: to: (cells (h.seedTree "kernel-no-${cell}" (h.root + "/core") file from to)).${cell};
in
cells (h.root + "/core/kernel.nix")
// {
  arm-joined-host = arm "kernel.nix" "host-nixos" "if effects.contributions == [ ] then" "if true then";
  arm-joined-user = arm "kernel.nix" "user-include" "if effects.contributions == [ ] then" "if true then";
  arm-every-class = arm "effects.nix" "host-include" "has = filter (c: aspect ? \${c}) classNames;" "has = filter (c: c == class && aspect ? \${c}) classNames;";
  arm-kept = arm "effects.nix" "host-os" "kept = dest == \"os\";" "kept = false;";
  arm-echoed = arm "effects.nix" "default-homeManager" "&& !(a.d.payload ? module)" "";
  arm-user-route = arm "policy-routes.nix" "user-route" "&& !(row.accepts target) then" "&& false then";
}
