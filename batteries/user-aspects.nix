{
  aspects,
  pathKey,
  users ? null,
}:
{ host, user, ... }:
if aspects ? ${user.name} && (users == null || builtins.elem user.name users) then
  { includes = [ (pathKey [ user.name ]) ]; }
else
  { }
