from pathlib import Path
p=Path(r"C:\Users\User\Documents\gisi\mobile\lib\core\services\gisam_economy.dart")
s=p.read_text(encoding="utf-8")
s=s.replace(" + chr(36) + \"{nonce}\" + \"';\\n\"", " + chr(36) + \"nonce\" + \"';\\n\"")
# Use an exact whole-method replacement if the expression above did not match.
old = "    return 'gisam-" + chr(36) + "{DateTime.now().microsecondsSinceEpoch}-" + chr(36) + "{nonce}';"
new = "    return 'gisam-" + chr(36) + "{DateTime.now().microsecondsSinceEpoch}-" + chr(36) + "nonce';"
if old not in s: raise SystemExit("Dart interpolation anchor missing")
p.write_text(s.replace(old,new,1),encoding="utf-8")
print("Removed the unnecessary interpolation braces.")
