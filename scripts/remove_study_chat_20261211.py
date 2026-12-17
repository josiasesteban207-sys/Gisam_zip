from pathlib import Path
import shutil, re

root = Path(r"C:\Users\User\Documents\gisi")
archive = root / "_archive_study_chat_20261211"
files = {
    "chatbot": root / "mobile/lib/features/chatbot/chatbot_page.dart",
    "api_service": root / "mobile/lib/core/services/api_service.dart",
    "api": root / "backend/api.py",
}
for key, path in files.items():
    dest = archive / "backups" / (key + path.suffix)
    dest.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(path, dest)

# Remove the Study shortcut from the wellbeing chat.
p = files["chatbot"]
s = p.read_text(encoding="utf-8")
s = s.replace("import 'study_page.dart';\n", "")
button = """                IconButton(
                  tooltip: 'Abrir GISAM Estudia',
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => StudyPage(
                          controller: widget.controller,
                          onSignIn: widget.onSignIn,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(
                    Icons.school_rounded,
                    color: Color(0xFF315C46),
                  ),
                ),
"""
if button not in s:
    raise SystemExit("No se encontró el acceso exacto a GISAM Estudia en chatbot_page.dart")
s = s.replace(button, "", 1)
p.write_text(s, encoding="utf-8")

# Remove the mobile API client methods used only by the retired tutor.
p = files["api_service"]
s = p.read_text(encoding="utf-8")
pattern = re.compile(r"\n  Future<void> resetStudyConversation\(\) async \{.*?\n  Future<Map<String, dynamic>\?> getDiaryKeyring\(\) async \{", re.S)
m = pattern.search(s)
if not m:
    raise SystemExit("No se encontró el bloque de métodos study en api_service.dart")
s = s[:m.start()] + "\n  Future<Map<String, dynamic>?> getDiaryKeyring() async {" + s[m.end():]
p.write_text(s, encoding="utf-8")

# Remove backend-only tutor implementation, cache, request model and routes.
p = files["api"]
s = p.read_text(encoding="utf-8")
s = s.replace("from study_chat import GisamStudyChat\n", "")
s = re.sub(r"_STUDY_SERVICES: OrderedDict\[str, GisamStudyChat\].*?_STUDY_CACHE_LIMIT = 64\n\n\n", "", s, count=1, flags=re.S)
s = re.sub(r"def _get_study_service\(user_id: str\).*?(?=\nHISTORY:)", "", s, count=1, flags=re.S)
s = re.sub(r"\n\nclass StudyChatRequest\(BaseModel\):.*?(?=\n\nclass FeedbackRequest)", "", s, count=1, flags=re.S)
s = re.sub(r"\n\n@app.post\(\"/study/reset\"\).*?(?=\n\n@app.post\(\"/feedback\"\))", "", s, count=1, flags=re.S)
if "GisamStudyChat" in s or "_STUDY_" in s or "/study/chat" in s or "StudyChatRequest" in s:
    raise SystemExit("Quedaron referencias al módulo de estudio en api.py; se cancela.")
files["api"].write_text(s, encoding="utf-8")

# Keep the retired source and its tests recoverable, but outside active code paths.
for rel in [
    "mobile/lib/features/chatbot/study_page.dart",
    "backend/study_chat.py",
    "backend/tests/test_study_api.py",
]:
    src = root / rel
    if src.exists():
        dest = archive / "retired" / rel.replace("/", "__")
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.move(str(src), str(dest))

print("GISAM Estudia retirado de la app y del backend activo.")
print(f"Respaldo y archivos retirados conservados en: {archive}")
