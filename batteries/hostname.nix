{ host, ... }:
if host ? class then
  {
    ${host.class}.networking.hostName = host.hostName or host.name;
  }
else
  { }
