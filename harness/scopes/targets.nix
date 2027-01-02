{
  h,
  n ? 2,
  mode ? "ok",
  trace ? false,
}:
let
  names = map (i: "web-${toString i}") (h.np.range 1 n);
  fleet = import ../membership/fleet.nix {
    inherit h;
    kernel = h.root + "/core/kernel.nix";
  };
  p = (import ../../core/policy-api.nix { lib = h.np; }).policy;
  fx = p.mkPolicy "publish" (
    { host, ... }:
    (if trace then builtins.trace ("ONCE-" + host.name) else h.np.id) (
      if mode == "empty" then
        [ ]
      else if mode == "fail" && host.name == "web-2" then
        throw "broken-web-2-policy"
      else
        [
          (p.instantiate {
            name = host.name;
            class = "nixos";
            intoAttr = [
              "parcels"
              (if mode == "path" && host.name == "web-2" then throw "broken-target" else host.name)
            ];
            instantiate =
              { modules, ... }:
              if mode == "content" && host.name == "web-2" then throw "broken-content" else host.name;
          })
        ]
    )
  );
  f = fleet {
    hosts = h.np.genAttrs names (_: [ ]);
    schema = _: { host.includes = h.np.optional (mode != "none") fx; };
    aspects =
      _:
      h.np.genAttrs names (name: {
        nixos.says.mark = name;
      });
  };
in
{
  all = map (name: f.config.${name}.says.mark) names;
  keys = builtins.attrNames f.outputs.parcels;
  a = f.config.web-1.says.mark;
  b = f.config.web-2.says.mark;
  aOut = f.outputs.parcels.web-1;
  bOut = f.outputs.parcels.web-2;
}
