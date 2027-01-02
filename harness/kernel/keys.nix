# What a configuration reads of its aspects: a function it wrote is one it can call, and a key it reserves (`den.reservedKeys`) is its own.
# A host igloo (tux), light, through the entry. keys/*.nix are the programs, one value each: { mod; ask; }. keys/answers.json has for each
# answer what Den 614dec5e gives (`den`) and, where the core gives another on purpose, that (`core`). `arm-*`: one seeded defect.
{ h }:
let
  np = h.np; x = "x86_64-linux"; t = np.types;
  free.config._module.freeformType = t.lazyAttrsOf t.anything;
  mk = np.mkOption { type = t.listOf t.str; default = [ ]; };
  home.options.marks = mk;
  os.options = { marks = mk; home-manager = np.mkOption { type = t.submodule { imports = [ free ]; options.users = np.mkOption { type = t.lazyAttrsOf (t.submodule { imports = [ free home ]; }); default = { }; }; }; default = { }; }; };
  nixpkgs = { lib = np // { nixosSystem = a: np.evalModules { specialArgs = a.specialArgs or { }; modules = a.modules ++ [ free os ]; }; }; outPath = h.nixpkgsPath; legacyPackages.${x} = { }; };
  sorted = xs: np.concatStringsSep " " (builtins.sort builtins.lessThan xs);
  evaluate = kernelPath: body: let
      api = import (h.root + "/entry.nix") { gen.lib.roster = h.r; inherit nixpkgs kernelPath; };
      cfg = (np.evalModules { specialArgs.inputs = { inherit nixpkgs; den = api; self = { }; home-manager.nixosModules.home-manager = { }; }; modules = [ api.flakeModule ({ den, config, ... }: {
        imports = np.toList (body { inherit api; }).mod;
        den.hosts.${x}.igloo.users.tux.classes = [ "homeManager" ];
        den.aspects.tux.homeManager.marks = [ "own" ];
      }) ]; }).config;
      out = cfg.flake.nixosConfigurations.igloo.config;
      ask = (body { inherit api; }).ask or ({ host, tux, ... }: { h = host; t = tux; });
    in ask { inherit cfg out; inherit (cfg) den; A = cfg.den.aspects; lib = np; host = sorted out.marks; tux = sorted out.home-manager.users.tux.marks; };
  answers = np.importJSON ./keys/answers.json;
  programs = np.genAttrs [ "called" "called-beside" "reserved" "settings" "provided" "mixed" "meetings" ] (f: import (./keys + "/${f}.nix") { lib = np; });
  cells = kernelPath: np.concatMapAttrs (f: np.mapAttrs' (n: a:
    let at = np.splitString "@" n; in
    np.nameValuePair "${f}-${n}" { expr = (evaluate kernelPath programs.${f}.${builtins.head at}).${np.last at}; expected = a.core or a.den; })) answers;
  arm = file: cell: from: to: (cells (h.seedTree "kernel-keys-${np.strings.sanitizeDerivationName cell}" (h.root + "/core") file from to)).${cell};
in
cells (h.root + "/core/kernel.nix")
// {
  arm-called-partly = arm "callable.nix" "called-beside-top-partly@h" "else lib.setFunctionArgs (rest: and (f (rest // known))) missing;" "else f;";
  arm-called-below = arm "callable.nix" "called-beside-top-deep@h" "if n == \"includes\" then given args x" "if n == \"includes\" then x";
  arm-called-root = arm "callable.nix" "called-beside-top-class-arg-entity@h" "if one && !root then" "if one then";
  arm-several = arm "reserved-keys.nix" "reserved-two@v" "else if own at then lib.last values" "else if own at then builtins.head values";
  arm-withheld = arm "kernel.nix" "reserved-class@host" "withheld = builtins.filter (n: classesOf ? \${n} || attributesDeclared ? \${n}) reservedNames;" "withheld = [ ];";
  arm-settings = arm "kernel.nix" "reserved-settings-scalar@v" "(free && !(v ? settings) && writes here \"settings\")" "false";
  arm-settings-name = arm "kernel.nix" "reserved-settings-excluded@host" "else aspectsOf v.settings;" "else null;";
  arm-mixed = arm "reserved-keys.nix" "mixed-mixed-exclude@host" "|| isStructuralKey n || speaks x)" "|| isStructuralKey n)";
  arm-structural = arm "kernel.nix" "reserved-structural@den" "|| structure ? \${k} || reserved ? \${k};" "|| structure ? \${k};";
  arm-provided = arm "kernel.nix" "provided-bundle@host" "!(isStructuralKey n) && isAspect x) own)" "false) own)";
  arm-battery = arm "batteries.nix" "called-beside-positional-battery@h" "(lib.removePrefix prefix n) read.\${n}) (" "(lib.removePrefix prefix n) aspects.\${n}) (";
}
