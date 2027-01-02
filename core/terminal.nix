# gen-bind's hosted terminal record as a gen-delivery `realize` terminal: the adapter applied to one unit.
# Adapted from Gen (github:sini/gen be8c308e, flakeModules/default.nix `terminalOf`), MIT-licensed; Gen's copyright and
# permission notice is reproduced in LICENSE. Gen keeps this function private to its flake module; this file goes when
# Gen publishes it.
{ scope }:
record: args:
let
  peerKeys = builtins.attrNames args.extent;
  adapter = record.adapter {
    inherit (args) extent extraModules;
    peersOf = _: peerKeys;
    marksOf = _: [ ];
    engine = scope;
    readerId = args.name;
  };
in
adapter.wrapUnit (adapter.bindFormals args.bindings args.modules) [ ]
