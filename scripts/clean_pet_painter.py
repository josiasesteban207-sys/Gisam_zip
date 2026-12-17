from pathlib import Path
p=Path(r"C:\Users\User\Documents\gisi\mobile\lib\core\gisam_pet_sprite.dart")
s=p.read_text(encoding="utf-8-sig")
s=s.replace("    final light = Paint()..color = const Color(0xFFE8C8EE);\n", "")
p.write_text(s,encoding="utf-8")
print("removed unused paint")
