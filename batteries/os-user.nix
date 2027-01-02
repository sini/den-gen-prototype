# Adapted in part from Den (github:denful/den, Apache-2.0) and changed here; see NOTICE.
{ lib, policy }: {
  classes.user.parentArg = "osConfig";
  ensureEntry = true;
  default =
    {
      host,
      user,
      home ? null,
      ...
    }:
    lib.optional (home == null && host ? class) (
      policy.route {
        fromClass = "user";
        intoClass = host.class;
        path = [
          "users"
          "users"
          user.userName
        ];
        receiver = host;
        adaptArgs = args: args // { osConfig = args.config; };
      }
    );
}
