# The cost fixture: N hosts, one user each, 20 aspects a host in four roles, five of them functions of the host, three a
# user. Every arm forces the same content on every host; an arm differs only in what it asks or excludes.
#   hooked     nothing asked, nothing excluded
#   ask1/ask10 one or ten questions a host (class1: by forClass)        user1    one question asked by the user's module
#   first      only the first host asks once      gone     one aspect excluded on every host, nothing asked
#   gone1      the same, on the first host only   gone4  four aspects there; goneFn  one that is a function
#   call1      a battery call excluded by the first host's own aspect, which every host includes in a role; callRole  the
#              same, excluded by a role that only the first host includes
#   part1      the first host alone includes a part written in place that provides to its users; partAll  every host does
#   attrs      an attribute is declared and every host has a value; attrsRead  a module of each host reads it, and one that its
#              user's module imports
{ h }:
let
  np = h.np;
  hostsOf = n: map (i: "h${np.fixedWidthNumber 2 i}") (np.range 1 n);
  names = map (i: "a${np.fixedWidthNumber 2 i}") (np.range 0 19);
  arm = { kernel ? null, classOnly ? false, ask ? (_: 0), askUser ? false, hostExcludes ? null, only ? null, calls ? false, byHost ? false, byRole ? false, partOn ? (_: false), declares ? false, reads ? false }: n:
    let
      call = i: { name = "call-${i}"; meta.denOf = { of = "aspects:den:batteries:call"; id = i; once = false; }; nixos."call-${i}" = true; };
      also = np.optionals calls [ (call "x") (call "y") ];
      f = (import ./fleet.nix { inherit h kernel; }) {
        hosts = np.genAttrs (hostsOf n) (_: [ "tux" ]);
        attributes = np.optionalAttrs declares { ports = { }; };
        hostExtra = den: np.optionalAttrs (only != null) { h01.excludes = map (a: den.${a}) only; };
        schema = den: np.optionalAttrs (hostExcludes != null) { host.excludes = map (a: den.${a}) hostExcludes; };
        aspects = den: np.genAttrs (hostsOf n) (x: { includes = [ "r0" "r1" "r2" "r3" "probe" ] ++ also ++ np.optional (byRole && x == "h01") "cutting" ++ np.optional (partOn x) { provides.to-users.homeManager.part = true; }; } // np.optionalAttrs (byHost && x == "h01") { excludes = [ (call "x") ]; } // np.optionalAttrs declares { ports = 1; } // np.optionalAttrs reads { nixos = { ports, ... }: { hostPorts = ports; }; })
          // np.optionalAttrs byRole { cutting = { includes = [ (call "x") ]; excludes = [ (call "x") ]; }; }
          // np.genAttrs [ "r0" "r1" "r2" "r3" ] (r: { includes = builtins.filter (a: np.mod (np.toIntBase10 (np.removePrefix "a" a)) 4 == np.toInt (np.removePrefix "r" r)) names; })
          // np.genAttrs names (a: if np.hasSuffix "5" a || np.hasSuffix "0" a || a == "a07" then { host, ... }: { nixos.${a} = host.name; } else { nixos.${a} = true; })
          // {
            probe.nixos = { host, ... }: { says = builtins.listToAttrs (map (i: { name = "q${toString i}"; value = (if classOnly then host.hasAspect.forClass "nixos" else host.hasAspect) den.${builtins.elemAt names i}; }) (np.range 0 (ask host.name - 1))) // { base = host.name; }; };
            tux = { includes = [ "u1" "u2" "asks" ]; } // np.optionalAttrs declares { ports = 2; } // np.optionalAttrs reads { nixos.imports = [ ({ ports, ... }: { userPorts = ports; }) ]; };
            u1.homeManager.u1 = true; u2.homeManager.u2 = true;
            asks.homeManager = { user, ... }: { says = if askUser then { q0 = user.hasAspect den.u1; } else { q0 = true; }; };
          };
      };
      read = c: np.optionals reads [ c.hostPorts c.userPorts ] ++ [ (map (a: c.${a} or null) names) c.says c.home-manager.users.tux.says c.home-manager.users.tux.u1 ];
      r = map (x: read f.config.${x}) (hostsOf n);
    in
    builtins.deepSeq r (builtins.length r);
in
builtins.mapAttrs (_: a: np.genAttrs' [ 1 8 32 ] (n: np.nameValuePair "n${toString n}" (a n))) {
  hooked = arm { };
  ask1 = arm { ask = _: 1; };
  ask10 = arm { ask = _: 10; };
  class1 = arm { ask = _: 1; classOnly = true; };
  user1 = arm { askUser = true; };
  first = arm { ask = x: if x == "h01" then 1 else 0; };
  gone = arm { hostExcludes = [ "a01" ]; };
  gone1 = arm { only = [ "a01" ]; };
  gone4 = arm { only = [ "a01" "a02" "a03" "a04" ]; };
  goneFn = arm { only = [ "a05" ]; };
  call0 = arm { calls = true; };
  call1 = arm { calls = true; byHost = true; };
  callRole = arm { calls = true; byRole = true; };
  part1 = arm { partOn = x: x == "h01"; };
  partAll = arm { partOn = _: true; };
  attrs = arm { declares = true; };
  attrsRead = arm { declares = true; reads = true; };
}
