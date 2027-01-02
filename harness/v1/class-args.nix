{ denTest, lib, ... }:
let
  mk =
    expected: value:
    denTest (
      { den, igloo, ... }: {
        den.hosts.x86_64-linux.igloo = { };
        den.aspects.igloo = value den;
        expr = igloo.environment.etc.arg.text;
        inherit expected;
      }
    );
  reject =
    field: value:
    denTest (
      { den, igloo, ... }: {
        den.hosts.x86_64-linux.igloo = { };
        den.aspects.igloo = value den;
        expr = igloo.environment.etc.arg.text;
        expectedError = {
          type = "EvalError";
          msg = "attribute '${field}' missing";
        };
      }
    );
  mark = text: { environment.etc.arg = { inherit text; }; };
  provider.nixos._module.args.tux = "penguin";
  passed = f: _: {
    includes = [ provider ];
    nixos = f;
  };
in
{
  flake.tests.classargs = {
    supplied = mk "penguin" (passed ({ tux, ... }: mark tux));
    absent = reject "tux" (_: {
      nixos = { tux, ... }: mark tux;
    });
    typo = reject "hsot" (_: {
      nixos = { hsot, ... }: mark hsot.name;
    });
    mixed = mk "igloo-penguin" (passed ({ tux, host, ... }: mark (host.name + "-" + tux)));
    optional = mk "default" (_: {
      nixos =
        {
          tux ? "default",
          ...
        }:
        mark tux;
    });
    aspect = reject "arg" (_: {
      includes = [ ({ hsot, ... }: { nixos = mark hsot.name; }) ];
    });
    inline = mk "igloo-penguin" (den: {
      includes = [
        provider
        (den.lib.policy.mkPolicy "sender" (
          { host, ... }: [
            (den.lib.policy.include { nixos = { host, tux, ... }: mark (host.name + "-" + tux); })
          ]
        ))
      ];
    });
    nested = denTest (
      { den, igloo, ... }: {
        den.hosts.x86_64-linux.igloo = { };
        den.classes.src = { };
        den.policies.via = { host, ... }: [
          (den.lib.policy.route {
            fromClass = "src";
            intoClass = host.class;
            path = [
              "environment"
              "etc"
              "arg"
            ];
            adaptArgs = _: { tux = "sent"; };
          })
        ];
        den.aspects.igloo = {
          includes = [ den.policies.via ];
          src = { tux, ... }: { text = tux; };
        };
        expr = igloo.environment.etc.arg.text;
        expected = "sent";
      }
    );
    adapted = denTest (
      { den, igloo, ... }: {
        den.hosts.x86_64-linux.igloo = { };
        den.classes.src = { };
        den.policies.via = { host, ... }: [
          (den.lib.policy.route {
            fromClass = "src";
            intoClass = host.class;
            adaptArgs = _: { tux = "sent"; };
          })
        ];
        den.aspects.igloo = {
          includes = [ den.policies.via ];
          src = { tux, ... }: mark tux;
        };
        expr = igloo.environment.etc.arg.text;
        expectedError = {
          type = "EvalError";
          msg = "attribute 'tux' missing";
        };
      }
    );
  };
}
