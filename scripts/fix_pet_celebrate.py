from pathlib import Path
p=Path(r"C:\Users\User\Documents\gisi\mobile\lib\core\services\gisam_economy.dart")
s=p.read_text(encoding="utf-8-sig")
s=s.replace("playFrames," + chr(96) + "n        GisamPetAction.celebrate", "playFrames,\n        GisamPetAction.celebrate")
p.write_text(s,encoding="utf-8")
print("fixed line break")
