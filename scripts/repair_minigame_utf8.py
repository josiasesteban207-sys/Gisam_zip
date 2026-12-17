from pathlib import Path
p=Path(r'C:\Users\User\Documents\gisi\mobile\lib\features\game\game_page.dart')
s=p.read_text(encoding='utf-8')
marker='  @override\n  Widget build(BuildContext context) => AnimatedBuilder('
i=s.index(marker)
head,tail=s[:i],s[i:]
out=bytearray()
for ch in tail:
    n=ord(ch)
    if 0x80 <= n <= 0x9f:
        out.append(n)
    else:
        out.extend(ch.encode('cp1252'))
repaired=bytes(out).decode('utf-8')
p.write_text(head+repaired,encoding='utf-8')
print('Repaired UTF-8 text in the newly added game hub.')
