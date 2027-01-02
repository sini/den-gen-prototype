# The place of a function in what its result's parts are called, as Den prints and asks it: a function written where an
# aspect is declared stands as an unnamed part of that aspect, `role/<anon>:0`.
{ denTest, lib, ... }:
let
  etc = n: { nixos.environment.etc.${n}.text = n; };
  inner = { name = "inner"; } // etc "i";
  bare = etc "u";
  fn = result: { host, ... }: result;
  # Den's own aspects. The unnamed ones stand in the same lists as a configuration's, so a position there counts them
  isDens = i: lib.hasPrefix "den" i || builtins.match "(host|user)/(<anon>:[0-9]+|<policy:.*>)|(insecure|unfree)-predicate(/.*)?" i != null;
  place = i: let m = builtins.match "(default|host|user)/<anon>:[0-9]+(.*)" i; in if m == null then i else "${builtins.head m}/<anon>${lib.last m}";
  # what the host lists beyond Den's and what it answers to a reference written by hand
  read =
    asks: mod:
    denTest (
      { den, ... }:
      let
        has = den.hosts.x86_64-linux.igloo.hasAspect;
      in
      {
        imports = [ (mod den) ];
        den.hosts.x86_64-linux.igloo.users.tux = { };
        expr = {
          listed = lib.sort lib.lessThan (
            map (a: "${place a.identity} ${lib.boolToString a.isNamed}") (builtins.filter (a: !(isDens a.identity)) has.aspects)
          );
          asked = lib.genAttrs asks (
            path:
            let
              steps = lib.splitString "/" path;
            in
            has { name = lib.last steps; meta.aspect-chain = lib.init steps; }
          );
          # every aspect it lists is one it has
          lost = map (a: a.identity) (builtins.filter (a: a ? name && a ? meta && !(has a)) has.aspects);
        };
        expected = null;
      }
    );
  role = [ "role" "role/<anon>:0" "role/inner" "role/<anon>:0/inner" ];
  inRole = asks: value: read asks (den: { den.aspects.igloo.includes = [ den.aspects.role ]; den.aspects.role = value; });
in
{
  flake.tests.functionNames = {
    # the aspect is the function
    role-inner = inRole role (fn (etc "r" // { includes = [ inner bare ]; }));
    role-none = inRole role (fn (etc "r"));
    role-named = inRole (role ++ [ "renamed" "renamed/inner" "role/renamed" "role/renamed/inner" ]) (fn (etc "r" // { name = "renamed"; includes = [ inner bare ]; }));
    role-deep = inRole role (fn { includes = [ { name = "outer"; includes = [ inner bare ]; } { includes = [ inner ]; } ]; });
    role-reference = read role (den: { den.aspects.igloo.includes = [ den.aspects.role ]; den.aspects.role = fn { includes = [ den.aspects.other ]; }; den.aspects.other = fn { includes = [ inner ]; }; });
    # a function inside a function, and beside another
    role-function = inRole role (fn { includes = [ (fn { includes = [ inner bare ]; }) ]; });
    role-function-named = inRole (role ++ [ "role/<anon>:0/mid" "role/<anon>:0/mid/inner" ]) (fn { includes = [ (fn { name = "mid"; includes = [ inner bare ]; }) ]; });
    role-two = inRole role { includes = [ (fn { includes = [ inner ]; }) (fn { includes = [ inner bare ]; }) ]; };
    role-mixed = inRole role { includes = [ inner (fn { includes = [ inner ]; }) bare ]; };
    role-merged = read role (den: { imports = [ { den.aspects.role = fn { includes = [ inner ]; }; } { den.aspects.role = fn { includes = [ bare ]; }; } ]; den.aspects.igloo.includes = [ den.aspects.role ]; });
    role-merged-static = read role (den: { imports = [ { den.aspects.role = fn { includes = [ inner ]; }; } { den.aspects.role = etc "s" // { includes = [ bare ]; }; } ]; den.aspects.igloo.includes = [ den.aspects.role ]; });
    role-in-inline = read [ "igloo/<anon>:0/inner" "igloo/<anon>:0" ] (_: { den.aspects.igloo.includes = [ (fn { includes = [ inner ]; }) ]; });
    role-user = inRole role ({ user, ... }: { includes = [ inner ]; });
    role-host-user = inRole role ({ host, user, ... }: { includes = [ inner bare ]; });
    # elsewhere
    nested = read [ "foo/bar" "foo/bar/inner" "foo/bar/<anon>:0/inner" ] (den: { den.aspects.igloo.includes = [ den.aspects.foo.bar ]; den.aspects.foo.bar = fn { includes = [ inner ]; }; });
    provided = read [ "foo/bar" "foo/bar/inner" "foo/bar/<anon>:0/inner" ] (den: { den.aspects.igloo.includes = [ den.aspects.foo.provides.bar ]; den.aspects.foo.provides.bar = fn { includes = [ inner ]; }; });
    own = read [ "igloo/inner" "igloo/<anon>:0/inner" ] (_: { den.aspects.igloo = fn { includes = [ inner bare ]; }; });
    user = read [ "tux/inner" "tux/<anon>:0/inner" ] (_: { den.aspects.tux = { user, ... }: { includes = [ inner bare ]; }; });
    user-part = read [ "tux/<anon>:0/inner" ] (_: { den.aspects.tux.includes = [ ({ user, ... }: { includes = [ inner bare ]; }) ]; });
    default = read [ ] (_: { den.default.includes = [ (fn { includes = [ inner bare ]; }) ]; });
    default-function = read [ "default/inner" ] (_: { den.default = fn { includes = [ inner bare ]; }; });
    kind = read [ "host/inner" "igloo/<anon>:0/inner" "<anon>:0/inner" ] (_: { den.schema.host.includes = [ (fn { includes = [ inner bare ]; }) ]; });
    kind-static = read [ "host/inner" "inner" ] (_: { den.schema.host.includes = [ inner bare ]; });
    given = read [ "role/to-users" "role/to-users/inner" ] (den: { den.aspects.igloo.includes = [ den.aspects.role ]; den.aspects.role.provides.to-users.includes = [ inner ]; });
    given-inline = read [ "igloo/visible" ] (_: { den.aspects.igloo.includes = [ { name = "visible"; provides.to-users.includes = [ inner ]; } ]; });
    given-unnamed = read [ ] (_: { den.aspects.igloo.includes = [ { provides.to-users.includes = [ inner ]; } ]; });
    kind-both = read [ "host" "default" "user" "igloo" "tux" ] (_: { den.schema.host.includes = [ inner ]; den.default.includes = [ ({ name = "other"; } // etc "o") ]; den.aspects.tux.includes = [ ({ name = "third"; } // etc "t") ]; });
    record = read [ "host/inner" "igloo/inner" ] (_: { den.hosts.x86_64-linux.igloo.includes = [ inner (fn { includes = [ inner ]; }) ]; });
    record-user = read [ "user/inner" "tux/inner" ] (_: { den.hosts.x86_64-linux.igloo.users.tux.includes = [ inner ]; });
    default-named = read [ "ruby" "default/ruby" "ruby/inner" "default/ruby/inner" ] (_: { den.default = fn { name = "ruby"; includes = [ inner ]; }; });
    provided-named = read [ "ruby" "foo/ruby" "foo/ruby/inner" "ruby/inner" "foo/bar" ] (den: { den.aspects.igloo.includes = [ den.aspects.foo.provides.bar ]; den.aspects.foo.provides.bar = fn { name = "ruby"; includes = [ inner ]; }; });
    renamed-shell = read [ "ruby" "ruby/<anon>:0" "role" ] (den: { imports = [ { den.aspects.role = fn { includes = [ inner ]; }; } { den.aspects.role.name = "ruby"; } ]; den.aspects.igloo.includes = [ den.aspects.role ]; });
    default-static-function = read [ "default/inner" ] (_: { imports = [ { den.default = fn { includes = [ inner ]; }; } { den.default.includes = [ bare ]; } ]; });
    provided-static-function = read [ "foo/bar/inner" "foo/bar" ] (den: { imports = [ { den.aspects.foo.provides.bar = fn { includes = [ inner ]; }; } { den.aspects.foo.provides.bar.includes = [ bare ]; } ]; den.aspects.igloo.includes = [ den.aspects.foo.provides.bar ]; });
    merged-reversed = read role (den: { imports = [ { den.aspects.role = etc "s" // { includes = [ bare ]; }; } { den.aspects.role = fn { includes = [ inner ]; }; } ]; den.aspects.igloo.includes = [ den.aspects.role ]; });
    merged-three = read role (den: { imports = [ { den.aspects.role = fn { includes = [ inner ]; }; } { den.aspects.role.includes = [ bare (fn bare) ]; } { den.aspects.role = fn { includes = [ bare ]; }; } ]; den.aspects.igloo.includes = [ den.aspects.role ]; });
    kind-user = read [ ] (_: { den.schema.user.includes = [ ({ user, ... }: { includes = [ inner bare ]; }) ]; });
  };
}
