# What the guard of a route may answer: yes or no, or a function of the content (`lib.mkIf condition`), as that of a forward
{ lib, ... }:
let
  G = {
    yes = _: true; no = _: false; here = { options, ... }: options ? marks; absent = { options, ... }: options ? nothere;
    wrapped = _: lib.mkIf true; off = _: lib.mkIf false; config = { config, ... }: lib.mkIf config.on; merged = _: c: lib.mkMerge [ (lib.mkIf false c) (lib.mkIf true c) ]; text = _: "s"; deeper = _: _: lib.mkIf true;
  };
  base = { den.classes.src.description = "s"; den.aspects.igloo.nixos.on = true; };
  ask = { out, host, ... }: { h = if (builtins.tryEval host).success then host + " " + builtins.toJSON (out.sub.v or null) else "refused"; };
  route = more: g: _: { inherit ask; mod = [ base { den.aspects.igloo.src = if more ? path then { v = [ "r" ]; } else { marks = [ "r" ]; }; } ({ den, ... }: {
    den.policies.pr = { host, ... }: [ (den.lib.policy.route ({ fromClass = "src"; intoClass = "nixos"; path = [ ]; guard = g; } // more)) ]; den.schema.host.includes = [ den.policies.pr ]; }) ]; };
in lib.concatMapAttrs (n: g: { "flat-${n}" = route { } g; "adapted-${n}" = route { adaptArgs = a: a; } g; }) G // lib.concatMapAttrs (n: g: { "path-${n}" = route { path = [ "sub" ]; } g; }) (removeAttrs G [ "no" "absent" "off" ])
