from pathlib import Path
p=Path(r"C:\Users\User\Documents\gisi\mobile\lib\core\gisam_pet_sprite.dart")
s=p.read_text(encoding="utf-8-sig")
s=s.replace("action == GisamPetAction.walk || action == GisamPetAction.play", "action == GisamPetAction.walk || action == GisamPetAction.play || action == GisamPetAction.celebrate")
p.write_text(s,encoding="utf-8")
print("celebration bounce enabled")
