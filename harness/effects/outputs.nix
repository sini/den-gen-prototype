# claims observations. The current winner is not a promise (`contested`, core/kernel.nix).
{
  lib,
  run,
  policy,
  instantiate,
  sys,
}:
let
  shared = [
    "nixosConfigurations"
    "shared"
  ];
  alt = "aarch64-linux";
  one = tag: { system, ... }: [
    (policy.instantiate {
      name = tag;
      inherit system;
      class = "nixos";
      intoAttr = shared;
      instantiate = _: { inherit tag system; };
    })
  ];
  pair =
    a:
    (run {
      policiesDecl = {
        ${a} = one "left";
        b = one "right";
      };
      policyAt.system = [
        a
        "b"
      ];
    }).outputs.nixosConfigurations.shared.tag;
  own =
    (run {
      hostsDecl.${sys} = lib.genAttrs [ "igloo" "iceberg" ] (name: {
        inherit instantiate;
        intoAttr = shared;
      });
      aspects = lib.genAttrs [ "igloo" "iceberg" ] (name: {
        nixos.networking.hostName = name;
      });
    }).outputs.nixosConfigurations.shared.config.networking.hostName;
  both =
    (run {
      hostsDecl = {
        ${sys}.igloo = { inherit instantiate; };
        ${alt}.ice = { inherit instantiate; };
      };
      aspects = {
        igloo = { };
        ice = { };
      };
      policiesDecl.foo = one "both";
      policyAt.system = [ "foo" ];
    }).outputs.nixosConfigurations;
in
{
  "claims-same" = {
    expr = pair "a";
    expected = "right";
  };
  "claims-renamed" = {
    expr = pair "z";
    expected = "left";
  };
  "claims-systems" = {
    expr = map (s: both."shared@${s}".system) [
      sys
      alt
    ];
    expected = [
      sys
      alt
    ];
  };
  "claims-own" = {
    expr = own;
    expected = "igloo";
  };
}
