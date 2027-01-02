# The battery cells: `keep` on the prototype, and every comparison of the panel on the kernel (`expr`) beside Den today
# (`expected`), as written and with every list reversed.
{ h }:
let
  np = h.np;
  args = core: { h = h // { onCore = core; }; inherit (h) denSrc; };
  prototype = args (h.applyCore h.cores.den-core);
  kernel = args (import ../on-kernel.nix { inherit h; });
  cell = p: { expr = p.native; expected = p.today; };
  each = prefix: np.mapAttrs' (n: v: np.nameValuePair "${prefix}-${n}" v);
  orders = f: each "forward" (builtins.mapAttrs (_: x: cell x.forward) f) // each "reversed" (builtins.mapAttrs (_: x: cell x.reversed) f);
  standard = import ./default.nix kernel;
in
{
  keep = { expr = import ./keep.nix prototype; expected = true; };
  catalog = cell (import ./catalog.nix kernel);
}
// each "options" (builtins.mapAttrs (_: cell) (import ./options.nix kernel))
// each "policies" (builtins.mapAttrs (_: cell) (import ./policies.nix kernel))
// each "forwarding" (builtins.mapAttrs (_: cell) (import ./forward.nix kernel))
// each "standard" (each "forward" (builtins.mapAttrs (_: cell) standard.forward) // each "reversed" (builtins.mapAttrs (_: cell) standard.reversed))
// each "extended" (orders (import ./extended.nix kernel))
// each "nested" (orders (import ./nested.nix kernel))
// each "standalone" (orders (import ./standalone.nix kernel))
// each "routes" (orders (import ./routes.nix kernel))
