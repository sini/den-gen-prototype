let
  # Only this assignment is the core's. An author's hasAspect is ordinary identity content.
  owned = query: { hasAspect = query; };
  position = builtins.unsafeGetAttrPos "hasAspect";
  here = position (owned null);
in
{
  # A question that is answered early. What lands in a class is known at the end alone.
  asking = answer: {
    __functor = _: answer;
    forClass = _: _: throw "den: pending hasAspect.forClass: what lands in a class is not known while scopes are opened; ask in a class module, where all is read";
    forAnyClass = _: throw "den: pending hasAspect.forAnyClass: what lands in a class is not known while scopes are opened; ask in a class module, where all is read";
  };
  # what to write where a question comes too early to be answered
  instead = "ask in a class module, where all is read, or include by what is known here";
  supply =
    value: query:
    if !builtins.isAttrs value then value
    else owned query // value;
  authored =
    value:
    if builtins.isAttrs value && here != null && position value == here then
      removeAttrs value [ "hasAspect" ]
    else
      value;
}
