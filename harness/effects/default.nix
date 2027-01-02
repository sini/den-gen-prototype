# Reuse the five Den #868 declarations. The fixture's deconstructed imports supply the same
# policy definitions to the native core, which owns activation and delivery.
{
  h,
  core ? h.root + "/core/kernel.nix",
}:
let
  lib = h.np;
  gen = h.r;
  policy = (import ../../core/effects.nix).policy;
  free.config._module.freeformType = lib.types.lazyAttrsOf lib.types.anything;
  instantiate =
    args:
    lib.evalModules {
      modules = args.modules ++ [
        free
        {
          options.networking.firewall.allowedTCPPorts = lib.mkOption {
            type = lib.types.listOf lib.types.int;
            default = [ ];
          };
          options.items = lib.mkOption {
            type = lib.types.listOf lib.types.int;
            default = [ ];
          };
          options.users.users = lib.mkOption {
            type = lib.types.attrsOf (lib.types.submodule free);
            default = { };
          };
        }
      ];
      specialArgs.pkgs.fish = "/pkgs/fish";
    };
  sys = "x86_64-linux";
  defs = value: [
    {
      file = "<effect-cell>";
      inherit value;
    }
  ];
  run =
    args:
    import core (
      {
        inherit gen lib;
        registries.hosts = defs { ${sys}.igloo = { inherit instantiate; }; };
        aspects = defs (args.aspects or { igloo = { }; });
      }
      // (removeAttrs args [
        "hostsDecl"
        "aspects"
      ])
      // lib.optionalAttrs (args ? hostsDecl) {
        registries.hosts = defs args.hostsDecl;
      }
    );
  at = result: result.outputs.nixosConfigurations.igloo.config;
  names = x: builtins.mapAttrs (k: _: k) x;
  denTest =
    f:
    let
      den = {
        lib = { inherit policy; };
        policies = names defs;
      };
      fixture = f {
        inherit den lib;
        igloo = at result;
      };
      d = (builtins.elemAt fixture.imports 1).den;
      defs = d.policies;
      result = run {
        policiesDecl = defs;
        policyAt.host = d.schema.host.includes;
      };
    in
    {
      inherit (fixture) expr expected;
    };
  twin =
    flags:
    let
      q = import ./requests.nix (flags // { inherit policy lib; });
      result = run {
        hostsDecl.${sys}.igloo = {
          inherit instantiate;
          users.tux = {
            userName = "login";
          };
        };
        policiesDecl = q.policies;
        policyBindsDecl.publish = [ "networks" ];
        policyAt = { inherit (q) host user; };
        aspects = {
          igloo.nixos = q.module;
          tux = { };
        };
      };
    in
    {
      expr = q.view (at result);
      expected = {
        tags = [
          22
          443
        ];
        login = "login";
        networks = "lan-igloo";
      };
    };
  table = (import ./issue-868.nix { inherit denTest; }).flake.tests.deadbugs.issue-868-probe;
  mk = x: { host, ... }: [
    (policy.provide {
      receiver = host;
      class = host.class;
      module.items = [ x ];
    })
  ];
  helper =
    p: q: reverse: value:
    let
      regs = [
        p
        p
        q
      ];
    in
    lib.sort lib.lessThan
      (at (run {
        policiesDecl = {
          ${p} = mk 1;
          ${q} = mk value;
        };
        policyAt.host = if reverse then lib.reverseList regs else regs;
      })).items;
in
table
// import ./at.nix {
  inherit
    gen
    lib
    run
    policy
    instantiate
    sys
    ;
}
// import ./outputs.nix {
  inherit
    lib
    run
    policy
    instantiate
    sys
    ;
}
// import ./custom.nix {
  inherit
    lib
    run
    policy
    instantiate
    sys
    defs
    ;
}
// {
  repeated = {
    expr =
      (at (run {
        policiesDecl.twice =
          { host, ... }:
          let
            one = builtins.head (mk 1 { inherit host; });
          in
          [
            one
            one
          ];
        policyAt.host = [
          "twice"
          "twice"
        ];
      })).items;
    expected = [
      1
      1
    ];
  };
  reversedHelper = {
    expr = helper "a" "b" true 2;
    expected = [
      1
      2
    ];
  };
  forward = twin { };
  reverse = twin { reverse = true; };
  renamedTwin = twin { rename = true; };
  helper = {
    expr = helper "a" "b" false 2;
    expected = [
      1
      2
    ];
  };
  renamed = {
    expr = helper "z" "b" true 2;
    expected = [
      1
      2
    ];
  };
  equal = {
    expr = helper "a" "b" true 1;
    expected = [
      1
      1
    ];
  };
}
