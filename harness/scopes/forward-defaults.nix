{ denTest, lib, ... }:
let
  cases = {
    local = { };
    nullAdapter.adapterModule = null;
    functionAdapter.adapterModule = _: null;
    nullGuard.guard = null;
    nullAdapt.adaptArgs = null;
    nullMap.mapModule = null;
    guardedMap = {
      guard = _: true;
      mapModule = null;
    };
    nullEval.evalConfig = null;
    nullPath.intoPath = null;
    nullReceiver.receiver = null;
  };
  errors = {
    functionAdapter = "cannot coerce null";
    guardedMap = "attempt to call";
    nullEval = "expected a Boolean";
    nullPath = "attempt to call";
  };
  cell =
    mode: opts:
    denTest (
      { den, igloo, ... }:
      {
        den.hosts.x86_64-linux.igloo.users.tux = { };
        den.classes.parcel.description = "test";
        den.aspects.igloo = {
          parcel.environment.etc.proof.text = "local";
          includes = [
            (den.batteries.forward (
              {
                each = [ "here" ];
                fromClass = _: "parcel";
                intoClass = _: "nixos";
              }
              // opts
            ))
          ];
        };
        expr = igloo.environment.etc.proof.text or "-";
      }
      // (
        if errors ? ${mode} then
          {
            expectedError.type = "TypeError";
            expectedError.msg = errors.${mode};
          }
        else
          { expected = "local"; }
      )
    );
in
{
  flake.tests.fwtest = builtins.mapAttrs cell cases;
}
