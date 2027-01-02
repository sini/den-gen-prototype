# a class written in a namespace, as it reads back and as it is delivered
{ lib, ... }:
let
  m = s: { nixos.marks = [ s ]; };
  # a value without what Den sets beside it
  show = v: if lib.isFunction v then "fn:" + builtins.concatStringsSep "," (builtins.attrNames (lib.functionArgs v)) else if builtins.isList v then map show v
    else if builtins.isAttrs v then lib.mapAttrs (_: show) (removeAttrs v [ "__aspectChain" "_file" "_" "provides" "__contentValues" "__providesForwarded" "meta" ]) else v;
  p = mods: { mod = mods ++ [ ({ den, ... }: { den.aspects.igloo.includes = [ (den.ful.eg.demo or { }) ]; }) ];
    ask = { cfg, host, tux, ... }: { h = host; t = tux; r = builtins.toJSON (show cfg.den.ful.eg.demo.nixos); }; };
  d = v: { den.ful.eg.demo = v; };
in {
  one = _: p [ (d { nixos.services.openssh.enable = true; }) ];
  marks = _: p [ (d (m "a")) ];
  two = _: p [ (d (m "a")) (d { nixos.services.x = 1; }) ];
  two-same = _: p [ (d (m "a")) (d (m "b")) ];
  two-deep = _: p [ (d { nixos.a.b.c = 1; }) (d { nixos.a.b.d = 2; nixos.marks = [ "k" ]; }) ];
  three = _: p [ (d (m "a")) (d (m "b")) (d (m "c")) ];
  fn = _: p [ (d { nixos = { host, ... }: { marks = [ host.name ]; }; }) ];
  fn-config = _: p [ (d { nixos = { config, lib, ... }: { marks = [ "cf" ]; }; }) ];
  fn-two = _: p [ (d { nixos = { host, ... }: { marks = [ host.name ]; }; }) (d (m "a")) ];
  list = _: p [ (d { nixos = [ { marks = [ "l1" ]; } { marks = [ "l2" ]; } ]; }) ];
  list-two = _: p [ (d { nixos = [ { marks = [ "l1" ]; } ]; }) (d (m "a")) ];
  on = _: p [ (d { nixos = lib.mkIf true { marks = [ "i" ]; }; }) ];
  off-two = _: p [ (d { nixos = lib.mkIf false { marks = [ "i" ]; }; }) (d (m "a")) ];
  on-two = _: p [ (d { nixos = lib.mkIf true { marks = [ "i" ]; }; }) (d (m "a")) ];
  force = _: p [ (d { nixos = lib.mkForce { marks = [ "f" ]; }; }) (d (m "a")) ];
  force-in = _: p [ (d { nixos.marks = lib.mkForce [ "f" ]; }) (d (m "a")) ];
  merge = _: p [ (d { nixos = lib.mkMerge [ { marks = [ "x" ]; } { marks = [ "y" ]; } ]; }) ];
  merge-in = _: p [ (d { nixos.marks = lib.mkMerge [ [ "x" ] [ "y" ] ]; }) ];
  before = _: p [ (d { nixos = lib.mkBefore { marks = [ "x" ]; }; }) ];
  module = _: p [ (d { nixos = { imports = [ { marks = [ "im" ]; } ]; config.marks = [ "c" ]; }; }) ];
  options = _: p [ (d { nixos.options.foo = lib.mkOption { default = 1; }; }) ];
  nested = _: { mod = [ { den.ful.eg.a.b.nixos.marks = [ "n" ]; } ({ den, ... }: { den.aspects.igloo.includes = [ den.ful.eg.a.b ]; }) ]; ask = { cfg, host, ... }: { h = host; r = builtins.toJSON (show cfg.den.ful.eg.a.b.nixos); }; };
  provided = _: { mod = [ { den.ful.eg.a.provides.b.nixos.marks = [ "n" ]; } ({ den, ... }: { den.aspects.igloo.includes = [ den.ful.eg.a.provides.b ]; }) ]; ask = { cfg, host, ... }: { h = host; r = builtins.toJSON (show cfg.den.ful.eg.a.provides.b.nixos); }; };
  home = _: { mod = [ { den.ful.eg.demo.homeManager.marks = [ "hm" ]; } ({ den, ... }: { den.aspects.tux.includes = [ den.ful.eg.demo ]; }) ]; ask = { cfg, tux, ... }: { t = tux; r = builtins.toJSON (show cfg.den.ful.eg.demo.homeManager); }; };
  throwing-beside = _: { mod = [ (d { nixos.marks = [ "a" ]; homeManager = throw "unread"; }) ]; ask = { cfg, ... }: { r = builtins.toJSON cfg.den.ful.eg.demo.nixos.marks; }; };
  reused = _: p [ (d (m "a")) ({ den, ... }: { den.aspects.igloo.nixos = den.ful.eg.demo.nixos; }) ];
  reused-two = _: p [ (d (m "a")) (d { nixos.services.x = 1; }) ({ den, ... }: { den.aspects.igloo.nixos = den.ful.eg.demo.nixos; }) ];
  sub = _: p [ (d { nixos.home-manager.users.tux.marks = [ "s" ]; }) ({ den, ... }: { den.aspects.tux.homeManager.marks = den.ful.eg.demo.nixos.home-manager.users.tux.marks; }) ];
  aspect = _: { mod = [ { den.aspects.demo = m "a"; } { den.aspects.demo.nixos.services.x = 1; } ({ den, ... }: { den.aspects.igloo.includes = [ den.aspects.demo ]; }) ]; ask = { cfg, host, ... }: { h = host; r = builtins.toJSON (show cfg.den.aspects.demo.nixos); }; };
  aspect-same = _: { mod = [ { den.aspects.demo = m "a"; } { den.aspects.demo = m "b"; } ({ den, ... }: { den.aspects.igloo.includes = [ den.aspects.demo ]; }) ]; ask = { cfg, host, ... }: { h = host; r = builtins.toJSON (show cfg.den.aspects.demo.nixos); }; };

  space = _: { mod = [ ({ inputs, ... }: { imports = [ (inputs.den.namespace "eg" true) ]; }) (d (m "a")) (d { nixos.services.x = 1; }) ({ den, __findFile, ... }: { _module.args.__findFile = den.lib.__findFile; den.aspects.igloo.includes = [ <eg/demo> ]; }) ];
    ask = { cfg, host, lib, ... }: { h = host; r = builtins.toJSON (show cfg.flake.denful.eg.demo.nixos); b = builtins.toJSON (show (cfg.den.lib.__findFile null "eg/demo").nixos.marks); }; };
  # what another flake publishes of two definitions, beside one more
  again = { api, ... }: let other = (lib.evalModules { specialArgs.inputs = { nixpkgs = { inherit lib; outPath = ""; legacyPackages = { }; }; den = api; self = { }; }; modules = [ api.flakeModule (api.namespace "eg" true) (d (m "o1")) (d (m "o2")) ]; }).config.flake.denful.eg; in { mod = [ ({ inputs, ... }: { imports = [ (inputs.den.namespace "eg" [ true { denful.eg.demo = other.demo; } ]) ]; }) (d (m "l")) ({ den, ... }: { den.aspects.igloo.includes = [ den.ful.eg.demo ]; }) ];
    ask = { cfg, host, lib, ... }: { h = host; m = builtins.toJSON (show cfg.flake.denful.eg.demo.nixos.marks); }; };
  imported = _: p [ (d (m "a")) (d (m "b")) ({ den, ... }: { den.aspects.igloo.nixos.imports = [ den.ful.eg.demo.nixos ]; }) ];
  aspect-reused = _: { mod = [ { den.aspects.demo = m "a"; } { den.aspects.demo = m "b"; } ({ den, ... }: { den.aspects.igloo.nixos = den.aspects.demo.nixos; }) ]; ask = { cfg, host, ... }: { h = host; }; };
  aspect-imported = _: { mod = [ { den.aspects.demo = m "a"; } { den.aspects.demo = m "b"; } ({ den, ... }: { den.aspects.igloo.nixos.imports = [ den.aspects.demo.nixos ]; }) ]; ask = { cfg, host, ... }: { h = host; }; };
  aspect-edited = _: { mod = [ { den.aspects.demo = m "a"; } { den.aspects.demo = m "b"; } ({ den, ... }: { den.aspects.igloo.includes = [ (den.aspects.demo // { homeManager = { }; }) ]; }) ]; ask = { cfg, host, ... }: { h = host; }; };
  aspect-fn = _: { mod = [ { den.aspects.demo.nixos = { host, ... }: { marks = [ host.name ]; }; } { den.aspects.demo = m "b"; } ({ den, ... }: { den.aspects.igloo.includes = [ (den.aspects.demo // { homeManager = { }; }) ]; }) ]; ask = { cfg, host, ... }: { h = host; r = builtins.toJSON (show cfg.den.aspects.demo.nixos); }; };
}
