# A class written as a list, or as a merge, of functions that name an entity: each is a definition of its own
{ lib, ... }:
let f = { host, ... }: { marks = [ host.name ]; }; u = { user, ... }: { marks = [ user.name ]; }; b = { host, lib, ... }: { marks = [ "b-${host.name}" ]; };
  p = v: _: { mod = [ { den.aspects.igloo.nixos = v; } ]; };
  i = v: _: { mod = [ { den.aspects.igloo.includes = [ { nixos = v; } ]; } ]; };
  n = v: _: { mod = [ { den.ful.eg.demo.nixos = v; } ({ den, ... }: { den.aspects.igloo.includes = [ den.ful.eg.demo ]; }) ]; };
  r = { marks = [ "r" ]; };
  # the same brought by a policy of the host, and in a scope that a policy opens
  job = { den, ... }: { den.schema.job.isEntity = true; den.policies.J = { host, ... }: [ (den.lib.policy.resolve.to "job" { job.name = "j"; }) ]; den.schema.host.includes = [ den.policies.J ]; };
  j = { job, ... }: { marks = [ "j-${job.name}" ]; };
  asp = v: { den.aspects.d.nixos = v; }; ful = v: { den.ful.eg.d.nixos = v; };
  at = of: [ job ({ den, ... }: { den.schema.job.includes = [ (of den) ]; }) ]; by = of: [ ({ den, ... }: { den.policies.b = { host, ... }: [ (den.lib.policy.include (of den)) ]; den.schema.host.includes = [ den.policies.b ]; }) ];
  ofAsp = den: den.aspects.d; ofFul = den: den.ful.eg.d; q = mods: _: { mod = mods; };
in {
  top-list = p [ f r ];
  top-list-both = p [ f u ];
  top-list-lib = p [ b f ];
  top-merge = p (lib.mkMerge [ f r ]);
  top-merge-both = p (lib.mkMerge [ f u ]);
  top-user = p u;
  top-empty = p [ ];
  in-list = i [ f r ];
  in-list-both = i [ f u ];
  in-list-lib = i [ b f ];
  in-merge = i (lib.mkMerge [ f r ]);
  in-merge-both = i (lib.mkMerge [ f u ]);
  in-user = i u;
  in-empty = i [ ];
  ful-list = n [ f r ];
  ful-list-both = n [ f u ];
  ful-list-lib = n [ b f ];
  ful-merge = n (lib.mkMerge [ f r ]);
  ful-merge-both = n (lib.mkMerge [ f u ]);
  ful-user = n u;
  ful-empty = n [ ];
  job-asp-list = q ([ (asp [ j r ]) ] ++ at ofAsp);
  job-asp-plain = q ([ (asp [ r r ]) ] ++ at ofAsp);
  by-asp-list = q ([ (asp [ f r ]) ] ++ by ofAsp);
  by-asp-plain = q ([ (asp [ r r ]) ] ++ by ofAsp);
  by-asp-two = q ([ (asp [ f r ]) (asp r) ] ++ by ofAsp);
  job-ful-list = q ([ (ful [ j r ]) ] ++ at ofFul);
  job-ful-plain = q ([ (ful [ r r ]) ] ++ at ofFul);
  by-ful-list = q ([ (ful [ f r ]) ] ++ by ofFul);
  by-ful-plain = q ([ (ful [ r r ]) ] ++ by ofFul);
  by-ful-two = q ([ (ful [ f r ]) (ful r) ] ++ by ofFul);
}
