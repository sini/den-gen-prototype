{ denTest, lib, ... }:
let
  test =
    mode:
    denTest (
      {
        den,
        igloo,
        ...
      }:
      let
        p = den.lib.policy;
        is = m: mode == m;
        pair = builtins.elem mode [
          "equal"
          "different"
          "closureTwice"
          "unreadConflict"
          "twoSlots"
          "twoGuests"
          "badSlot"
          "twoPaths"
        ];
        send =
          slot:
          p.mkPolicy "send-${slot}" (_: [
            (p.route {
              fromClass = "nixos";
              intoClass = "nixos";
              appendToParent = true;
              reinstantiate = true;
              path = [ slot ];
              guard = _: if is "guardUnread" || is "guardRead" then throw "BAD-GUARD" else true;
            })
          ]);
        make =
          second: host:
          let
            slot = if second then "other" else "slot";
            name =
              if is "badName" || is "otherHost" && host.name == "iceberg" then
                throw "BAD-NAME"
              else if second && (is "twoGuests" || is "badSlot") then
                "coral"
              else
                "sable";
            guest = {
              class = "nixos";
              users = { };
              aspect =
                if is "closure" || is "closureTwice" then
                  ({ guest, ... }: { nixos.marker = guest.name; })
                else
                  {
                    nixos.marker =
                      if second && (is "twoGuests" || is "badSlot") then
                        throw "BAD-SLOT"
                      else if second && (is "different" || is "unreadConflict" || is "items") then
                        "changed"
                      else
                        "good";
                  };
            }
            // lib.optionalAttrs (!(is "nameless")) { inherit name; };
          in
          if is "twoPaths" && second then
            p.resolve.to "guest" { inherit guest; }
          else
            p.resolve.to.withIncludes "guest" [ (send slot) ] { inherit guest; };
        option = lib.mkOption {
          type = lib.types.deferredModule;
          default = { };
        };
        read =
          slot:
          (lib.evalModules {
            modules = [
              slot
              {
                options.marker = lib.mkOption {
                  type = lib.types.str;
                  default = "empty";
                };
              }
            ];
          }).config.marker;
      in
      {
        den.hosts.x86_64-linux = {
          igloo = { };
          iceberg = { };
        };
        den.schema.guest = {
          isEntity = true;
          parent = "host";
          isolated = true;
        };
        den.schema.host.includes = [ den.policies.first ] ++ lib.optional pair den.policies.second;
        den.policies.first =
          { host, ... }:
          [ (make false host) ] ++ lib.optional (is "items" || is "equalItems") (make true host);
        den.policies.second = { host, ... }: [ (make true host) ];
        den.default.nixos = {
          options.slot = option;
          options.other = option;
        };
        expr =
          if is "unreadConflict" || is "guardUnread" then
            igloo.networking.hostName
          else if is "twoSlots" || is "equal" || is "equalItems" then
            [
              (read igloo.slot)
              (read igloo.other)
            ]
          else if is "badSlot" then
            read igloo.other
          else
            read igloo.slot;
      }
      // (
        if is "different" || is "closureTwice" || is "items" then
          {
            expectedError = {
              type = "ThrownError";
              msg =
                if is "items" then
                  "first item 0, first item 1"
                else
                  "two different records for igloo/guest:sable from first, second";
            };
          }
        else if is "badSlot" || is "guardRead" || is "badName" then
          {
            expectedError = {
              type = "ThrownError";
              msg =
                if is "badSlot" then
                  "BAD-SLOT"
                else if is "badName" then
                  "BAD-NAME"
                else
                  "BAD-GUARD";
            };
          }
        else
          {
            expected =
              if is "equal" || is "twoSlots" || is "equalItems" then
                [
                  "good"
                  "good"
                ]
              else if is "unreadConflict" || is "guardUnread" then
                "nixos"
              else if is "closure" then
                "sable"
              else
                "good";
          }
      )
    );
in
{
  flake.tests.position = lib.genAttrs [
    "equal"
    "different"
    "closure"
    "closureTwice"
    "unreadConflict"
    "twoSlots"
    "twoGuests"
    "badSlot"
    "twoPaths"
    "guardUnread"
    "guardRead"
    "badName"
    "otherHost"
    "nameless"
    "items"
    "equalItems"
  ] test;
}
