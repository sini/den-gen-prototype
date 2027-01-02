{ denTest, lib, ... }:
let
  cell =
    mode:
    denTest (
      { den, ... }:
      let
        p = den.lib.policy;
        make = name: p.resolve.to "box" { box = { inherit name; }; };
        graph = den.core.graph.discovery;
        boxes = builtins.filter (f: f.kind == "box") graph.all;
      in
      {
        den.hosts.x86_64-linux.igloo = { };
        den.schema.box.isEntity = true;
        den.schema.host.includes = [
          den.policies.start
        ]
        ++ lib.optional (mode == "join" || mode == "clash") den.policies.also;
        den.policies.start = { host, ... }: [ (make "a") ];
        den.policies.also = { host, ... }: [
          (p.resolve.to "box" {
            box = {
              name = "a";
            }
            // lib.optionalAttrs (mode == "clash") { different = true; };
          })
        ];
        den.schema.box.includes = [ den.policies.repeat ];
        den.policies.repeat =
          { box, ... }:
          if mode == "cycle" then
            [ (make (if box.name == "a" then "b" else "a")) ]
          else if mode == "repeat" then
            [ (make box.name) ]
          else
            lib.optional (mode == "finite" && box.name == "a") (make "b");
        expr = map (f: [
          f.name
          (builtins.length f.supports)
        ]) boxes;
      }
      // (
        if
          builtins.elem mode [
            "clash"
            "cycle"
          ]
        then
          {
            expectedError = {
              type = "ThrownError";
              msg = if mode == "clash" then "two different records" else "again below itself";
            };
          }
        else
          {
            expected =
              if mode == "join" then
                [
                  [
                    "a"
                    2
                  ]
                ]
              else if mode == "finite" then
                [
                  [
                    "a"
                    1
                  ]
                  [
                    "b"
                    1
                  ]
                ]
              else
                [
                  [
                    "a"
                    1
                  ]
                ];
          }
      )
    );
in
{
  flake.tests.positive = lib.genAttrs [ "join" "clash" "cycle" "repeat" "finite" ] cell;
}
