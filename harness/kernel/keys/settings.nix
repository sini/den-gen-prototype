# The core's own options of a host (`den:settings`), which Den has not: each value, by what a declaration or a definition may be
{ lib }:
let
  o = type: default: lib.mkOption { inherit type default; }; t = lib.types;
  p = decl: host: read: _: { mod = [ { den.aspects.web."den:settings" = decl; den.hosts.x86_64-linux.igloo.settings = host; } ({ den, ... }: { den.aspects.igloo.nixos = { host, ... }: { marks = [ (builtins.toJSON (read host.settings)) ]; }; }) ]; ask = { host, ... }: { inherit host; }; };
  w = s: s.web;
in
{
  typed = p { port = o t.int 80; } { web.port = 81; } w;
  default = p { port = o t.int 80; } { } w;
  none = p { port = o t.int 80; } { web = { }; } w;
  lists = p { l = o (t.listOf t.str) [ "d" ]; } { web.l = [ "a" "b" ]; } w;
  submodule = p { s = o (t.attrsOf (t.submodule { options.n = o t.int 1; })) { }; } { web.s.x = { }; web.s.y.n = 2; } w;
  module = p { options.port = o t.int 80; config.port = lib.mkDefault 82; } { } w;
  module-over = p { options.port = o t.int 80; config.port = lib.mkDefault 82; } { web.port = 83; } w;
  imports = p { imports = [ { options.a = o t.int 1; } { config.a = 4; } ]; } { } w;
  function = p ({ config, lib, ... }: { options.a = o t.int 1; options.b = o t.int 0; config.b = config.a + 1; }) { web.a = 5; } w;
  force = p { a = o t.int 1; } { web = lib.mkMerge [ { a = 2; } { a = lib.mkForce 3; } ]; } w;
  if- = p { a = o t.int 1; b = o t.int 1; } { web = lib.mkIf true { a = lib.mkIf false 2; b = lib.mkIf true 2; }; } w;
  merge-lists = p { l = o (t.listOf t.int) [ ]; } { web.l = lib.mkMerge [ (lib.mkAfter [ 3 ]) [ 2 ] (lib.mkBefore [ 1 ]) ]; } w;
  either = p { e = o (t.either t.int (t.enum [ "x" ])) "x"; } { web.e = 3; } w;
  nullor = p { e = o (t.nullOr t.path) null; } { } w;
  coerced = p { e = o (t.coercedTo t.int toString t.str) "z"; } { web.e = 3; } w;
  apply = p { e = lib.mkOption { type = t.int; default = 1; apply = x: x * 10; }; } { web.e = 3; } w;
  read-only = p { e = lib.mkOption { type = t.int; readOnly = true; default = 1; }; } { } w;
  freeform = p { freeformType = t.attrsOf t.int; options.a = o t.int 1; config = { }; } { web.z = 3; } w;
  deferred = p { e = o t.deferredModule { }; } { web.e.x = 1; } (s: builtins.attrNames s.web.e);
  package = p { e = o t.anything { }; } { web.e = { a = [ 1 ]; b.c = "x"; }; } w;
  renamed = p { imports = [ (lib.mkRenamedOptionModule [ "old" ] [ "new" ]) ]; options.new = o t.int 1; options.warnings = o (t.listOf t.str) [ ]; } { web.old = 7; } (s: s.web.new);
  nested = _: { mod = [ { den.aspects.web.deep."den:settings".a = o t.int 1; den.aspects.web."den:settings".b = o t.int 2; den.hosts.x86_64-linux.igloo.settings.web.deep.a = 9; den.aspects.igloo.nixos = { host, ... }: { marks = [ (builtins.toJSON host.settings) ]; }; } ]; ask = { host, ... }: { inherit host; }; };
  two-lines = p { options.l = o t.lines ""; config.l = "a"; } { web.l = "b"; } w;
  two-foreign = p { options.e = o (lib.mkOptionType { name = "mine"; check = builtins.isInt; merge = _: ds: lib.foldl' (a: d: a + d.value) 0 ds; }) 0; config.e = 1; } { web.e = 2; } w;
  two-attrs = p { options.e = o (t.attrsOf (t.listOf t.int)) { }; config.e.x = [ 1 ]; } { web.e = { x = [ 2 ]; y = [ 3 ]; }; } w;
  two-forced = p { options.e = o t.int 0; config.e = lib.mkForce 1; } { web.e = 2; } w;
  two-submodule = p { options.e = o (t.submodule { options.n = o t.int 1; options.m = o (t.listOf t.int) [ ]; }) { }; config.e.m = [ 1 ]; } { web.e = { n = 4; m = [ 2 ]; }; } w;
}
