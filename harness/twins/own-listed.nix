# Aspects that ask for kinds a configuration declares below a host or a user, listed on the record and created by no policy.
# `expected` is Den's.
{ denTest, lib, ... }:
let
  base = {
    den.schema.pet = { isEntity = true; parent = "host"; };
    den.schema.toy = { isEntity = true; parent = "pet"; };
    den.schema.rack = { isEntity = true; parent = "host"; };
    den.schema.key = { isEntity = true; parent = "user"; };
    den.hosts.x86_64-linux.igloo = {
      users.tux.keys.k1.name = "k1";
      users.pingu = { };
      pets.rex = { name = "rex"; toys.ball.name = "ball"; };
      pets.fido.name = "fido";
      racks.r1.name = "r1";
    };
    den.aspects.igloo.nixos.options.marks = lib.mkOption { type = lib.types.listOf lib.types.str; default = [ ]; };
  };
  mark = m: { nixos.marks = [ m ]; };
  cell = aspect: expected: denTest ({ den, igloo, ... }: { imports = [ base ]; den.aspects.igloo.includes = [ aspect ]; expr = lib.sort lib.lessThan igloo.marks; inherit expected; });
in
{
  flake.tests.own-listed = {
    one = cell ({ pet, ... }: mark pet.name) [ "fido" "rex" ];
    with-host = cell ({ host, pet, ... }: mark "${host.name}-${pet.name}") [ "igloo-fido" "igloo-rex" ];
    chain = cell ({ pet, toy, ... }: mark "${pet.name}-${toy.name}") [ "rex-ball" ];
    # a toy is given with its pet, and not without
    deep = cell ({ toy, ... }: mark toy.name) [ ];
    # every pair: the core refuses by name, Gen has no such product
    pair = cell ({ user, pet, ... }: mark "${user.name}-${pet.name}") [ "pingu-fido" "pingu-rex" "tux-fido" "tux-rex" ];
    three = cell ({ user, pet, rack, ... }: mark "${user.name}-${pet.name}-${rack.name}") [ "pingu-fido-r1" "pingu-rex-r1" "tux-fido-r1" "tux-rex-r1" ];
    static-pair = cell ({ pet, rack, ... }: mark "same") [ "same" "same" ];
    pair-chain = cell ({ user, toy, ... }: mark "${user.name}-${toy.name}") [ ];
    user-key = cell ({ user, key, ... }: mark "${user.name}-${key.name}") [ "tux-k1" ];
    kind-includes = denTest ({ den, igloo, ... }: { imports = [ base ]; den.schema.pet.includes = [ (mark "kind") ]; expr = igloo.marks; expected = [ ]; });
    at-user = denTest ({ den, igloo, ... }: { imports = [ base ]; den.aspects.tux.includes = [ ({ key, ... }: mark key.name) ({ pet, ... }: mark pet.name) ]; expr = lib.sort lib.lessThan igloo.marks; expected = [ ]; });
  };
}
