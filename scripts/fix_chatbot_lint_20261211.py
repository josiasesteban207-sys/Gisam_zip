from pathlib import Path
p=Path(r"C:\Users\User\Documents\gisi\mobile\lib\features\chatbot\chatbot_page.dart")
s=p.read_text(encoding="utf-8")
s=s.replace("        if (content.isEmpty || (role != 'user' && role != 'assistant'))\n          continue;", "        if (content.isEmpty || (role != 'user' && role != 'assistant')) {\n          continue;\n        }")
p.write_text(s, encoding="utf-8")
print("Lint corregido.")
