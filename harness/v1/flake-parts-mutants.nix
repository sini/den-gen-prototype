# Each replacement occurs once in core/policy-routes.nix. hola comes from pkgs-by-name.
{
  noChild = {
    from = "parts && r.collectSubtree";
    to = "false && r.collectSubtree";
    missing = [ "cowsay" ];
  };
  noParent = {
    from = "sourceNodes = [ key ]";
    to = "sourceNodes = [ ]";
    missing = [ "htop" "write-files" ];
  };
  noScope = {
    from = "partsEnabled && nodes";
    to = "false && nodes";
    missing = [ "cowsay" "htop" "write-files" ];
  };
}
