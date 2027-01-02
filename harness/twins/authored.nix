# What an aspect is called, as Den prints it: the identities an entity lists, and `meta.aspect-chain` as it reads back.
{ denTest, lib, ... }:
let
  etc = n: { nixos.environment.etc.${n}.text = n; };
  # what the host lists beyond its own aspect and Den's
  listed =
    mod:
    denTest (
      { den, ... }:
      {
        imports = [ (mod den) ];
        den.hosts.x86_64-linux.igloo.users.tux = { };
        expr = lib.sort lib.lessThan (
          lib.unique (
            map (a: "${a.identityKey} ${lib.boolToString a.isNamed}") (
              builtins.filter (a: !(builtins.elem a.identity [ "igloo" "tux" "default" "host" "user" ]) && !(lib.hasPrefix "den/" a.identity)) den.hosts.x86_64-linux.igloo.hasAspect.aspects
            )
          )
        );
        expected = null;
      }
    );
  chain =
    mod: read:
    denTest (
      { den, ... }:
      {
        imports = [ (mod den) ];
        expr = let a = read den.aspects; in { inherit (a) name; chain = a.meta.aspect-chain or null; };
        expected = null;
      }
    );
  put = includes: { den.aspects.igloo.includes = includes; };
in
{
  flake.tests.authored = {
    inline-named = listed (_: put [ ({ name = "visible"; } // etc "a") ]);
    inline-unnamed = listed (_: put [ (etc "a") (etc "b") ]);
    inline-mixed = listed (_: put [ ({ name = "visible"; } // etc "a") (etc "b") ]);
    inline-nested = listed (_: put [ { name = "outer"; includes = [ ({ name = "inner"; } // etc "a") (etc "b") ]; } ]);
    unnamed-nested = listed (_: put [ { includes = [ ({ name = "inner"; } // etc "a") (etc "b") ]; } ]);
    in-role = listed (den: { den.aspects.igloo.includes = [ den.aspects.role ]; den.aspects.role.includes = [ ({ name = "visible"; } // etc "a") (etc "b") ]; });
    in-renamed = listed (den: { den.aspects.igloo.includes = [ den.aspects.role ]; den.aspects.role = { name = "renamed"; includes = [ ({ name = "visible"; } // etc "a") (etc "b") ]; }; });
    provided = listed (den: { den.aspects.igloo.includes = [ den.aspects.foo.provides.bar ]; den.aspects.foo.provides.bar = etc "a"; });
    provided-renamed = listed (den: { den.aspects.igloo.includes = [ den.aspects.foo.provides.bar ]; den.aspects.foo = { name = "renamed"; provides.bar = { name = "ruby"; } // etc "a"; }; });
    provided-inline = listed (den: { den.aspects.igloo.includes = [ den.aspects.foo.provides.bar ]; den.aspects.foo.provides.bar.includes = [ ({ name = "visible"; } // etc "a") ]; });
    called-provides = listed (den: { den.aspects.igloo.includes = [ den.aspects.provides ]; den.aspects.provides = etc "a"; });
    nested = listed (den: { den.aspects.igloo.includes = [ den.aspects.foo.bar ]; den.aspects.foo.bar = etc "a"; });
    # an aspect assigned by value keeps the names it came with
    carried = listed (den: { den.aspects.igloo.includes = [ den.aspects.foo.provides.bar ]; den.aspects.foo.provides.bar = den.aspects.a.provides.tools; den.aspects.a.provides.tools = etc "a"; });
    carried-top = listed (den: { den.aspects.igloo.includes = [ den.aspects.foo ]; den.aspects.foo = den.aspects.a.provides.tools; den.aspects.a.provides.tools = etc "a"; });
    carried-inner = listed (den: { den.aspects.igloo.includes = [ den.aspects.foo.provides.bar ]; den.aspects.foo.provides.bar = den.aspects.a.provides.tools; den.aspects.a.provides.tools.includes = [ ({ name = "visible"; } // etc "a") ]; });
    chain-carried = chain (den: { den.aspects.foo.provides.bar = den.aspects.a.provides.tools; den.aspects.a.provides.tools = etc "a"; }) (a: a.foo.provides.bar);
    chain-carried-twice = chain (den: { imports = [ { den.aspects.foo.provides.bar = den.aspects.a.provides.tools; } { den.aspects.foo.provides.bar = den.aspects.a.provides.tools; } ]; den.aspects.a.provides.tools = etc "a"; }) (a: a.foo.provides.bar);
    slash = listed (den: { den.aspects.igloo.includes = [ den.aspects."x/{id}" ]; den.aspects."x/{id}" = etc "a"; });
    function = listed (_: put [ ({ host, ... }: etc "a") ]);
    function-named = listed (_: put [ ({ host, ... }: { name = "visible"; } // etc "a") ]);
    function-inner = listed (_: put [ ({ host, ... }: { includes = [ ({ name = "inner"; } // etc "a") (etc "b") ]; }) ]);
    function-role = listed (den: { den.aspects.igloo.includes = [ den.aspects.role ]; den.aspects.role = { host, ... }: etc "a" // { includes = [ ({ name = "inner"; } // etc "b") ]; }; });
    chain-top = chain (_: { den.aspects.foo = etc "a"; }) (a: a.foo);
    chain-nested = chain (_: { den.aspects.foo.bar = etc "a"; }) (a: a.foo.bar);
    chain-provided = chain (_: { den.aspects.foo.provides.bar = etc "a"; }) (a: a.foo.provides.bar);
    chain-provided-deep = chain (_: { den.aspects.foo.provides.bar.provides.baz = etc "a"; }) (a: a.foo.provides.bar.provides.baz);
    chain-renamed = chain (_: { den.aspects.foo = { name = "renamed"; provides.bar = { name = "ruby"; } // etc "a"; }; }) (a: a.foo.provides.bar);
    chain-nested-renamed = chain (_: { den.aspects.foo = { name = "renamed"; bar = etc "a"; }; }) (a: a.foo.bar);
    chain-called-provides = chain (_: { den.aspects.provides.bar = etc "a"; }) (a: a.provides.bar);
    chain-inline = chain (_: { den.aspects.foo.includes = [ ({ name = "visible"; } // etc "a") ]; }) (a: builtins.head a.foo.includes);
    chain-inline-unnamed = chain (_: { den.aspects.foo.includes = [ (etc "a") ]; }) (a: builtins.head a.foo.includes);
  };
}
