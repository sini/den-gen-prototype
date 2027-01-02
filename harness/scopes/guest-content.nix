{ denTest, lib, ... }:
let
  test =
    mode:
    denTest (
      { den, igloo, ... }:
      let
        p = den.lib.policy;
        part = x: { nixos.marks = [ x ]; };
        guest = {
          name = "sable";
          class = "nixos";
          users = { };
          id_hash = "guest:${builtins.hashString "sha256" "sable"}";
          aspect =
            if mode == "both" then
              {
                nixos = { host, guest, ... }: {
                  marks = [
                    host.name
                    guest.name
                  ];
                };
              }
            else if mode == "cut" then
              (part "guest")
              // {
                includes = [ den.aspects.shared ];
                excludes = [ den.aspects.shared ];
              }
            else
              part "guest";
          includes = lib.optional (mode == "parts") (part "record");
        };
        route = p.mkPolicy "transfer" (_: [
          (p.route {
            fromClass = "nixos";
            intoClass = "nixos";
            path = [ "slot" ];
            reinstantiate = true;
            appendToParent = true;
            collectSubtree = true;
          })
        ]);
        send = p.mkPolicy "give" (_: [
          (p.provide {
            class = "nixos";
            module.marks = [ "policy" ];
          })
        ]);
        marks = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
        };
      in
      {
        den.hosts.x86_64-linux.igloo = { };
        den.aspects.shared = part "shared";
        den.aspects.igloo.includes = lib.optional (mode == "cut") den.aspects.shared;
        den.schema.guest = {
          isEntity = true;
          parent = "host";
          isolated = true;
          includes = lib.optionals (mode == "parts") [
            (part "kind")
            send
          ];
        };
        den.aspects.igloo.nixos = {
          options = {
            inherit marks;
            slot = lib.mkOption { type = lib.types.deferredModule; };
          };
          config.marks = [ "parent" ];
        };
        den.policies.open = _: [
          (p.resolve.to.withIncludes "guest" ([ route ] ++ lib.optional (mode == "parts") (part "attached")) {
            inherit guest;
            host = guest;
          })
        ];
        den.schema.host.includes = [ den.policies.open ];
        expr = [
          (lib.sort builtins.lessThan
            (lib.evalModules {
              modules = [
                igloo.slot
                { options = { inherit marks; }; }
              ];
            }).config.marks
          )
          (lib.sort builtins.lessThan igloo.marks)
        ];
        expected =
          if mode == "cut" then
            [
              [ "guest" ]
              [
                "parent"
                "shared"
              ]
            ]
          else
            [
              (
                if mode == "parts" then
                  [
                    "attached"
                    "guest"
                    "kind"
                    "policy"
                    "record"
                  ]
                else
                  [
                    "sable"
                    "sable"
                  ]
              )
              [ "parent" ]
            ];
      }
    );
in
{
  flake.tests.guestContent = lib.genAttrs [ "parts" "both" "cut" ] test;
}
