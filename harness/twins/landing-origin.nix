{ denTest, lib, ... }:
let
  test =
    mode:
    denTest (
      { den, config, ... }:
      let
        rev = lib.hasSuffix "Reverse" mode;
        built = "x86_64-linux";
        other = "aarch64-linux";
        registered = den.hosts.${built}.igloo;
        unbuilt = den.hosts.${other}.igloo;
        created = den.boxes.igloo;
        ask = entity: den.lib.__hasLandedAspect { inherit entity; } den.aspects.mark;
        answer = entity: builtins.tryEval (ask entity);
        safe = {
          success = true;
          value = true;
        };
        stopped = {
          success = false;
          value = false;
        };
        reads = [
          (answer registered)
          (answer unbuilt)
          (answer created)
          (answer (created // { id_hash = registered.id_hash; }))
        ];
      in
      {
        options.den.boxes = lib.mkOption {
          type = lib.types.attrsOf (den.lib.schema.mkInstanceType { } den.schema.box);
          default = { };
        };
        imports = map (sys: { den.hosts.${sys}.igloo.intoAttr = lib.mkIf (sys != built) [ ]; }) (
          if rev then
            [
              other
              built
            ]
          else
            [
              built
              other
            ]
        );
        config = {
          den.schema.box = {
            isEntity = true;
            inherits = [ den.schema.conf ];
            options.class = lib.mkOption {
              type = lib.types.str;
              default = "nixos";
            };
          };
          den.boxes.igloo = { };
          den.schema.flake.includes = [ den.policies.openBox ];
          den.policies.openBox = _: [ (den.lib.policy.resolve.to "box" { box = created; }) ];
          den.systems =
            if rev then
              [
                other
                built
              ]
            else
              [
                built
                other
              ];
          den.hosts.${built} = {
            igloo.instantiate = _: throw "HOST-BUILDER";
            sibling = { };
          };
          den.aspects.igloo.includes = [ den.aspects.mark ];
          den.aspects.mark.nixos = _: throw "HOST-MODULE";
          den.aspects.sibling.includes = [ (_: throw "SIBLING-INCLUDE") ];
          expr =
            if mode == "created" then
              ask created
            else if mode == "module" then
              (lib.evalModules { modules = [ den.aspects.mark.nixos ]; }).config
            else if mode == "builder" then
              registered.instantiate { }
            else if mode == "sibling" then
              ask den.hosts.${built}.sibling
            else
              {
                sameId = registered.id_hash == unbuilt.id_hash;
                answers = if rev then lib.reverseList reads else reads;
              };
        }
        // (
          if
            builtins.elem mode [
              "created"
              "module"
              "builder"
              "sibling"
            ]
          then
            {
              expectedError = {
                type = "ThrownError";
                msg =
                  {
                    created = "created records";
                    module = "HOST-MODULE";
                    builder = "HOST-BUILDER";
                    sibling = "SIBLING-INCLUDE";
                  }
                  .${mode};
              };
            }
          else
            {
              expected = {
                sameId = true;
                answers =
                  if rev then
                    [
                      stopped
                      stopped
                      stopped
                      safe
                    ]
                  else
                    [
                      safe
                      stopped
                      stopped
                      stopped
                    ];
              };
            }
        );
      }
    );
in
{
  flake.tests.landingOrigin = lib.genAttrs [
    "both"
    "bothReverse"
    "created"
    "module"
    "builder"
    "sibling"
  ] test;
}
