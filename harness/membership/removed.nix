{
  h,
  form,
  kind,
}:
let
  tree = h.root;
  fleet = import (tree + "/harness/membership/fleet.nix") { inherit h; };
  result = fleet {
    hosts.ice = [ ];
    aspects =
      den: k:
      let
        c = k.constraints.exclude.global den.x;
        v =
          {
            nil = null;
            empty = [ ];
            one = c;
            many = [ c ];
            fn = (_: { });
          }
          .${kind};
        part = {
          meta.handleWith = v;
          nixos.flag = true;
        };
      in
      {
        x.nixos.x = true;
      }
      // {
        direct.ice = part;
        included = {
          ice.includes = [ "child" ];
          child = part;
        };
        placed.ice.includes = [ part ];
        nested.ice.includes = [ { includes = [ part ]; } ];
        returned.ice.includes = [ ({ host, ... }: { includes = [ part ]; }) ];
        deep.ice.includes = [ ({ host, ... }: { includes = [ { includes = [ part ]; } ]; }) ];
        lazy = {
          ice.nixos.flag = true;
          unused.includes = [ part ];
        };
        off.ice.includes = [
          (h.np.mkIf false part)
          { nixos.flag = true; }
        ];
        fn.ice.includes = [ ({ host, ... }: part) ];
        ok.ice.nixos.flag = true;
      }
      .${form};
  };
in
result.config.ice.flag or false
