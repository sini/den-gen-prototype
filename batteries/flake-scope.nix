{
  policy,
  lib,
  inputs,
  den,
}:
{ ... }: [ (policy.resolve (builtins.mapAttrs (_: policy.pipelineOnly) { inherit lib inputs den; })) ]
