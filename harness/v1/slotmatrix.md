# Repeated inline policy

`policy-include-pair-below-registrant.test-anon-pair-included-twice` stays red. A repeated inline policy fires twice. A function has no identity here. This difference from Den is not resolved. Register the policy once under a name in `den.policies` and include that reference wherever it is needed.

With the slot comparison in Den's policy/schema.nix, Nix 2.36.0, Determinate 3.24.3 and Lix 2.96.0 all returned true for a repeated value and an empty overlay, false for separate literals, separate calls of the same helper and a fresh closure. Rebuilding the record with the same function slot via inherit or selection returned false on Nix and Determinate and true on Lix. The repeated value and the two helper calls share the same source positions even when they capture 1 and 2.
