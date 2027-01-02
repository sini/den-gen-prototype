{ h }:
let
  cases =
    kind:
    let
      read =
        bad: send: target:
        import ./actor.nix {
          inherit
            h
            bad
            send
            target
            kind
            ;
        };
    in
    {
      "actor-${kind}" = {
        expr = [
          (read false true "gift")
          (read true false "gift")
          (read true true "other")
        ];
        expected = [
          "from-tux"
          "absent"
          44
        ];
      };
      "actor-member-${kind}" = {
        expr = read true true "membership";
        expected = true;
      };
      "actor-attribute-${kind}" = {
        expr = read true true "attribute";
        expected = "ice";
      };
      "actor-outputs-${kind}" = {
        expr = read true true "outputs";
        expected = [
          "ice"
          "snow"
        ];
      };
      "refuse-actor-${kind}" = read true true "gift";
    };
in
cases "inline" // cases "schema"
