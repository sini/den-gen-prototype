"""Seed one change per disposable copy. Run from a private checkout."""
from pathlib import Path
import shutil,sys
root=Path(sys.argv[1])
(root/"batteries").symlink_to(Path("batteries").resolve())
edits={
 "collapse":('(attrNames fields)', '(attrNames (removeAttrs fields ["registration" "door"]))'),
 "ordinal":('item = toString i;', 'item = "0";'),
 "output":('last = lib.last ds;', 'last = builtins.head ds;'),
 "systems":('lib.init d.path ++ [ "${lib.last d.path}@${toString d.system}" ]','d.path'),
 "badAt":('!(builtins.elem (spec.receiver.id_hash or null) (attrValues row.sources))','false'),
 "noProvide":('concatMap modules (hostPass.reached ++ memberPass.reached)', 'concatMap modules hostPass.reached'),
 "noResolve":('_module.args = args;', '_module.args = {networks=["wrong"];};'),
 "pending":('complete = true;', 'complete = false;'),
}
for k,(old,new) in edits.items():
 dst=root/k
 shutil.copytree('core',dst)
 p=dst/('kernel.nix' if k in ['output','systems'] else 'effects.nix')
 text=p.read_text()
 assert text.count(old)==1, (k,old)
 p.write_text(text.replace(old,new))
