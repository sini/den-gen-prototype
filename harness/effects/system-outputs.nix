{
  h,
  entry ? import h.root {
    gen.lib.roster = h.r;
    nixpkgs = h.nixpkgsPath;
  },
}:
let
  lib = h.np;
  a = "x86_64-linux";
  b = "aarch64-linux";
  both = [
    a
    b
  ];
  stock = [
    "packages"
    "apps"
    "checks"
    "legacyPackages"
    "devShells"
  ];
  run =
    {
      systems ? both,
      outputs ? [ "packages" ],
      host ? false,
      body,
    }:
    (lib.evalModules {
      specialArgs.inputs = {
        den = entry;
        self = { };
        nixpkgs = {
          lib = lib // {
            nixosSystem = _: throw "unrequested host";
          };
          outPath = h.nixpkgsPath;
          legacyPackages = lib.genAttrs both (system: {
            stdenv.hostPlatform.system = system;
          });
        };
      };
      modules = [
        entry.flakeModule
        {
          den.systems = systems;
          den.hosts = lib.optionalAttrs host { ${a}.igloo = { }; };
        }
        body
      ]
      ++ map (k: entry.flakeOutputs.${k}) outputs;
    }).config.flake;
  aspect = { den, ... }: {
    den.schema.flake-system.includes = [ den.aspects.flake ];
    den.aspects.flake = lib.genAttrs stock (
      k: { pkgs, ... }: { value = "${k}/${pkgs.stdenv.hostPlatform.system}"; }
    );
  };
  expectedAt = k: system: { value = "${k}/${system}"; };
  packages = lib.genAttrs both (expectedAt "packages");
  poison = run {
    host = true;
    body = { den, ... }: {
      den.schema.flake-system.includes = [ den.aspects.flake ];
      den.aspects.igloo.nixos = _: throw "unrequested host";
      den.aspects.flake.packages =
        { pkgs, ... }:
        if pkgs.stdenv.hostPlatform.system == a then throw "unrequested system" else { value = b; };
    };
  };
in
{
  stock = {
    expr = lib.getAttrs stock (run {
      outputs = stock;
      body = aspect;
    });
    expected = lib.genAttrs stock (k: lib.genAttrs both (expectedAt k));
  };
  empty = {
    expr =
      (run {
        systems = [ ];
        host = true;
        body = aspect;
      }).packages;
    expected = { };
  };
  # A host or a home stands at its own system. A system nobody declares publishes neither.
  listed = {
    expr = map (
      systems:
      let
        out = run {
          inherit systems;
          host = true;
          body.den.hosts.${b}.north = { };
          body.den.homes.${b}.ann = { };
        };
      in
      map (k: builtins.attrNames (out.${k} or { })) [
        "nixosConfigurations"
        "homeConfigurations"
      ]
    ) [ [ ] [ a ] [ b ] both ];
    expected = [
      [ [ ] [ ] ]
      [ [ "igloo" ] [ ] ]
      [ [ "north" ] [ "ann" ] ]
      [ [ "igloo" "north" ] [ "ann" ] ]
    ];
  };
  host = {
    expr =
      (run {
        host = true;
        body = aspect;
      }).packages;
    expected = packages;
  };
  descendant = {
    expr =
      (run {
        host = true;
        body.den.aspects.igloo.packages.value = a;
      }).packages;
    expected.${a}.value = a;
  };
  inherited = {
    expr =
      (run {
        body = { den, ... }: {
          den.schema.flake.includes = [ den.policies.give ];
          den.policies.give = { system, ... }: [
            (den.lib.policy.include { packages.value = "packages/${system}"; })
          ];
        };
      }).packages;
    expected = packages;
  };
  policy = {
    expr =
      (run {
        body = { den, ... }: {
          den.policies.give = { system, ... }: [
            (den.lib.policy.include { packages.value = "packages/${system}"; })
          ];
          den.schema.flake-system.includes = [
            den.policies.give
            den.policies.packages-to-flake
          ];
        };
      }).packages;
    expected = packages;
  };
  custom = {
    expr =
      (run {
        outputs = [ "tests" ];
        body = { den, ... }: {
          den.classes.local = { };
          den.policies.publish = { system, ... }: [
            (den.lib.policy.route {
              fromClass = "local";
              intoClass = "flake";
              path = [
                "flake"
                "tests"
                system
              ];
              adaptArgs = _: { inherit system; };
            })
          ];
          den.aspects.flake.local = { system, ... }: { value = system; };
          den.schema.flake-system.includes = [
            den.aspects.flake
            den.policies.publish
          ];
        };
      }).tests;
    expected = lib.genAttrs both (system: {
      value = system;
    });
  };
  excluded = {
    expr =
      (run {
        body = { den, ... }: {
          imports = [ aspect ];
          den.schema.flake-system.excludes = [ den.policies.packages-to-flake ];
        };
      }).packages;
    expected = { };
  };
  failedPlacement = {
    expr =
      (run {
        body = { den, ... }: {
          imports = [ aspect ];
          den.policies.broken = { system, ... }: if system == a then throw "bad placement" else [ ];
          den.schema.flake-system.includes = [ den.policies.broken ];
        };
      }).packages;
    expected.${b} = packages.${b};
  };
  lazyHost = {
    expr = builtins.attrNames poison.nixosConfigurations;
    expected = [ "igloo" ];
  };
  lazySystem = {
    expr = poison.packages.${b};
    expected.value = b;
  };
}
