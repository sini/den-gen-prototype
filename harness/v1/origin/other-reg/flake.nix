{ outputs = {self}: { register = denTest: (denTest ({den,...}: {
 den.policies.x={host,user,...}: [(den.lib.policy.provide {class="nixos";receiver=host;module.environment.etc.road.text="external";})];
 expr=den.policies.x;expected=null;
 })).expr; }; }
