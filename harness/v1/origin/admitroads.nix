{denTest,inputs,lib,...}:
let
 roads=["battery" "account" "include" "provide" "route" "nested" "when" "tohosts" "copy" "renamed" "mapped" "overlay" "factory" "file" "local" "external" "keys" "other"];
 mk=road: rule: denTest ({den,igloo,...}: let
  api=den.lib.policy;
  mark=text: {environment.etc.road.text=text;};
  emit=text: {host,user,...}: [(api.provide {class="nixos";receiver=host;module=mark text;})];
  orig=den.policies.x;
  p=if road=="local" then den.aspects.tux.policies.x else orig;
  sent={external=inputs.roadsource.register denTest;when=api.when (_: true) p;copy=p // {fn=emit "copy";};renamed=p // {name="y";};
    mapped=builtins.mapAttrs (_: x: x) p;overlay=p // {extra=true;};
    factory=api.mkPolicy "x" (emit "factory");file=import ../roadfile.nix p (emit "file");nested=den.policies.outer;
  }.${road} or p;
  battery=road=="battery" || road=="tohosts";
  token=if battery then (if road=="battery" then den.batteries.user-aspects else den.batteries.mutual-provider) else if road=="account" then den.policies.user-to-host else if road=="other" then den.policies.y else p;
 in {
  den.hosts.x86_64-linux.igloo.users.tux={};
  den.policies.x=if road=="include" then ({host,user,...}: [(api.include.at host {nixos=mark "include";})]) else if road=="route" then ({host,user,...}: [(api.route {fromClass="parcel";intoClass="nixos";receiver=host;intoPath=[];})]) else emit "real";
  den.policies.y=emit "other";
  den.policies.outer={host,user,...}: [(api.include {includes=[p];})];
  den.aspects.tux.policies.x=emit "local";
  den.schema.host.includes=lib.optional battery token;
  den.classes.parcel.description="probe";
  den.aspects.tux.parcel=mark "route";
  den.aspects.tux.user.description="account";
  den.aspects.tux.includes=lib.optional (!battery && road!="account") sent;
  imports=lib.optional (road=="battery") {den.aspects.tux.nixos=mark "battery";} ++ lib.optional (road=="tohosts") {den.aspects.tux.provides.to-hosts.nixos=mark "tohosts";};
  den.aspects.igloo.admits=if rule=="deny" then {deny=[token];} else if rule=="allow" then {default="deny";allow=[token];} else {};
  expr=if road=="keys" then [ (builtins.attrNames orig) (builtins.attrNames den.aspects.tux.policies.x) ] else if road=="account" then igloo.users.users.tux.description or "-" else igloo.environment.etc.road.text or "-";
  expected=null;
 });
in {flake.tests.admitroads=lib.listToAttrs (lib.concatMap (r: map (s: lib.nameValuePair (r+"-"+s) (mk r s)) ["open" "deny" "allow"]) roads);}
