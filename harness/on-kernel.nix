# A cell written for the prototype's arguments (core/den-core.nix), run on core/kernel.nix: the same declarations, each
# handed over as one raw definition. What the kernel has no argument for refuses by name.
{ h, kernel ? h.root + "/core/kernel.nix" }:
args:
let
  np = h.np;
  defs = value: [ { file = "cell"; inherit value; } ];
  # a forward is stated on its entity
  forwards = map (f: f // { node = if builtins.isAttrs f.node then "${f.node.kind}/${f.node.system}/${f.node.name}" else f.node; }) (args.forwardsDecl or [ ]);
  flat = kind: np.mapAttrs (sys: np.mapAttrs (n: d: removeAttrs d [ "fields" ] // d.fields or { }
    // (let own = builtins.filter (f: f.node == "${kind}/${sys}/${n}") forwards; in
      np.optionalAttrs (own != [ ]) { includes = [ { "den:forwards" = map (f: removeAttrs f [ "node" ]) own; } ]; })));
  known = [ "lib" "A" "M" "R" "Dl" "B" "H" "P" "S" "graph" "terminalOf" "pkgsFor" "classesDecl" "hostsDecl" "homesDecl" "aspects" "forwardsDecl" "policiesDecl" "usersDecl" "userSchema" "channelsDecl" "hmLib" "hmNixosModule" ];
  unknown = np.subtractLists known (builtins.attrNames args);
  empty = n: if (args.${n} or { }) == { } || (args.${n} or [ ]) == [ ] then true else throw "on-kernel: `${n}` is not an argument of the kernel";
  den = import kernel ({
    gen = h.r;
    inherit (args) lib;
    # the fixtures acknowledge Den's migration, on both sides
    transition = false;
    env = {
      inherit (args) pkgsFor;
      nixosSystem = throw "nixosSystem not in this cell";
      homeManagerModules = { darwin = { }; nixos = if args.hmNixosModule or null == null then { } else args.hmNixosModule; };
    } // np.optionalAttrs (args.hmLib or null != null) { inherit (args.hmLib) homeManagerConfiguration; };
    schema = defs { user = args.userSchema or { }; };
    registries = {
      hosts = defs (flat "host" args.hostsDecl);
      homes = defs (flat "home" (args.homesDecl den.outputs));
      users = defs (args.usersDecl or { });
    };
    aspects = defs args.aspects;
    classes = defs args.classesDecl;
    attributes = defs (np.mapAttrs (_: a: removeAttrs a [ "wrap" ]) (args.channelsDecl or { }));
  });
in
assert np.assertMsg (unknown == [ ]) "on-kernel: unknown arguments ${toString unknown}";
assert empty "policiesDecl";
den // { config = den.outputs; }
