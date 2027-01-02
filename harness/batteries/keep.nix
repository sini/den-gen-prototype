args:
let
  cases = import ./routes.nix args;
  exact =
    order:
    let
      f = cases.forward.${order};
      a = cases.attributes.${order};
    in
    f.native == 42
    && f.today == 42
    &&
      a.today == [
        "host"
        "tux"
      ]
    && builtins.elem a.native [
      [ "host" ]
      a.today
    ];
in
builtins.all exact [
  "forward"
  "reversed"
]
