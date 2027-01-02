# The cells' fleet builder: a declaration in, the kernel's result out. Hosts are light evaluations (no nixpkgs
# module set), so a cell reads the kernel and not NixOS.
{ h, membershipPath ? "${h.root}/core/membership.nix", excludesPath ? "${h.root}/core/excludes.nix", kernel ? null }:
let
  np = h.np;
  build = import ./build.nix { inherit h; membership = membershipPath; excludes = excludesPath; };
  freeform = { config._module.freeformType = np.types.lazyAttrsOf np.types.raw; };
  says = { options.says = np.mkOption { type = np.types.lazyAttrsOf np.types.raw; default = { }; }; };
  light = extra: { modules, ... }: np.evalModules { modules = modules ++ [ freeform says ] ++ extra; };
  hmStub.options.home-manager.users = np.mkOption { default = { };
    type = np.types.attrsOf (np.types.submoduleWith { modules = [ freeform says ]; }); };
  defs = value: [ { file = "fleet.nix"; inherit value; } ];
  sys = "x86_64-linux";
in
# `aspects` is a function of the evaluated tree, so a module can name an aspect by value, as Den's docs do. `schema` is
# one too, and `aspects` may also take the kernel's result. `hosts.<name>` lists the host's users.
{ hosts, aspects, homes ? [ ], hostExtra ? (_: { }), schema ? (_: { }), attributes ? { }, default ? null, accepting ? true }:
let
  den = import (if kernel == null then build.kernel else kernel) {
    gen = h.r;
    lib = np;
    env = {
      nixosSystem = light [ { options.users.users = np.mkOption { type = np.types.attrsOf (np.types.lazyAttrsOf np.types.raw); default = { }; }; } ];
      homeManagerConfiguration = light [ ];
      homeManagerModules.nixos = hmStub;
      pkgsFor = _: { };
    };
    schema = [ { file = "harness"; value.user.classes = np.mkDefault [ "homeManager" ]; } { file = "fleet.nix"; value = schema den.aspects; } ]
      ++ np.optional accepting { file = "harness"; value.host.includes = [ den.batteries.user-aspects den.batteries.mutual-provider ]; };
    registries = {
      hosts = defs { ${sys} = np.mapAttrs (n: users: { users = np.genAttrs users (_: { }); } // (hostExtra den.aspects).${n} or { }) hosts; };
      homes = defs { ${sys} = np.genAttrs homes (_: { }); };
    };
    aspects = defs (let a = aspects den.aspects; in if builtins.isFunction a then a den else a);
    attributes = defs attributes;
    default = np.optionals (default != null) (defs default);
  };
in
den // {
  config = np.mapAttrs (_: s: s.config) (den.outputs.nixosConfigurations or { });
  home = np.mapAttrs (_: s: s.config) (den.outputs.homeConfigurations or { });
  # a cell may name an aspect by its key; the kernel itself takes values only
  ask = kind: path: let
    q = den.graph.hasAspect "${kind}/${sys}/${path}";
    value = r: if builtins.isString r then np.attrByPath (np.splitString "/" r) r den.aspects else r;
  in q // { __functor = _: r: q (value r); forClass = c: r: q.forClass c (value r); forAnyClass = r: q.forAnyClass (value r); strict = q; };
}
