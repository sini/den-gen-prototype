# what a host provides to its users as a function without a name
{ denTest, lib, ... }:
let
  cell = give: denTest ({ den, igloo, ... }: let h = u: lib.concatStringsSep " " (map (lib.removePrefix "x-") (builtins.filter (lib.hasPrefix "x-") igloo.home-manager.users.${u}.home.sessionPath)); in {
    den.hosts.x86_64-linux.igloo.users = { tux.classes = [ "homeManager" ]; amy.classes = [ "homeManager" ]; };
    den.default.homeManager.home.stateVersion = "25.11"; den.default.nixos.system.stateVersion = "25.11";
    den.aspects.shared.provides.to-users = give; den.aspects.igloo.includes = [ den.aspects.shared ];
    expr = { tux = h "tux"; amy = h "amy"; }; expected = { tux = "a"; amy = "a"; };
  });
  c = { home.sessionPath = [ "x-a" ]; };
  # a function of an aspect that provides to others itself: refused by name, whatever it asks for
  gives = f: denTest ({ den, igloo, ... }: { den.hosts.x86_64-linux.igloo.users.tux.classes = [ "homeManager" ]; den.default.homeManager.home.stateVersion = "25.11"; den.default.nixos.system.stateVersion = "25.11";
    den.aspects.f = f { provides.to-users.homeManager = c; }; den.aspects.igloo.includes = [ den.aspects.f ]; expr = builtins.filter (lib.hasPrefix "x-") igloo.home-manager.users.tux.home.sessionPath; expected = [ "x-a" ]; });
in { flake.tests.c3 = { gives-named = gives (v: { host, ... }: v); gives-bare = gives (v: _: v); gives-dots = gives (v: { ... }: v); plain = cell { homeManager = c; }; fn = cell (_: { homeManager = c; }); fn-class = cell (_: { homeManager = _: c; }); plain-class = cell { homeManager = _: c; }; host = cell ({ host, ... }: { homeManager = _: c; }); user = cell ({ user, ... }: { homeManager = _: c; }); dots = cell ({ ... }: { homeManager = c; }); }; }
