{
  lib,
  aspects,
  pathKey,
  inputs ? { },
  classes ? { },
  attributes ? { },
  den ? { },
  policy ? throw "den: this battery needs scope policy effects",
  withSystem ? throw "den: this battery needs withSystem",
  accepts ? import ./admission.nix {
    inherit lib;
    schema = den.schema or { };
    catalog = den.batteries or { };
  },
  acceptance ? throw "den: this battery needs acceptance keys",
  schemaIncludes ? [ ],
}:
let
  support = {
    inherit
      lib
      policy
      acceptance
      accepts
      ;
  };
  env = { inherit lib inputs policy; };
  routes = { inherit lib classes policy; };
  free = import ./unfree.nix lib;
  insecure = import ./insecure.nix lib;
in
{
  effects = import ./policies.nix support;
  hostname = import ./hostname.nix;
  user-aspects = import ./user-aspects.nix { inherit aspects pathKey; };
  userAspects = { users }: import ./user-aspects.nix { inherit aspects pathKey users; };
  primary-user = import ./primary-user.nix;
  define-user = name: import ./define-user.nix { inherit lib name; };
  mutual-provider = import ./mutual-provider.nix { inherit aspects pathKey; };
  user-shell = import ./user-shell.nix;
  tty-autologin = import ./tty-autologin.nix;
  vm-autologin = import ./vm-autologin.nix;
  unfree = free.aspect;
  insecure = insecure.aspect;
  predicateModules = [
    free.builder
    insecure.builder
  ];
  inputs' = import ./inputs.nix withSystem;
  self' = import ./self.nix withSystem;
  import-tree = import ./import-tree.nix { inherit lib inputs; };
  host-aspects = import ./host-aspects.nix policy;
  user-attributes = import ./user-attributes.nix {
    inherit
      lib
      policy
      attributes
      accepts
      acceptance
      ;
  };
  flake-scope = import ./flake-scope.nix (env // { inherit den; });
  os-class = import ./os-class.nix routes;
  os-user = import ./os-user.nix { inherit lib policy; };
  home-manager = import ./home-manager.nix (env // { inherit schemaIncludes; });
  hjem = import ./hjem.nix env;
  maid = import ./maid.nix env;
  wsl = import ./wsl.nix env;
  forward = import ./forward.nix routes;
}
