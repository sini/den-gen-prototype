{ denTest, lib, ... }: {
  flake.tests.scope-kinds.test-kinds = denTest (
    { den, ... }: {
      den.schema.explicit.isEntity = true;
      den.schema.routed.includes = [ ];
      den.schema.typed.options.some = lib.mkOption { type = lib.types.str; };
      expr = lib.genAttrs [
        "default"
        "flake"
        "flake-parts"
        "flake-system"
        "fleet"
        "user"
        "host"
        "explicit"
        "routed"
        "typed"
      ] (k: den.schema.${k}.isEntity);
      expected =
        lib.genAttrs [
          "default"
          "flake"
          "flake-parts"
          "flake-system"
          "fleet"
          "user"
          "host"
          "explicit"
          "routed"
          "typed"
        ] (_: false)
        // {
          host = true;
          user = true;
          typed = true;
          explicit = true;
        };
    }
  );
}
