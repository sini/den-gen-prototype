# The 17 catalog entries have three spellings. The six default installers live outside this set.
args:
let
  b = import ./default.nix (removeAttrs args [ "resolveAspect" ]);
  resolve = args.resolveAspect or (name: _: throw "den: calling ${name} needs the aspect resolver");
  origin = [
    "den"
    "batteries"
  ];
  named =
    name: body:
    body
    // {
      inherit name;
      meta.aspect-chain = origin;
    };
  factory = name: apply: named name { __functor = _: apply; };
  ordinary = name: body: factory name (resolve name) // body;
  instance =
    name: label: body:
    body
    // {
      name = "${name}(${label})";
      meta.aspect-chain = origin ++ [ name ];
    };
  setLabel =
    xs:
    if builtins.isList xs && builtins.all builtins.isString xs then
      builtins.toJSON (args.lib.unique (args.lib.sort builtins.lessThan xs))
    else
      throw "den: a battery argument list must be a list of strings";
  argument =
    key:
    ordinary key {
      includes = with b.${key}; [
        os
        member
        home
      ];
    };
  membership =
    users:
    named "user-aspects(${if users == null then "all" else setLabel users})" {
      includes = [ (b.userAspects { inherit users; }) ];
    };
  attributes =
    params:
    named "user-attributes(${builtins.toJSON params})" {
      includes = [ (b.user-attributes.publish params) ];
    };
  tree =
    root:
    instance "import-tree" (args.lib.removePrefix "${builtins.storeDir}/" (
      builtins.unsafeDiscardStringContext (toString root)
    )) (b.import-tree root);
  base = {
    define-user = ordinary "define-user" {
      includes = [
        "den:batteries:define-user:user"
        "den:batteries:define-user:home"
      ];
    };
    hostname = ordinary "hostname" { includes = [ b.hostname ]; };
    primary-user = factory "primary-user" b.primary-user;
    user-shell = factory "user-shell" (key: named "user-shell(${key})" (b.user-shell key));
    tty-autologin = factory "tty-autologin" (
      name: instance "tty-autologin" name (b.tty-autologin name)
    );
    vm-autologin = factory "vm-autologin" (name: instance "vm-autologin" name (b.vm-autologin name));
    host-aspects = ordinary "host-aspects" { includes = [ b.host-aspects ]; };
    unfree = factory "unfree" (names: instance "unfree" (setLabel names) (b.unfree names));
    insecure = factory "insecure" (names: instance "insecure" (setLabel names) (b.insecure names));
    import-tree = factory "import-tree" tree // {
      inherit (b.import-tree) provides;
    };
    flake-scope = ordinary "flake-scope" { includes = [ b.flake-scope ]; };
    forward.__functor = _: b.forward;
    inputs' = argument "inputs'";
    self' = argument "self'";
    user-attributes = attributes { } // {
      __functor = _: attributes;
    };
    user-aspects = membership null // {
      __functor = _: { users }: membership users;
    };
    mutual-provider = {
      name = "mutual-provider";
      includes = [ b.mutual-provider ];
      __functor = self: _: self;
    };
  };
in
{
  batteries = base;
  provides = base;
  _ = base;
  declarations = b.define-user "den:batteries:define-user";
  inherit (b)
    os-class
    os-user
    home-manager
    hjem
    maid
    wsl
    predicateModules
    ;
  userPolicies = [ b.user-attributes.expose ];
}
