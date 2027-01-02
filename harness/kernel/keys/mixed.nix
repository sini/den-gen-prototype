# One `settings` that holds options and aspects
{ lib }:
let
  say' = s: { nixos.marks = [ s ]; homeManager.marks = [ s ]; };
  m = mods: ask: _: { mod = mods; inherit ask; };
  two = { den.aspects.a = say' "a" // { provides = { x = say' "x"; y = say' "y"; }; z = say' "z"; }; };
  host = { host, ... }: { inherit host; };
  inc = f: ({ den, ... }: { den.aspects.igloo.includes = f den; });
  mixed = { den.aspects.a.settings = { f = lib.mkOption { default = 1; }; b = say' "sb"; }; };
in
{
  mixed-include = m [ mixed (inc (den: [ den.aspects.a.settings.b ])) ] host;
  mixed-exclude = m [ mixed ({ den, ... }: { den.aspects.igloo = { nixos.marks = [ "i" ]; includes = [ den.aspects.a.settings.b ]; excludes = [ den.aspects.a.settings.b ]; }; }) ] host;
  mixed-has = m [ mixed (inc (den: [ den.aspects.a.settings.b { nixos = { host, ... }: { marks = [ (lib.boolToString (host.hasAspect den.aspects.a.settings.b)) ]; }; } ])) ] host;
  mixed-read = m [ mixed (inc (den: [ den.aspects.a ])) ] ({ A, host, ... }: { inherit host; d = A.a.settings.f.default; });
  mixed-two = m [ { den.aspects.a.settings.f = lib.mkOption { default = 1; }; } { den.aspects.a.settings.b = say' "sb"; } ({ den, ... }: { den.aspects.igloo = { nixos.marks = [ "i" ]; includes = [ den.aspects.a.settings.b ]; excludes = [ den.aspects.a.settings.b ]; }; }) ] ({ A, host, ... }: { inherit host; d = A.a.settings.f.default; });
  mixed-itself = m [ { den.aspects.a.settings = say' "s" // { f = lib.mkOption { default = 1; }; }; } ({ den, ... }: { den.aspects.igloo = { nixos.marks = [ "i" ]; includes = [ den.aspects.a.settings ]; excludes = [ den.aspects.a.settings ]; }; }) ] ({ A, host, ... }: { inherit host; d = A.a.settings.f.default; });
  mixed-deep = m [ { den.aspects.a.settings = { o.f = lib.mkOption { default = 1; }; b.c = say' "sc"; }; } ({ den, ... }: { den.aspects.igloo = { nixos.marks = [ "i" ]; includes = [ den.aspects.a.settings.b.c ]; excludes = [ den.aspects.a.settings.b.c ]; }; }) ] ({ A, host, ... }: { inherit host; d = A.a.settings.o.f.default; });
  mixed-reserved = m [ { den.reservedKeys = [ "settings" ]; } mixed ({ den, ... }: { den.aspects.igloo = { nixos.marks = [ "i" ]; includes = [ den.aspects.a.settings.b ]; excludes = [ den.aspects.a.settings.b ]; }; }) ] host;
  reserved-aspect-exclude = m [ { den.reservedKeys = [ "k" ]; den.aspects.a.k.b = say' "kb"; } ({ den, ... }: { den.aspects.igloo = { nixos.marks = [ "i" ]; includes = [ den.aspects.a.k.b ]; excludes = [ den.aspects.a.k.b ]; }; }) ] host;
  set-mixed-class = m [ { den.aspects.a.settings.b.nixos = { lib, ... }: { options.zz = lib.mkOption { default = 1; }; config.marks = [ "opt" ]; }; } (inc (den: [ den.aspects.a.settings.b ])) ] host;
  set-mixed-class-set = m [ { den.aspects.a.settings.b.nixos = { options.zz = lib.mkOption { default = 1; }; config.marks = [ "opt" ]; }; } (inc (den: [ den.aspects.a.settings.b ])) ] host;
  mixed-content-unread = m [ { den.aspects.a.settings = { f = lib.mkOption { default = 1; }; b = { nixos.marks = throw "read"; c = say' "c"; }; }; } (inc (den: [ den.aspects.a.settings.b.c ])) ] host;
  mixed-content-self = m [ ({ den, ... }: { den.aspects.a.settings.b = { nixos.marks = [ (toString (builtins.length (builtins.attrNames den.aspects.a._))) ]; }; den.aspects.igloo.includes = [ den.aspects.a.settings.b ]; }) ] host;
  mixed-module-unread = m [ { den.aspects.a = say' "a" // { settings = { options.f = lib.mkOption { default = 1; }; config.f = throw "read"; }; }; } (inc (den: [ den.aspects.a ])) ] host;
}
