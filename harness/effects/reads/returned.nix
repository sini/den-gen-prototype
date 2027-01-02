# what a file gives brings a reader, and says something itself
_: { imports = [ ({ q, ... }: { marks = map (v: "R:${v}") q; }) ]; marks = [ "C" ]; }
