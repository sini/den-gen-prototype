policy: { host, user, ... }: [ (policy.spawn { classes = user.classes or [ "homeManager" ]; }) ]
